import os
import re
import socket
import sys
from datetime import datetime, timedelta, timezone
from decimal import Decimal
from xml.etree import ElementTree

import jwt
import psycopg2
import requests
from flask import Flask, g, jsonify, request
from flask_cors import CORS
from psycopg2.extras import RealDictCursor
from pymongo import MongoClient
from pymongo.errors import PyMongoError
from werkzeug.security import check_password_hash, generate_password_hash

from conexion import get_connection
from productor import publicar_evento
from seguridad import token_requerido

app = Flask(__name__)
CORS(app, expose_headers=["X-Instancia"])

puerto = int(sys.argv[1] if __name__ == "__main__" and len(sys.argv) > 1
             else os.getenv("PUERTO", "5001"))
INSTANCIA = f"pedidos-{puerto}"
ROLES = ("admin", "cliente")
ERROR_BD = "Base de datos principal no disponible. No se permiten escrituras en este momento."
ERROR_FACTURA = "No se pudo generar la factura. El pedido queda pendiente de facturar, puede reintentar."
SOAP = "http://schemas.xmlsoap.org/soap/envelope/"
FACTURACION = "http://distristore.com/facturacion"


@app.after_request
def agregar_instancia(respuesta):
    respuesta.headers["X-Instancia"] = INSTANCIA
    if respuesta.is_json:
        datos = respuesta.get_json()
        if isinstance(datos, dict):
            datos["instancia"] = INSTANCIA
        elif isinstance(datos, list):
            for fila in datos:
                fila["instancia"] = INSTANCIA
        respuesta.set_data(app.json.dumps(datos))
    return respuesta


def limpiar(fila):
    resultado = {}
    for clave, valor in fila.items():
        if isinstance(valor, Decimal):
            valor = float(valor)
        elif isinstance(valor, datetime):
            valor = valor.isoformat()
        resultado[clave] = valor
    return resultado


def error_bd(conn, error):
    if conn is not None and not conn.closed:
        try:
            conn.rollback()
        except psycopg2.Error:
            pass
    if isinstance(error, psycopg2.OperationalError):
        return jsonify(mensaje=ERROR_BD), 503
    print(f"Error de base de datos: {error}")
    return jsonify(mensaje="Error de base de datos"), 500


def cuerpo():
    datos = request.get_json(silent=True)
    return datos if isinstance(datos, dict) else {}


def enviar_evento(evento):
    try:
        publicar_evento(evento)
    except Exception as error:
        print(f"No se pudo publicar el evento en Kafka: {error}")


def buscar_pedido(cur, pedido_id):
    cur.execute("""
        SELECT p.*, c.nombres AS cliente, s.nombre AS sucursal
        FROM pedidos p JOIN clientes c ON c.id = p.cliente_id
        JOIN sucursales s ON s.id = p.sucursal_id WHERE p.id = %s
    """, (pedido_id,))
    return cur.fetchone()


def buscar_detalles(cur, pedido_id):
    cur.execute("""
        SELECT d.producto_id, p.nombre AS producto, d.cantidad, d.precio, d.subtotal
        FROM detalle_pedido d JOIN productos p ON p.id = d.producto_id
        WHERE d.pedido_id = %s ORDER BY d.id
    """, (pedido_id,))
    return [limpiar(fila) for fila in cur.fetchall()]


def crear_evento(tipo, pedido, detalles, factura_numero=None):
    evento = {
        "cliente_id": pedido["cliente_id"],
        "cliente": pedido["cliente"],
        "sucursal_id": pedido["sucursal_id"],
        "sucursal": pedido["sucursal"],
        "total": pedido["total"],
        "distancia_km": pedido["distancia_km"],
        "estado": pedido["estado"],
        "fecha": pedido["fecha"],
        "tipo": tipo,
        "pedido_id": pedido["id"],
        "detalles": detalles,
        "factura_numero": factura_numero,
        "instancia": INSTANCIA,
    }
    return limpiar(evento)


@app.post("/api/auth/login")
def iniciar_sesion():
    datos = cuerpo()
    correo, password = datos.get("correo"), datos.get("password")
    if not isinstance(correo, str) or not correo.strip() or not isinstance(password, str) or not password:
        return jsonify(mensaje="Correo y password son obligatorios"), 400

    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        cur.execute("""
            SELECT id, nombre, rol, cliente_id, password_hash FROM usuarios
            WHERE correo = %s AND estado = TRUE
        """, (correo.strip(),))
        usuario = cur.fetchone()
        if not usuario or not check_password_hash(usuario["password_hash"], password):
            return jsonify(mensaje="Credenciales incorrectas"), 401
        secreto = os.getenv("JWT_SECRET")
        if not secreto:
            return jsonify(mensaje="Configuracion JWT no disponible"), 500
        token = jwt.encode({
            "id": usuario["id"], "nombre": usuario["nombre"], "rol": usuario["rol"],
            "cliente_id": usuario["cliente_id"],
            "exp": datetime.now(timezone.utc) + timedelta(minutes=60),
        }, secreto, algorithm="HS256")
        return jsonify(token=token, nombre=usuario["nombre"], rol=usuario["rol"],
                       cliente_id=usuario["cliente_id"])
    except psycopg2.Error as error:
        return error_bd(conn, error)
    finally:
        if conn is not None:
            conn.close()


PATRON_NOMBRE = r"[A-Za-zÁÉÍÓÚáéíóúÑñÜü0-9 ,]+"
PATRON_CORREO = r"[^@\s\x00]+@[^@\s\x00]+\.[^@\s\x00]+"
ERROR_NOMBRE = "El nombre solo admite letras, numeros, espacios y comas (maximo 100 caracteres)"
ERROR_CUENTA = "Ya existe una cuenta con esa cedula o correo"
ERROR_PROPIO = "No puede desactivarse a si mismo"


def nombre_valido(nombre):
    return (isinstance(nombre, str) and bool(nombre.strip()) and len(nombre) <= 100
            and re.fullmatch(PATRON_NOMBRE, nombre))


def telefono_valido(telefono):
    return telefono is None or (
        isinstance(telefono, str)
        and (telefono == "" or re.fullmatch(r"[0-9]{1,15}", telefono))
    )


def cuenta_activa(cur):
    cur.execute("""
        SELECT id, nombre, correo, rol, cliente_id, password_hash
        FROM usuarios WHERE id = %s AND rol = %s AND estado = TRUE FOR SHARE
    """, (g.usuario["id"], g.usuario["rol"]))
    return cur.fetchone()


@app.route("/api/auth/registro", methods=["POST"])
def registrar_cuenta():
    datos = cuerpo()
    cedula = datos.get("cedula")
    nombres = datos.get("nombres")
    correo = datos.get("correo")
    telefono = datos.get("telefono")
    password = datos.get("password")
    if not isinstance(cedula, str) or not re.fullmatch(r"[0-9]{10}", cedula):
        return jsonify(mensaje="La cedula debe tener 10 digitos"), 400
    if not nombre_valido(nombres):
        return jsonify(mensaje=ERROR_NOMBRE), 400
    if not isinstance(correo, str) or len(correo) > 150 or not re.fullmatch(PATRON_CORREO, correo):
        return jsonify(mensaje="El correo no es valido"), 400
    if not telefono_valido(telefono):
        return jsonify(mensaje="El telefono solo admite hasta 15 digitos"), 400
    if not isinstance(password, str) or len(password) < 6:
        return jsonify(mensaje="La contrasena debe tener al menos 6 caracteres"), 400

    secreto = os.getenv("JWT_SECRET")
    if not secreto:
        return jsonify(mensaje="Configuracion JWT no disponible"), 500
    password_hash = generate_password_hash(password)
    nombres = nombres.strip()
    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor()
        cur.execute("LOCK TABLE usuarios IN SHARE ROW EXCLUSIVE MODE")
        cur.execute("LOCK TABLE clientes IN SHARE ROW EXCLUSIVE MODE")
        cur.execute("""
            SELECT 1 FROM clientes WHERE cedula = %s OR lower(correo) = lower(%s)
            UNION ALL SELECT 1 FROM usuarios WHERE lower(correo) = lower(%s)
        """, (cedula, correo, correo))
        if cur.fetchone():
            return jsonify(mensaje=ERROR_CUENTA), 409
        cur.execute("""
            INSERT INTO clientes (cedula, nombres, correo, telefono)
            VALUES (%s, %s, %s, %s) RETURNING id
        """, (cedula, nombres, correo, telefono or None))
        cliente_id = cur.fetchone()[0]
        cur.execute("""
            INSERT INTO usuarios (nombre, correo, password_hash, rol, cliente_id)
            VALUES (%s, %s, %s, 'cliente', %s) RETURNING id
        """, (nombres, correo, password_hash, cliente_id))
        usuario_id = cur.fetchone()[0]
        token = jwt.encode({
            "id": usuario_id, "nombre": nombres, "rol": "cliente",
            "cliente_id": cliente_id,
            "exp": datetime.now(timezone.utc) + timedelta(minutes=60),
        }, secreto, algorithm="HS256")
        conn.commit()
        return jsonify(token=token, nombre=nombres, rol="cliente", cliente_id=cliente_id), 201
    except psycopg2.errors.UniqueViolation:
        conn.rollback()
        return jsonify(mensaje=ERROR_CUENTA), 409
    except psycopg2.Error as error:
        return error_bd(conn, error)
    finally:
        if conn is not None:
            conn.close()


@app.route("/api/auth/perfil", methods=["GET"])
@token_requerido(ROLES)
def obtener_perfil():
    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        usuario = cuenta_activa(cur)
        if not usuario:
            return jsonify(mensaje="Token invalido o no enviado"), 401
        cliente = None
        if usuario["cliente_id"] is not None:
            cur.execute("""
                SELECT cedula, nombres, correo, telefono FROM clientes WHERE id = %s
            """, (usuario["cliente_id"],))
            cliente = cur.fetchone()
        return jsonify(id=usuario["id"], nombre=usuario["nombre"], correo=usuario["correo"],
                       rol=usuario["rol"], cliente=cliente)
    except psycopg2.Error as error:
        return error_bd(conn, error)
    finally:
        if conn is not None:
            conn.close()


@app.route("/api/auth/perfil", methods=["PUT"])
@token_requerido(ROLES)
def editar_perfil():
    datos = cuerpo()
    es_cliente = g.usuario["rol"] == "cliente"
    nombre = datos.get("nombres") if es_cliente else datos.get("nombre")
    telefono = datos.get("telefono")
    if not nombre_valido(nombre):
        return jsonify(mensaje=ERROR_NOMBRE), 400
    if es_cliente and not telefono_valido(telefono):
        return jsonify(mensaje="El telefono solo admite hasta 15 digitos"), 400

    nombre = nombre.strip()
    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        cur.execute("LOCK TABLE usuarios IN ROW EXCLUSIVE MODE")
        cur.execute("""
            SELECT cliente_id FROM usuarios
            WHERE id = %s AND rol = %s AND estado = TRUE FOR UPDATE
        """, (g.usuario["id"], g.usuario["rol"]))
        usuario = cur.fetchone()
        if not usuario:
            return jsonify(mensaje="Token invalido o no enviado"), 401
        if es_cliente:
            if usuario["cliente_id"] is None:
                return jsonify(mensaje="Usuario cliente sin cliente asociado"), 403
            if "telefono" in datos:
                cur.execute("UPDATE clientes SET nombres = %s, telefono = %s WHERE id = %s",
                            (nombre, telefono or None, usuario["cliente_id"]))
            else:
                cur.execute("UPDATE clientes SET nombres = %s WHERE id = %s",
                            (nombre, usuario["cliente_id"]))
        cur.execute("UPDATE usuarios SET nombre = %s WHERE id = %s", (nombre, g.usuario["id"]))
        conn.commit()
        return jsonify(mensaje="Perfil actualizado")
    except psycopg2.Error as error:
        return error_bd(conn, error)
    finally:
        if conn is not None:
            conn.close()


@app.route("/api/auth/password", methods=["PUT"])
@token_requerido(ROLES)
def cambiar_password():
    datos = cuerpo()
    actual = datos.get("actual")
    nueva = datos.get("nueva")
    if not isinstance(actual, str) or not actual:
        return jsonify(mensaje="La contrasena actual es incorrecta"), 400

    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        cur.execute("LOCK TABLE usuarios IN ROW EXCLUSIVE MODE")
        cur.execute("""
            SELECT password_hash FROM usuarios
            WHERE id = %s AND rol = %s AND estado = TRUE FOR UPDATE
        """, (g.usuario["id"], g.usuario["rol"]))
        usuario = cur.fetchone()
        if not usuario:
            return jsonify(mensaje="Token invalido o no enviado"), 401
        if not check_password_hash(usuario["password_hash"], actual):
            return jsonify(mensaje="La contrasena actual es incorrecta"), 400
        if not isinstance(nueva, str) or len(nueva) < 6:
            return jsonify(mensaje="La contrasena debe tener al menos 6 caracteres"), 400
        if nueva == actual:
            return jsonify(mensaje="La nueva contrasena debe ser diferente de la actual"), 400
        cur.execute("UPDATE usuarios SET password_hash = %s WHERE id = %s",
                    (generate_password_hash(nueva), g.usuario["id"]))
        conn.commit()
        return jsonify(mensaje="Contrasena actualizada")
    except psycopg2.Error as error:
        return error_bd(conn, error)
    finally:
        if conn is not None:
            conn.close()


@app.route("/api/usuarios", methods=["GET"])
@token_requerido(("admin",))
def listar_usuarios():
    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        if not cuenta_activa(cur):
            return jsonify(mensaje="Token invalido o no enviado"), 401
        cur.execute("""
            SELECT u.id, u.nombre, u.correo, u.rol, u.estado, u.cliente_id, c.nombres AS cliente
            FROM usuarios u LEFT JOIN clientes c ON c.id = u.cliente_id ORDER BY u.id
        """)
        return jsonify(cur.fetchall())
    except psycopg2.Error as error:
        return error_bd(conn, error)
    finally:
        if conn is not None:
            conn.close()


@app.route("/api/usuarios", methods=["POST"])
@token_requerido(("admin",))
def crear_usuario():
    datos = cuerpo()
    nombre = datos.get("nombre")
    correo = datos.get("correo")
    password = datos.get("password")
    rol = datos.get("rol")
    cliente_id = datos.get("cliente_id")
    if not nombre_valido(nombre):
        return jsonify(mensaje=ERROR_NOMBRE), 400
    if not isinstance(correo, str) or len(correo) > 150 or not re.fullmatch(PATRON_CORREO, correo):
        return jsonify(mensaje="El correo no es valido"), 400
    if not isinstance(password, str) or len(password) < 6:
        return jsonify(mensaje="La contrasena debe tener al menos 6 caracteres"), 400
    if rol not in ROLES:
        return jsonify(mensaje="El rol debe ser admin o cliente"), 400
    if rol == "admin":
        cliente_id = None
    elif (not isinstance(cliente_id, int) or isinstance(cliente_id, bool)
          or not 0 < cliente_id <= 2147483647):
        return jsonify(mensaje="El cliente_id debe ser un entero positivo"), 400

    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor()
        cur.execute("LOCK TABLE usuarios IN SHARE ROW EXCLUSIVE MODE")
        if not cuenta_activa(cur):
            return jsonify(mensaje="Token invalido o no enviado"), 401
        cur.execute("SELECT 1 FROM usuarios WHERE lower(correo) = lower(%s)", (correo,))
        if cur.fetchone():
            return jsonify(mensaje=ERROR_CUENTA), 409
        if cliente_id is not None:
            cur.execute("SELECT id FROM clientes WHERE id = %s FOR KEY SHARE", (cliente_id,))
            if not cur.fetchone():
                return jsonify(mensaje="El cliente no existe"), 400
            cur.execute("SELECT 1 FROM usuarios WHERE cliente_id = %s", (cliente_id,))
            if cur.fetchone():
                return jsonify(mensaje="El cliente ya tiene una cuenta asociada"), 409
        cur.execute("""
            INSERT INTO usuarios (nombre, correo, password_hash, rol, cliente_id)
            VALUES (%s, %s, %s, %s, %s) RETURNING id
        """, (nombre.strip(), correo, generate_password_hash(password), rol, cliente_id))
        usuario_id = cur.fetchone()[0]
        conn.commit()
        return jsonify(mensaje="Usuario creado", id=usuario_id), 201
    except psycopg2.errors.UniqueViolation:
        conn.rollback()
        return jsonify(mensaje=ERROR_CUENTA), 409
    except psycopg2.Error as error:
        return error_bd(conn, error)
    finally:
        if conn is not None:
            conn.close()


@app.route("/api/usuarios/<int:usuario_id>", methods=["PUT"])
@token_requerido(("admin",))
def editar_usuario(usuario_id):
    datos = cuerpo()
    nombre = datos.get("nombre")
    rol = datos.get("rol")
    estado = datos.get("estado")
    cliente_id = datos.get("cliente_id")
    if usuario_id == g.usuario["id"] and (estado is False or rol == "cliente"):
        return jsonify(mensaje=ERROR_PROPIO), 400
    if not nombre_valido(nombre):
        return jsonify(mensaje=ERROR_NOMBRE), 400
    if rol not in ROLES:
        return jsonify(mensaje="El rol debe ser admin o cliente"), 400
    if not isinstance(estado, bool):
        return jsonify(mensaje="El estado debe ser verdadero o falso"), 400
    if rol == "admin":
        cliente_id = None
    elif (not isinstance(cliente_id, int) or isinstance(cliente_id, bool)
          or not 0 < cliente_id <= 2147483647):
        return jsonify(mensaje="El cliente_id debe ser un entero positivo"), 400

    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor()
        cur.execute("LOCK TABLE usuarios IN SHARE ROW EXCLUSIVE MODE")
        if not cuenta_activa(cur):
            return jsonify(mensaje="Token invalido o no enviado"), 401
        cur.execute("SELECT id FROM usuarios WHERE id = %s", (usuario_id,))
        if not cur.fetchone():
            return jsonify(mensaje="Usuario no existe"), 404
        if cliente_id is not None:
            cur.execute("SELECT id FROM clientes WHERE id = %s FOR KEY SHARE", (cliente_id,))
            if not cur.fetchone():
                return jsonify(mensaje="El cliente no existe"), 400
            cur.execute("SELECT 1 FROM usuarios WHERE cliente_id = %s AND id <> %s",
                        (cliente_id, usuario_id))
            if cur.fetchone():
                return jsonify(mensaje="El cliente ya tiene una cuenta asociada"), 409
        cur.execute("""
            UPDATE usuarios SET nombre = %s, rol = %s, estado = %s, cliente_id = %s
            WHERE id = %s
        """, (nombre.strip(), rol, estado, cliente_id, usuario_id))
        conn.commit()
        return jsonify(mensaje="Usuario actualizado")
    except psycopg2.Error as error:
        return error_bd(conn, error)
    finally:
        if conn is not None:
            conn.close()


@app.route("/api/usuarios/<int:usuario_id>/password", methods=["PUT"])
@token_requerido(("admin",))
def restablecer_password(usuario_id):
    nueva = cuerpo().get("nueva")
    if not isinstance(nueva, str) or len(nueva) < 6:
        return jsonify(mensaje="La contrasena debe tener al menos 6 caracteres"), 400

    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor()
        cur.execute("LOCK TABLE usuarios IN SHARE ROW EXCLUSIVE MODE")
        if not cuenta_activa(cur):
            return jsonify(mensaje="Token invalido o no enviado"), 401
        cur.execute("UPDATE usuarios SET password_hash = %s WHERE id = %s",
                    (generate_password_hash(nueva), usuario_id))
        if cur.rowcount == 0:
            return jsonify(mensaje="Usuario no existe"), 404
        conn.commit()
        return jsonify(mensaje="Contrasena restablecida")
    except psycopg2.Error as error:
        return error_bd(conn, error)
    finally:
        if conn is not None:
            conn.close()


@app.route("/api/usuarios/<int:usuario_id>", methods=["DELETE"])
@token_requerido(("admin",))
def desactivar_usuario(usuario_id):
    if usuario_id == g.usuario["id"]:
        return jsonify(mensaje=ERROR_PROPIO), 400

    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor()
        cur.execute("LOCK TABLE usuarios IN SHARE ROW EXCLUSIVE MODE")
        if not cuenta_activa(cur):
            return jsonify(mensaje="Token invalido o no enviado"), 401
        cur.execute("UPDATE usuarios SET estado = FALSE WHERE id = %s", (usuario_id,))
        if cur.rowcount == 0:
            return jsonify(mensaje="Usuario no existe"), 404
        conn.commit()
        return jsonify(mensaje="Usuario desactivado")
    except psycopg2.Error as error:
        return error_bd(conn, error)
    finally:
        if conn is not None:
            conn.close()


@app.get("/api/health")
def salud():
    conn = None
    estado_bd = "no disponible"
    try:
        conn = get_connection()
        cur = conn.cursor()
        cur.execute("SELECT 1")
        estado_bd = "ok"
    except psycopg2.Error:
        pass
    finally:
        if conn is not None:
            conn.close()
    return jsonify(estado="ok", host=socket.gethostname(), base_datos=estado_bd)


@app.post("/api/pedidos")
@token_requerido(ROLES)
def confirmar_pedido():
    datos = cuerpo()
    if g.usuario["rol"] == "cliente":
        cliente_id = g.usuario["cliente_id"]
        if cliente_id is None:
            return jsonify(mensaje="Usuario cliente sin cliente asociado"), 403
    else:
        cliente_id = datos.get("cliente_id")
    direccion = datos.get("direccion")
    latitud, longitud = datos.get("latitud"), datos.get("longitud")
    productos = datos.get("productos")
    if isinstance(cliente_id, bool) or not isinstance(cliente_id, int):
        return jsonify(mensaje="Cliente y direccion son obligatorios"), 400
    if not isinstance(direccion, str) or not direccion.strip():
        return jsonify(mensaje="Cliente y direccion son obligatorios"), 400
    if isinstance(latitud, bool) or isinstance(longitud, bool):
        return jsonify(mensaje="Latitud o longitud invalida"), 400
    if not isinstance(latitud, (int, float)) or not -90 <= latitud <= 90:
        return jsonify(mensaje="Latitud o longitud invalida"), 400
    if not isinstance(longitud, (int, float)) or not -180 <= longitud <= 180:
        return jsonify(mensaje="Latitud o longitud invalida"), 400
    direccion = direccion.strip()
    if len(direccion) > 200:
        return jsonify(mensaje="La direccion no puede superar 200 caracteres"), 400
    if not isinstance(productos, list) or not productos:
        return jsonify(mensaje="Debe indicar al menos un producto"), 400

    cantidades = {}
    for producto in productos:
        if not isinstance(producto, dict):
            return jsonify(mensaje="Producto invalido"), 400
        producto_id, cantidad = producto.get("producto_id"), producto.get("cantidad")
        if isinstance(cantidad, bool) or not isinstance(cantidad, int) or cantidad <= 0:
            return jsonify(mensaje="La cantidad debe ser mayor a cero"), 400
        if isinstance(producto_id, bool) or not isinstance(producto_id, int):
            return jsonify(mensaje="Producto invalido"), 400
        cantidades[producto_id] = cantidades.get(producto_id, 0) + cantidad

    try:
        respuesta = requests.post(
            os.getenv("URL_LOGISTICA", "http://localhost:5005") + "/api/logistica/asignar",
            json={"latitud": latitud, "longitud": longitud, "productos": [
                {"producto_id": producto_id, "cantidad": cantidad}
                for producto_id, cantidad in cantidades.items()
            ]},
            headers={"Authorization": request.headers["Authorization"]}, timeout=5,
        )
        if respuesta.status_code == 409:
            return jsonify(respuesta.json()), 409
        if respuesta.status_code == 503:
            return jsonify(mensaje=ERROR_BD), 503
        if respuesta.status_code != 200:
            return jsonify(mensaje="Servicio de logistica no disponible"), 502
        asignacion = respuesta.json()
        sucursal_id = asignacion["sucursal_id"]
        sucursal = asignacion["sucursal"]
        distancia = asignacion["distancia_km"]
        if isinstance(sucursal_id, bool) or not isinstance(sucursal_id, int):
            raise ValueError("Asignacion invalida")
        if not isinstance(sucursal, str):
            raise ValueError("Asignacion invalida")
        if isinstance(distancia, bool) or not isinstance(distancia, (int, float)):
            raise ValueError("Asignacion invalida")
        if not 0 <= distancia < 1000000:
            raise ValueError("Asignacion invalida")
    except (requests.RequestException, ValueError, KeyError, TypeError):
        return jsonify(mensaje="Servicio de logistica no disponible"), 502

    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        cur.execute("SELECT nombres FROM clientes WHERE id = %s AND estado = TRUE", (cliente_id,))
        cliente = cur.fetchone()
        if cliente is None:
            conn.rollback()
            return jsonify(mensaje="Cliente inactivo o inexistente"), 400
        cur.execute("SELECT id, nombre, precio, estado FROM productos WHERE id = ANY(%s)",
                    (list(cantidades),))
        catalogo = {}
        for fila in cur.fetchall():
            catalogo[fila["id"]] = fila
        for producto_id in cantidades:
            if producto_id not in catalogo or not catalogo[producto_id]["estado"]:
                conn.rollback()
                return jsonify(mensaje=f"Producto inactivo o inexistente: {producto_id}"), 400

        detalles = []
        total = Decimal("0")
        for producto_id in sorted(cantidades):
            producto = catalogo[producto_id]
            cantidad = cantidades[producto_id]
            cur.execute("""
                UPDATE inventarios SET stock = stock - %s
                WHERE sucursal_id = %s AND producto_id = %s AND stock >= %s
            """, (cantidad, sucursal_id, producto_id, cantidad))
            if cur.rowcount == 0:
                conn.rollback()
                return jsonify(mensaje=f"Stock insuficiente para el producto {producto['nombre']}"), 409
            precio = producto["precio"]
            subtotal = precio * cantidad
            total += subtotal
            detalles.append(dict(producto_id=producto_id, producto=producto["nombre"],
                                 cantidad=cantidad, precio=precio, subtotal=subtotal))

        cur.execute("""
            INSERT INTO pedidos (cliente_id, sucursal_id, total, distancia_km, estado,
                                 direccion_destino, latitud_destino, longitud_destino)
            VALUES (%s, %s, %s, %s, 'PENDIENTE_FACTURA', %s, %s, %s)
            RETURNING id, fecha, estado, distancia_km
        """, (cliente_id, sucursal_id, total, distancia, direccion, latitud, longitud))
        pedido = cur.fetchone()
        for detalle in detalles:
            cur.execute("""
                INSERT INTO detalle_pedido (pedido_id, producto_id, cantidad, precio, subtotal)
                VALUES (%s, %s, %s, %s, %s)
            """, (pedido["id"], detalle["producto_id"], detalle["cantidad"],
                  detalle["precio"], detalle["subtotal"]))
        conn.commit()
    except psycopg2.Error as error:
        return error_bd(conn, error)
    finally:
        if conn is not None:
            conn.close()

    pedido.update(cliente_id=cliente_id, cliente=cliente["nombres"],
                  sucursal_id=sucursal_id, sucursal=sucursal, total=total)
    enviar_evento(crear_evento("PEDIDO_CONFIRMADO", pedido, [limpiar(fila) for fila in detalles]))
    return jsonify(mensaje="Pedido confirmado", pedido_id=pedido["id"], sucursal_id=sucursal_id,
                   sucursal=sucursal, distancia_km=float(pedido["distancia_km"]),
                   total=float(total), estado=pedido["estado"]), 201


@app.get("/api/pedidos")
@token_requerido(ROLES)
def listar_pedidos():
    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        if g.usuario["rol"] == "cliente":
            cur.execute("""
                SELECT p.id, c.nombres AS cliente, s.nombre AS sucursal, p.total, p.estado, p.fecha
                FROM pedidos p JOIN clientes c ON c.id = p.cliente_id
                JOIN sucursales s ON s.id = p.sucursal_id
                WHERE p.cliente_id = %s ORDER BY p.id
            """, (g.usuario["cliente_id"],))
        else:
            cur.execute("""
                SELECT p.id, c.nombres AS cliente, s.nombre AS sucursal, p.total, p.estado, p.fecha
                FROM pedidos p JOIN clientes c ON c.id = p.cliente_id
                JOIN sucursales s ON s.id = p.sucursal_id ORDER BY p.id
            """)
        return jsonify([limpiar(fila) for fila in cur.fetchall()])
    except psycopg2.Error as error:
        return error_bd(conn, error)
    finally:
        if conn is not None:
            conn.close()


@app.get("/api/pedidos/<int:pedido_id>")
@token_requerido(ROLES)
def obtener_pedido(pedido_id):
    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        pedido = buscar_pedido(cur, pedido_id)
        if pedido is None:
            return jsonify(mensaje="Pedido no existe"), 404
        if g.usuario["rol"] == "cliente" and pedido["cliente_id"] != g.usuario["cliente_id"]:
            return jsonify(mensaje="Pedido no existe"), 404
        detalles = buscar_detalles(cur, pedido_id)
        for detalle in detalles:
            detalle.pop("producto_id")
        cur.execute("SELECT numero, subtotal, impuesto, total, xml FROM facturas WHERE pedido_id = %s",
                    (pedido_id,))
        factura = cur.fetchone()
        cur.execute("SELECT * FROM despachos WHERE pedido_id = %s", (pedido_id,))
        despacho = cur.fetchone()
        respuesta = limpiar(pedido)
        respuesta["detalles"] = detalles
        respuesta["factura"] = limpiar(factura) if factura else None
        respuesta["despacho"] = limpiar(despacho) if despacho else None
        return jsonify(respuesta)
    except psycopg2.Error as error:
        return error_bd(conn, error)
    finally:
        if conn is not None:
            conn.close()


def generar_factura(pedido_id):
    sobre = ElementTree.Element(f"{{{SOAP}}}Envelope")
    cuerpo_soap = ElementTree.SubElement(sobre, f"{{{SOAP}}}Body")
    operacion = ElementTree.SubElement(cuerpo_soap, f"{{{FACTURACION}}}GenerarFactura")
    ElementTree.SubElement(operacion, "pedido_id").text = str(pedido_id)
    respuesta = requests.post(
        os.getenv("URL_FACTURACION", "http://localhost:5004") + "/soap",
        data=ElementTree.tostring(sobre, encoding="utf-8"),
        headers={"Content-Type": "text/xml; charset=utf-8", "SOAPAction": "GenerarFactura"},
        timeout=5,
    )
    if respuesta.status_code != 200:
        raise ValueError("Respuesta SOAP invalida")
    raiz = ElementTree.fromstring(respuesta.content)
    cuerpo_soap = raiz.find(f"{{{SOAP}}}Body")
    if cuerpo_soap is None or cuerpo_soap.find(f"{{{SOAP}}}Fault") is not None:
        raise ValueError("Respuesta SOAP invalida")
    resultado = cuerpo_soap.find(f"{{{FACTURACION}}}GenerarFacturaResponse")
    if resultado is None:
        raise ValueError("Respuesta SOAP invalida")
    duplicada = resultado.findtext("{*}duplicada")
    numero = resultado.findtext("{*}numero")
    xml = resultado.findtext("{*}xml_factura")
    if duplicada not in ("true", "false") or not numero or not xml:
        raise ValueError("Factura incompleta")
    factura = {"numero": numero, "xml": xml}
    for campo in ("subtotal", "impuesto", "total"):
        factura[campo] = float(resultado.findtext(f"{{*}}{campo}", ""))
    return factura, duplicada == "true"


@app.post("/api/pedidos/<int:pedido_id>/facturar")
@token_requerido(ROLES)
def facturar_pedido(pedido_id):
    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        pedido = buscar_pedido(cur, pedido_id)
        if pedido is None:
            return jsonify(mensaje="Pedido no existe"), 404
        if g.usuario["rol"] == "cliente" and pedido["cliente_id"] != g.usuario["cliente_id"]:
            return jsonify(mensaje="Pedido no existe"), 404
        detalles = buscar_detalles(cur, pedido_id)
        conn.commit()

        try:
            factura, duplicada = generar_factura(pedido_id)
        except (requests.RequestException, ElementTree.ParseError, ValueError):
            return jsonify(mensaje=ERROR_FACTURA, estado="PENDIENTE_FACTURA"), 502

        cur.execute("""
            UPDATE pedidos SET estado = 'FACTURADO'
            WHERE id = %s AND estado = 'PENDIENTE_FACTURA'
        """, (pedido_id,))
        conn.commit()
    except psycopg2.Error as error:
        return error_bd(conn, error)
    finally:
        if conn is not None:
            conn.close()

    mensaje = "Factura generada"
    despacho = None
    try:
        respuesta = requests.post(
            os.getenv("URL_LOGISTICA", "http://localhost:5005") + "/api/despachos",
            json={"pedido_id": pedido_id},
            headers={"Authorization": request.headers["Authorization"]}, timeout=5,
        )
        if respuesta.status_code not in (200, 201):
            raise ValueError("Respuesta de despacho invalida")
        datos = respuesta.json()
        if not isinstance(datos, dict):
            raise ValueError("Despacho invalido")
        despacho = datos
    except (requests.RequestException, ValueError):
        mensaje = "Factura generada, despacho pendiente: reintente"

    pedido["estado"] = "FACTURADO"
    enviar_evento(crear_evento("PEDIDO_FACTURADO", pedido, detalles, factura["numero"]))
    return jsonify(mensaje=mensaje, factura=factura, duplicada=duplicada, despacho=despacho)


@app.get("/api/facturas")
@app.get("/api/facturas/<int:factura_id>")
@token_requerido(ROLES)
def obtener_facturas(factura_id=None):
    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        consulta = """
            FROM facturas f JOIN pedidos p ON p.id = f.pedido_id
            JOIN clientes c ON c.id = p.cliente_id
        """
        if factura_id is None:
            if g.usuario["rol"] == "cliente":
                cur.execute("""
                    SELECT f.id, f.pedido_id, f.numero, c.nombres AS cliente, f.total, f.fecha
                """ + consulta + " WHERE p.cliente_id = %s ORDER BY f.id", (g.usuario["cliente_id"],))
            else:
                cur.execute("""
                    SELECT f.id, f.pedido_id, f.numero, c.nombres AS cliente, f.total, f.fecha
                """ + consulta + " ORDER BY f.id")
            return jsonify([limpiar(fila) for fila in cur.fetchall()])
        if g.usuario["rol"] == "cliente":
            cur.execute("SELECT f.*, c.nombres AS cliente " + consulta +
                        " WHERE f.id = %s AND p.cliente_id = %s",
                        (factura_id, g.usuario["cliente_id"]))
        else:
            cur.execute("SELECT f.*, c.nombres AS cliente " + consulta + " WHERE f.id = %s",
                        (factura_id,))
        factura = cur.fetchone()
        if factura is None:
            if g.usuario["rol"] == "cliente":
                return jsonify(mensaje="Pedido no existe"), 404
            return jsonify(mensaje="Factura no existe"), 404
        return jsonify(limpiar(factura))
    except psycopg2.Error as error:
        return error_bd(conn, error)
    finally:
        if conn is not None:
            conn.close()


@app.get("/api/historial")
@token_requerido(ROLES)
def obtener_historial():
    uri = os.getenv("MONGO_URI")
    if not uri:
        return jsonify(mensaje="Historial no disponible"), 503
    try:
        with MongoClient(uri, serverSelectionTimeoutMS=5000) as mongo:
            coleccion = mongo["distristore"]["historial_pedidos"]
            filtro = {}
            if g.usuario["rol"] == "cliente":
                cliente_id = g.usuario["cliente_id"]
                if cliente_id is None:
                    return jsonify([])
                filtro = {"cliente_id": cliente_id}
            historial = list(coleccion.find(filtro, {"_id": 0}).sort("pedido_id", -1))
        return jsonify(historial)
    except (PyMongoError, ValueError):
        return jsonify(mensaje="Historial no disponible"), 503


@app.route("/api/reportes/resumen", methods=["GET"])
@token_requerido(("admin",))
def obtener_resumen_reportes():
    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        cur.execute("""
            SELECT (SELECT COALESCE(SUM(total), 0) FROM facturas) AS total_ventas,
                   COUNT(*) AS pedidos,
                   COUNT(*) FILTER (WHERE estado = 'PENDIENTE_FACTURA') AS pedidos_pendientes
            FROM pedidos
        """)
        resumen = limpiar(cur.fetchone())

        cur.execute("""
            SELECT s.nombre AS sucursal, COUNT(p.id) AS pedidos,
                   COALESCE(SUM(f.total), 0) AS total
            FROM sucursales s
            LEFT JOIN pedidos p ON p.sucursal_id = s.id
            LEFT JOIN facturas f ON f.pedido_id = p.id
            WHERE s.estado
            GROUP BY s.id, s.nombre
            ORDER BY total DESC, s.id
        """)
        resumen["por_sucursal"] = [limpiar(fila) for fila in cur.fetchall()]

        cur.execute("""
            SELECT p.nombre AS producto, SUM(d.cantidad) AS unidades,
                   SUM(d.subtotal) AS total
            FROM detalle_pedido d
            JOIN productos p ON p.id = d.producto_id
            GROUP BY p.id, p.nombre
            ORDER BY unidades DESC, p.id
            LIMIT 5
        """)
        resumen["top_productos"] = [limpiar(fila) for fila in cur.fetchall()]
        return jsonify(resumen)
    except psycopg2.Error as error:
        return error_bd(conn, error)
    finally:
        if conn is not None:
            conn.close()


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=puerto, debug=False)
