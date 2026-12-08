import os
import re
from datetime import datetime
from decimal import Decimal, InvalidOperation

import psycopg2
from dotenv import load_dotenv
from flask import Flask, jsonify, request
from flask_cors import CORS
from psycopg2.extras import RealDictCursor

from conexion import get_connection
from seguridad import token_requerido

load_dotenv()
app = Flask(__name__)
CORS(app)


def limpiar(fila):
    for campo, valor in fila.items():
        if isinstance(valor, Decimal):
            fila[campo] = float(valor)
        elif isinstance(valor, datetime):
            fila[campo] = valor.isoformat()
    return fila


def base_no_disponible(error):
    return jsonify({
        "mensaje": "Base de datos principal no disponible. No se permiten escrituras en este momento."
    }), 503


def error_base_datos(error):
    app.logger.error("Error de base de datos: %s", error)
    return jsonify({"mensaje": "No se pudo completar la operacion"}), 500


def ruta_no_encontrada(error):
    return jsonify({"mensaje": "Ruta no encontrada"}), 404


def metodo_no_permitido(error):
    return jsonify({"mensaje": "Metodo no permitido"}), 405


app.register_error_handler(psycopg2.Error, error_base_datos)
app.register_error_handler(psycopg2.OperationalError, base_no_disponible)
app.register_error_handler(404, ruta_no_encontrada)
app.register_error_handler(405, metodo_no_permitido)


@app.route("/health", methods=["GET"])
def salud():
    return jsonify({"servicio": "inventario", "estado": "ok"})


@app.route("/api/categorias", methods=["GET"])
@token_requerido(("admin", "cliente"))
def listar_categorias():
    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        cur.execute("SELECT * FROM categorias ORDER BY id")
        filas = []
        for fila in cur.fetchall():
            filas.append(limpiar(fila))
        return jsonify(filas)
    finally:
        if conn is not None:
            conn.close()


@app.route("/api/categorias", methods=["POST"])
@token_requerido(("admin",))
def crear_categoria():
    datos = request.get_json(silent=True)
    if not isinstance(datos, dict):
        return jsonify({"mensaje": "Se requiere un objeto JSON"}), 400
    nombre = datos.get("nombre")
    if not isinstance(nombre, str) or not re.fullmatch(r"[A-Za-zÁÉÍÓÚáéíóúÑñÜü0-9 ,]+", nombre):
        return jsonify({"mensaje": "El nombre solo admite letras, numeros, espacios y comas"}), 400
    nombre = nombre.strip()
    if not nombre or len(nombre) > 100:
        return jsonify({"mensaje": "Campo invalido: nombre"}), 400
    estado = datos.get("estado", True)
    if not isinstance(estado, bool):
        return jsonify({"mensaje": "El estado debe ser booleano"}), 400

    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        cur.execute("""
            INSERT INTO categorias (nombre, estado)
            VALUES (%s, %s) RETURNING *
        """, (nombre, estado))
        fila = cur.fetchone()
        conn.commit()
        return jsonify(limpiar(fila)), 201
    except psycopg2.errors.UniqueViolation:
        conn.rollback()
        return jsonify({"mensaje": "La categoria ya existe"}), 409
    except (psycopg2.DataError, psycopg2.IntegrityError):
        conn.rollback()
        return jsonify({"mensaje": "Datos invalidos"}), 400
    finally:
        if conn is not None:
            conn.close()


@app.route("/api/categorias/<int:id>", methods=["PUT"])
@token_requerido(("admin",))
def editar_categoria(id):
    datos = request.get_json(silent=True)
    if not isinstance(datos, dict):
        return jsonify({"mensaje": "Se requiere un objeto JSON"}), 400
    if "nombre" not in datos and "estado" not in datos:
        return jsonify({"mensaje": "No se enviaron campos validos"}), 400
    nombre = datos.get("nombre")
    if "nombre" in datos:
        if not isinstance(nombre, str) or not re.fullmatch(r"[A-Za-zÁÉÍÓÚáéíóúÑñÜü0-9 ,]+", nombre):
            return jsonify({"mensaje": "El nombre solo admite letras, numeros, espacios y comas"}), 400
        nombre = nombre.strip()
        if not nombre or len(nombre) > 100:
            return jsonify({"mensaje": "Campo invalido: nombre"}), 400
    estado = datos.get("estado")
    if "estado" in datos:
        if not isinstance(estado, bool):
            return jsonify({"mensaje": "El estado debe ser booleano"}), 400

    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        cur.execute("""
            UPDATE categorias
            SET nombre = COALESCE(%s, nombre),
                estado = COALESCE(%s, estado)
            WHERE id = %s RETURNING *
        """, (nombre, estado, id))
        fila = cur.fetchone()
        if fila is None:
            conn.rollback()
            return jsonify({"mensaje": "Registro no encontrado"}), 404
        conn.commit()
        return jsonify(limpiar(fila)), 200
    except psycopg2.errors.UniqueViolation:
        conn.rollback()
        return jsonify({"mensaje": "La categoria ya existe"}), 409
    except (psycopg2.DataError, psycopg2.IntegrityError):
        conn.rollback()
        return jsonify({"mensaje": "Datos invalidos"}), 400
    finally:
        if conn is not None:
            conn.close()


@app.route("/api/categorias/<int:id>", methods=["DELETE"])
@token_requerido(("admin",))
def eliminar_categoria(id):
    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        cur.execute("UPDATE categorias SET estado = FALSE WHERE id = %s RETURNING id", (id,))
        fila = cur.fetchone()
        if fila is None:
            conn.rollback()
            return jsonify({"mensaje": "Registro no encontrado"}), 404
        conn.commit()
        return jsonify({"mensaje": "Categoria desactivada"}), 200
    finally:
        if conn is not None:
            conn.close()


@app.route("/api/productos", methods=["GET"])
@token_requerido(("admin", "cliente"))
def listar_productos():
    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        cur.execute("""
            SELECT p.*, c.nombre AS categoria
            FROM productos p JOIN categorias c ON c.id = p.categoria_id
            ORDER BY p.id
        """)
        filas = []
        for fila in cur.fetchall():
            filas.append(limpiar(fila))
        return jsonify(filas)
    finally:
        if conn is not None:
            conn.close()


@app.route("/api/productos", methods=["POST"])
@token_requerido(("admin",))
def crear_producto():
    datos = request.get_json(silent=True)
    if not isinstance(datos, dict):
        return jsonify({"mensaje": "Se requiere un objeto JSON"}), 400
    categoria_id = datos.get("categoria_id")
    if not isinstance(categoria_id, int) or isinstance(categoria_id, bool) or not 1 <= categoria_id <= 2147483647:
        return jsonify({"mensaje": "Campo invalido: categoria_id"}), 400
    nombre = datos.get("nombre")
    if not isinstance(nombre, str) or not re.fullmatch(r"[A-Za-zÁÉÍÓÚáéíóúÑñÜü0-9 ,]+", nombre):
        return jsonify({"mensaje": "El nombre solo admite letras, numeros, espacios y comas"}), 400
    nombre = nombre.strip()
    if not nombre or len(nombre) > 150:
        return jsonify({"mensaje": "Campo invalido: nombre"}), 400
    precio = datos.get("precio")
    if not re.fullmatch(r"\d+(\.\d{1,2})?", str(precio)):
        return jsonify({"mensaje": "El precio debe ser un numero mayor a cero con maximo 2 decimales"}), 400
    precio = Decimal(str(precio))
    if not Decimal("0.01") <= precio <= Decimal("99999999.99"):
        return jsonify({"mensaje": "El precio debe ser un numero mayor a cero con maximo 2 decimales"}), 400
    estado = datos.get("estado", True)
    if not isinstance(estado, bool):
        return jsonify({"mensaje": "El estado debe ser booleano"}), 400

    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        if categoria_id is not None:
            cur.execute("SELECT id FROM categorias WHERE id = %s", (categoria_id,))
            if cur.fetchone() is None:
                return jsonify({"mensaje": "La categoria no existe"}), 400
        cur.execute("""
            INSERT INTO productos (categoria_id, nombre, precio, estado)
            VALUES (%s, %s, %s, %s) RETURNING *
        """, (categoria_id, nombre, precio, estado))
        fila = cur.fetchone()
        conn.commit()
        return jsonify(limpiar(fila)), 201
    except psycopg2.errors.ForeignKeyViolation:
        conn.rollback()
        return jsonify({"mensaje": "La categoria no existe"}), 400
    except (psycopg2.DataError, psycopg2.IntegrityError):
        conn.rollback()
        return jsonify({"mensaje": "Datos invalidos"}), 400
    finally:
        if conn is not None:
            conn.close()


@app.route("/api/productos/<int:id>", methods=["PUT"])
@token_requerido(("admin",))
def editar_producto(id):
    datos = request.get_json(silent=True)
    if not isinstance(datos, dict):
        return jsonify({"mensaje": "Se requiere un objeto JSON"}), 400
    if (
        "categoria_id" not in datos
        and "nombre" not in datos
        and "precio" not in datos
        and "estado" not in datos
    ):
        return jsonify({"mensaje": "No se enviaron campos validos"}), 400
    categoria_id = datos.get("categoria_id")
    if "categoria_id" in datos:
        if not isinstance(categoria_id, int) or isinstance(categoria_id, bool) or not 1 <= categoria_id <= 2147483647:
            return jsonify({"mensaje": "Campo invalido: categoria_id"}), 400
    nombre = datos.get("nombre")
    if "nombre" in datos:
        if not isinstance(nombre, str) or not re.fullmatch(r"[A-Za-zÁÉÍÓÚáéíóúÑñÜü0-9 ,]+", nombre):
            return jsonify({"mensaje": "El nombre solo admite letras, numeros, espacios y comas"}), 400
        nombre = nombre.strip()
        if not nombre or len(nombre) > 150:
            return jsonify({"mensaje": "Campo invalido: nombre"}), 400
    precio = datos.get("precio")
    if "precio" in datos:
        if not re.fullmatch(r"\d+(\.\d{1,2})?", str(precio)):
            return jsonify({"mensaje": "El precio debe ser un numero mayor a cero con maximo 2 decimales"}), 400
        precio = Decimal(str(precio))
        if not Decimal("0.01") <= precio <= Decimal("99999999.99"):
            return jsonify({"mensaje": "El precio debe ser un numero mayor a cero con maximo 2 decimales"}), 400
    estado = datos.get("estado")
    if "estado" in datos:
        if not isinstance(estado, bool):
            return jsonify({"mensaje": "El estado debe ser booleano"}), 400

    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        if categoria_id is not None:
            cur.execute("SELECT id FROM categorias WHERE id = %s", (categoria_id,))
            if cur.fetchone() is None:
                return jsonify({"mensaje": "La categoria no existe"}), 400
        cur.execute("""
            UPDATE productos
            SET categoria_id = COALESCE(%s, categoria_id),
                nombre = COALESCE(%s, nombre),
                precio = COALESCE(%s, precio),
                estado = COALESCE(%s, estado)
            WHERE id = %s RETURNING *
        """, (categoria_id, nombre, precio, estado, id))
        fila = cur.fetchone()
        if fila is None:
            conn.rollback()
            return jsonify({"mensaje": "Registro no encontrado"}), 404
        conn.commit()
        return jsonify(limpiar(fila)), 200
    except psycopg2.errors.ForeignKeyViolation:
        conn.rollback()
        return jsonify({"mensaje": "La categoria no existe"}), 400
    except (psycopg2.DataError, psycopg2.IntegrityError):
        conn.rollback()
        return jsonify({"mensaje": "Datos invalidos"}), 400
    finally:
        if conn is not None:
            conn.close()


@app.route("/api/productos/<int:id>", methods=["DELETE"])
@token_requerido(("admin",))
def eliminar_producto(id):
    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        cur.execute("UPDATE productos SET estado = FALSE WHERE id = %s RETURNING id", (id,))
        fila = cur.fetchone()
        if fila is None:
            conn.rollback()
            return jsonify({"mensaje": "Registro no encontrado"}), 404
        conn.commit()
        return jsonify({"mensaje": "Producto desactivado"}), 200
    finally:
        if conn is not None:
            conn.close()


@app.route("/api/sucursales", methods=["GET"])
@token_requerido(("admin", "cliente"))
def listar_sucursales():
    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        cur.execute("SELECT * FROM sucursales ORDER BY id")
        filas = []
        for fila in cur.fetchall():
            filas.append(limpiar(fila))
        return jsonify(filas)
    finally:
        if conn is not None:
            conn.close()


@app.route("/api/sucursales", methods=["POST"])
@token_requerido(("admin",))
def crear_sucursal():
    datos = request.get_json(silent=True)
    if not isinstance(datos, dict):
        return jsonify({"mensaje": "Se requiere un objeto JSON"}), 400
    nombre = datos.get("nombre")
    if not isinstance(nombre, str) or not re.fullmatch(r"[A-Za-zÁÉÍÓÚáéíóúÑñÜü0-9 ,]+", nombre):
        return jsonify({"mensaje": "El nombre solo admite letras, numeros, espacios y comas"}), 400
    nombre = nombre.strip()
    if not nombre or len(nombre) > 100:
        return jsonify({"mensaje": "Campo invalido: nombre"}), 400
    ciudad = datos.get("ciudad")
    if not isinstance(ciudad, str) or not re.fullmatch(r"[A-Za-zÁÉÍÓÚáéíóúÑñÜü0-9 ,]+", ciudad):
        return jsonify({"mensaje": "El nombre solo admite letras, numeros, espacios y comas"}), 400
    ciudad = ciudad.strip()
    if not ciudad or len(ciudad) > 100:
        return jsonify({"mensaje": "Campo invalido: ciudad"}), 400
    direccion = datos.get("direccion")
    if not isinstance(direccion, str):
        return jsonify({"mensaje": "Campo invalido: direccion"}), 400
    direccion = direccion.strip()
    if not direccion or len(direccion) > 200:
        return jsonify({"mensaje": "Campo invalido: direccion"}), 400
    latitud = datos.get("latitud")
    try:
        latitud = Decimal(str(latitud))
    except InvalidOperation:
        return jsonify({"mensaje": "Campo invalido: latitud"}), 400
    if not latitud.is_finite() or not -90 <= latitud <= 90:
        return jsonify({"mensaje": "Latitud fuera de rango"}), 400
    longitud = datos.get("longitud")
    try:
        longitud = Decimal(str(longitud))
    except InvalidOperation:
        return jsonify({"mensaje": "Campo invalido: longitud"}), 400
    if not longitud.is_finite() or not -180 <= longitud <= 180:
        return jsonify({"mensaje": "Longitud fuera de rango"}), 400
    estado = datos.get("estado", True)
    if not isinstance(estado, bool):
        return jsonify({"mensaje": "El estado debe ser booleano"}), 400

    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        cur.execute("""
            INSERT INTO sucursales (nombre, ciudad, direccion, latitud, longitud, estado)
            VALUES (%s, %s, %s, %s, %s, %s) RETURNING *
        """, (nombre, ciudad, direccion, latitud, longitud, estado))
        fila = cur.fetchone()
        conn.commit()
        return jsonify(limpiar(fila)), 201
    except (psycopg2.DataError, psycopg2.IntegrityError):
        conn.rollback()
        return jsonify({"mensaje": "Datos invalidos"}), 400
    finally:
        if conn is not None:
            conn.close()


@app.route("/api/sucursales/<int:id>", methods=["PUT"])
@token_requerido(("admin",))
def editar_sucursal(id):
    datos = request.get_json(silent=True)
    if not isinstance(datos, dict):
        return jsonify({"mensaje": "Se requiere un objeto JSON"}), 400
    if (
        "nombre" not in datos
        and "ciudad" not in datos
        and "direccion" not in datos
        and "latitud" not in datos
        and "longitud" not in datos
        and "estado" not in datos
    ):
        return jsonify({"mensaje": "No se enviaron campos validos"}), 400
    nombre = datos.get("nombre")
    if "nombre" in datos:
        if not isinstance(nombre, str) or not re.fullmatch(r"[A-Za-zÁÉÍÓÚáéíóúÑñÜü0-9 ,]+", nombre):
            return jsonify({"mensaje": "El nombre solo admite letras, numeros, espacios y comas"}), 400
        nombre = nombre.strip()
        if not nombre or len(nombre) > 100:
            return jsonify({"mensaje": "Campo invalido: nombre"}), 400
    ciudad = datos.get("ciudad")
    if "ciudad" in datos:
        if not isinstance(ciudad, str) or not re.fullmatch(r"[A-Za-zÁÉÍÓÚáéíóúÑñÜü0-9 ,]+", ciudad):
            return jsonify({"mensaje": "El nombre solo admite letras, numeros, espacios y comas"}), 400
        ciudad = ciudad.strip()
        if not ciudad or len(ciudad) > 100:
            return jsonify({"mensaje": "Campo invalido: ciudad"}), 400
    direccion = datos.get("direccion")
    if "direccion" in datos:
        if not isinstance(direccion, str):
            return jsonify({"mensaje": "Campo invalido: direccion"}), 400
        direccion = direccion.strip()
        if not direccion or len(direccion) > 200:
            return jsonify({"mensaje": "Campo invalido: direccion"}), 400
    latitud = datos.get("latitud")
    if "latitud" in datos:
        try:
            latitud = Decimal(str(latitud))
        except InvalidOperation:
            return jsonify({"mensaje": "Campo invalido: latitud"}), 400
        if not latitud.is_finite() or not -90 <= latitud <= 90:
            return jsonify({"mensaje": "Latitud fuera de rango"}), 400
    longitud = datos.get("longitud")
    if "longitud" in datos:
        try:
            longitud = Decimal(str(longitud))
        except InvalidOperation:
            return jsonify({"mensaje": "Campo invalido: longitud"}), 400
        if not longitud.is_finite() or not -180 <= longitud <= 180:
            return jsonify({"mensaje": "Longitud fuera de rango"}), 400
    estado = datos.get("estado")
    if "estado" in datos:
        if not isinstance(estado, bool):
            return jsonify({"mensaje": "El estado debe ser booleano"}), 400

    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        cur.execute("""
            UPDATE sucursales
            SET nombre = COALESCE(%s, nombre),
                ciudad = COALESCE(%s, ciudad),
                direccion = COALESCE(%s, direccion),
                latitud = COALESCE(%s, latitud),
                longitud = COALESCE(%s, longitud),
                estado = COALESCE(%s, estado)
            WHERE id = %s RETURNING *
        """, (nombre, ciudad, direccion, latitud, longitud, estado, id))
        fila = cur.fetchone()
        if fila is None:
            conn.rollback()
            return jsonify({"mensaje": "Registro no encontrado"}), 404
        conn.commit()
        return jsonify(limpiar(fila)), 200
    except (psycopg2.DataError, psycopg2.IntegrityError):
        conn.rollback()
        return jsonify({"mensaje": "Datos invalidos"}), 400
    finally:
        if conn is not None:
            conn.close()


@app.route("/api/sucursales/<int:id>", methods=["DELETE"])
@token_requerido(("admin",))
def eliminar_sucursal(id):
    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        cur.execute("UPDATE sucursales SET estado = FALSE WHERE id = %s RETURNING id", (id,))
        fila = cur.fetchone()
        if fila is None:
            conn.rollback()
            return jsonify({"mensaje": "Registro no encontrado"}), 404
        conn.commit()
        return jsonify({"mensaje": "Sucursal desactivada"}), 200
    finally:
        if conn is not None:
            conn.close()


@app.route("/api/sucursales/<int:id>/inventario", methods=["GET"])
@token_requerido(("admin", "cliente"))
def listar_inventario_sucursal(id):
    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        cur.execute("SELECT id FROM sucursales WHERE id = %s", (id,))
        if cur.fetchone() is None:
            return jsonify({"mensaje": "Sucursal no encontrada"}), 404
        cur.execute("""
            SELECT i.id, i.producto_id, p.nombre AS producto, p.precio,
                   i.stock, p.estado AS estado_producto
            FROM inventarios i JOIN productos p ON p.id = i.producto_id
            WHERE i.sucursal_id = %s ORDER BY i.id
        """, (id,))
        filas = []
        for fila in cur.fetchall():
            filas.append(limpiar(fila))
        return jsonify(filas)
    finally:
        if conn is not None:
            conn.close()


@app.route("/api/clientes", methods=["GET"])
@token_requerido(("admin",))
def listar_clientes():
    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        cur.execute("SELECT * FROM clientes ORDER BY id")
        filas = []
        for fila in cur.fetchall():
            filas.append(limpiar(fila))
        return jsonify(filas)
    finally:
        if conn is not None:
            conn.close()


@app.route("/api/clientes", methods=["POST"])
@token_requerido(("admin",))
def crear_cliente():
    datos = request.get_json(silent=True)
    if not isinstance(datos, dict):
        return jsonify({"mensaje": "Se requiere un objeto JSON"}), 400
    cedula = datos.get("cedula")
    if not isinstance(cedula, str):
        return jsonify({"mensaje": "Campo invalido: cedula"}), 400
    cedula = cedula.strip()
    if not re.fullmatch(r"[0-9]{10}", cedula):
        return jsonify({"mensaje": "La cedula debe tener 10 digitos"}), 400
    nombres = datos.get("nombres")
    if not isinstance(nombres, str) or not re.fullmatch(r"[A-Za-zÁÉÍÓÚáéíóúÑñÜü0-9 ,]+", nombres):
        return jsonify({"mensaje": "El nombre solo admite letras, numeros, espacios y comas"}), 400
    nombres = nombres.strip()
    if not nombres or len(nombres) > 150:
        return jsonify({"mensaje": "Campo invalido: nombres"}), 400
    correo = datos.get("correo")
    if not isinstance(correo, str):
        return jsonify({"mensaje": "Campo invalido: correo"}), 400
    correo = correo.strip()
    if not correo or len(correo) > 150:
        return jsonify({"mensaje": "Campo invalido: correo"}), 400
    if "@" not in correo:
        return jsonify({"mensaje": "El correo debe contener @"}), 400
    telefono = datos.get("telefono")
    if "telefono" in datos and telefono is not None:
        if not isinstance(telefono, str):
            return jsonify({"mensaje": "Campo invalido: telefono"}), 400
        telefono = telefono.strip()
        if len(telefono) > 15:
            return jsonify({"mensaje": "Campo invalido: telefono"}), 400
    estado = datos.get("estado", True)
    if not isinstance(estado, bool):
        return jsonify({"mensaje": "El estado debe ser booleano"}), 400

    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        cur.execute("""
            INSERT INTO clientes (cedula, nombres, correo, telefono, estado)
            VALUES (%s, %s, %s, %s, %s) RETURNING *
        """, (cedula, nombres, correo, telefono, estado))
        fila = cur.fetchone()
        conn.commit()
        return jsonify(limpiar(fila)), 201
    except psycopg2.errors.UniqueViolation:
        conn.rollback()
        return jsonify({"mensaje": "La cedula ya existe"}), 409
    except (psycopg2.DataError, psycopg2.IntegrityError):
        conn.rollback()
        return jsonify({"mensaje": "Datos invalidos"}), 400
    finally:
        if conn is not None:
            conn.close()


@app.route("/api/clientes/<int:id>", methods=["PUT"])
@token_requerido(("admin",))
def editar_cliente(id):
    datos = request.get_json(silent=True)
    if not isinstance(datos, dict):
        return jsonify({"mensaje": "Se requiere un objeto JSON"}), 400
    if (
        "cedula" not in datos
        and "nombres" not in datos
        and "correo" not in datos
        and "telefono" not in datos
        and "estado" not in datos
    ):
        return jsonify({"mensaje": "No se enviaron campos validos"}), 400
    cedula = datos.get("cedula")
    if "cedula" in datos:
        if not isinstance(cedula, str):
            return jsonify({"mensaje": "Campo invalido: cedula"}), 400
        cedula = cedula.strip()
        if not re.fullmatch(r"[0-9]{10}", cedula):
            return jsonify({"mensaje": "La cedula debe tener 10 digitos"}), 400
    nombres = datos.get("nombres")
    if "nombres" in datos:
        if not isinstance(nombres, str) or not re.fullmatch(r"[A-Za-zÁÉÍÓÚáéíóúÑñÜü0-9 ,]+", nombres):
            return jsonify({"mensaje": "El nombre solo admite letras, numeros, espacios y comas"}), 400
        nombres = nombres.strip()
        if not nombres or len(nombres) > 150:
            return jsonify({"mensaje": "Campo invalido: nombres"}), 400
    correo = datos.get("correo")
    if "correo" in datos:
        if not isinstance(correo, str):
            return jsonify({"mensaje": "Campo invalido: correo"}), 400
        correo = correo.strip()
        if not correo or len(correo) > 150:
            return jsonify({"mensaje": "Campo invalido: correo"}), 400
        if "@" not in correo:
            return jsonify({"mensaje": "El correo debe contener @"}), 400
    telefono = datos.get("telefono")
    if "telefono" in datos and telefono is not None:
        if not isinstance(telefono, str):
            return jsonify({"mensaje": "Campo invalido: telefono"}), 400
        telefono = telefono.strip()
        if len(telefono) > 15:
            return jsonify({"mensaje": "Campo invalido: telefono"}), 400
    estado = datos.get("estado")
    if "estado" in datos:
        if not isinstance(estado, bool):
            return jsonify({"mensaje": "El estado debe ser booleano"}), 400

    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        cur.execute("""
            UPDATE clientes
            SET cedula = COALESCE(%s, cedula),
                nombres = COALESCE(%s, nombres),
                correo = COALESCE(%s, correo),
                telefono = CASE WHEN %s THEN %s ELSE telefono END,
                estado = COALESCE(%s, estado)
            WHERE id = %s RETURNING *
        """, (cedula, nombres, correo, ("telefono" in datos), telefono, estado, id))
        fila = cur.fetchone()
        if fila is None:
            conn.rollback()
            return jsonify({"mensaje": "Registro no encontrado"}), 404
        conn.commit()
        return jsonify(limpiar(fila)), 200
    except psycopg2.errors.UniqueViolation:
        conn.rollback()
        return jsonify({"mensaje": "La cedula ya existe"}), 409
    except (psycopg2.DataError, psycopg2.IntegrityError):
        conn.rollback()
        return jsonify({"mensaje": "Datos invalidos"}), 400
    finally:
        if conn is not None:
            conn.close()


@app.route("/api/clientes/<int:id>", methods=["DELETE"])
@token_requerido(("admin",))
def eliminar_cliente(id):
    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        cur.execute("UPDATE clientes SET estado = FALSE WHERE id = %s RETURNING id", (id,))
        fila = cur.fetchone()
        if fila is None:
            conn.rollback()
            return jsonify({"mensaje": "Registro no encontrado"}), 404
        conn.commit()
        return jsonify({"mensaje": "Cliente desactivado"}), 200
    finally:
        if conn is not None:
            conn.close()


@app.route("/api/inventarios", methods=["GET"])
@token_requerido(("admin", "cliente"))
def listar_inventarios():
    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        cur.execute("""
            SELECT i.*, s.nombre AS sucursal, p.nombre AS producto
            FROM inventarios i
            JOIN sucursales s ON s.id = i.sucursal_id
            JOIN productos p ON p.id = i.producto_id
            ORDER BY i.id
        """)
        filas = []
        for fila in cur.fetchall():
            filas.append(limpiar(fila))
        return jsonify(filas)
    finally:
        if conn is not None:
            conn.close()


@app.route("/api/inventarios", methods=["POST"])
@token_requerido(("admin",))
def crear_inventario():
    datos = request.get_json(silent=True)
    if not isinstance(datos, dict):
        return jsonify({"mensaje": "Se requiere un objeto JSON"}), 400
    sucursal_id = datos.get("sucursal_id")
    if not isinstance(sucursal_id, int) or isinstance(sucursal_id, bool) or not 1 <= sucursal_id <= 2147483647:
        return jsonify({"mensaje": "Campo invalido: sucursal_id"}), 400
    producto_id = datos.get("producto_id")
    if not isinstance(producto_id, int) or isinstance(producto_id, bool) or not 1 <= producto_id <= 2147483647:
        return jsonify({"mensaje": "Campo invalido: producto_id"}), 400
    stock = datos.get("stock")
    if not isinstance(stock, int) or isinstance(stock, bool) or not 0 <= stock <= 2147483647:
        return jsonify({"mensaje": "Campo invalido: stock"}), 400

    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        cur.execute("""
            INSERT INTO inventarios (sucursal_id, producto_id, stock)
            VALUES (%s, %s, %s) RETURNING *
        """, (sucursal_id, producto_id, stock))
        fila = cur.fetchone()
        conn.commit()
        return jsonify(limpiar(fila)), 201
    except psycopg2.errors.UniqueViolation:
        conn.rollback()
        return jsonify({"mensaje": "El producto ya tiene inventario en esta sucursal"}), 409
    except psycopg2.errors.ForeignKeyViolation:
        conn.rollback()
        return jsonify({"mensaje": "La sucursal o el producto no existe"}), 400
    except (psycopg2.DataError, psycopg2.IntegrityError):
        conn.rollback()
        return jsonify({"mensaje": "Datos invalidos"}), 400
    finally:
        if conn is not None:
            conn.close()


@app.route("/api/inventarios/stock-bajo", methods=["GET"])
@token_requerido(("admin",))
def listar_stock_bajo():
    try:
        umbral = int(request.args.get("umbral", "5"))
    except ValueError:
        return jsonify({"mensaje": "El umbral debe ser un entero entre 0 y 1000"}), 400
    if not 0 <= umbral <= 1000:
        return jsonify({"mensaje": "El umbral debe ser un entero entre 0 y 1000"}), 400

    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        cur.execute("""
            SELECT i.*, s.nombre AS sucursal, p.nombre AS producto
            FROM inventarios i
            JOIN sucursales s ON s.id = i.sucursal_id
            JOIN productos p ON p.id = i.producto_id
            WHERE i.stock <= %s AND s.estado AND p.estado
            ORDER BY i.stock, i.id
        """, (umbral,))
        return jsonify([limpiar(fila) for fila in cur.fetchall()])
    finally:
        if conn is not None:
            conn.close()


@app.route("/api/inventarios/<int:id>", methods=["PUT"])
@token_requerido(("admin",))
def editar_inventario(id):
    datos = request.get_json(silent=True)
    if not isinstance(datos, dict):
        return jsonify({"mensaje": "Se requiere un objeto JSON"}), 400
    stock = datos.get("stock")
    if not isinstance(stock, int) or isinstance(stock, bool) or not 0 <= stock <= 2147483647:
        return jsonify({"mensaje": "Campo invalido: stock"}), 400

    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        cur.execute("""
            UPDATE inventarios
            SET stock = %s
            WHERE id = %s RETURNING *
        """, (stock, id))
        fila = cur.fetchone()
        if fila is None:
            conn.rollback()
            return jsonify({"mensaje": "Registro no encontrado"}), 404
        conn.commit()
        return jsonify(limpiar(fila)), 200
    except (psycopg2.DataError, psycopg2.IntegrityError):
        conn.rollback()
        return jsonify({"mensaje": "Datos invalidos"}), 400
    finally:
        if conn is not None:
            conn.close()


@app.route("/api/inventarios/<int:id>", methods=["DELETE"])
@token_requerido(("admin",))
def eliminar_inventario(id):
    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        cur.execute("DELETE FROM inventarios WHERE id = %s RETURNING id", (id,))
        fila = cur.fetchone()
        if fila is None:
            conn.rollback()
            return jsonify({"mensaje": "Registro no encontrado"}), 404
        conn.commit()
        return jsonify({"mensaje": "Inventario eliminado"}), 200
    finally:
        if conn is not None:
            conn.close()


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=int(os.getenv("PUERTO", "5003")), debug=False)
