import os
from datetime import datetime
from decimal import Decimal
from math import asin, cos, radians, sin, sqrt

import psycopg2
from flask import Flask, g, jsonify, request
from flask_cors import CORS
from psycopg2.extras import RealDictCursor

from conexion import get_connection
from seguridad import token_requerido

app = Flask(__name__)
CORS(app)
ROLES = ("admin", "cliente")
MENSAJE_BD = "Base de datos principal no disponible. No se permiten escrituras en este momento."


def limpiar(fila):
    for clave, valor in fila.items():
        if isinstance(valor, Decimal):
            fila[clave] = float(valor)
        elif isinstance(valor, datetime):
            fila[clave] = valor.isoformat()
    return fila


def calcular_distancia(lat1, lon1, lat2, lon2):
    lat1, lon1, lat2, lon2 = map(radians, (lat1, lon1, lat2, lon2))
    valor = sin((lat2 - lat1) / 2) ** 2
    valor += cos(lat1) * cos(lat2) * sin((lon2 - lon1) / 2) ** 2
    return round(6371 * 2 * asin(sqrt(min(1, valor))), 2)


def id_valido(valor):
    return type(valor) is int and 0 < valor <= 2147483647


@app.post("/api/logistica/asignar")
@token_requerido(ROLES)
def asignar_sucursal():
    datos = request.get_json(silent=True)
    if not isinstance(datos, dict):
        return jsonify(mensaje="El cuerpo debe ser un objeto JSON"), 400

    latitud = datos.get("latitud")
    longitud = datos.get("longitud")
    if (type(latitud) not in (int, float) or not -90 <= latitud <= 90
            or type(longitud) not in (int, float) or not -180 <= longitud <= 180):
        return jsonify(mensaje="Latitud o longitud invalida"), 400

    productos = datos.get("productos")
    if not isinstance(productos, list) or not productos:
        return jsonify(mensaje="Debe enviar al menos un producto"), 400

    cantidades = {}
    for producto in productos:
        if not isinstance(producto, dict) or not id_valido(producto.get("producto_id")):
            return jsonify(mensaje="producto_id invalido"), 400
        cantidad = producto.get("cantidad")
        if type(cantidad) is not int or cantidad <= 0:
            return jsonify(mensaje="La cantidad debe ser mayor a cero"), 400
        producto_id = producto["producto_id"]
        cantidades[producto_id] = cantidades.get(producto_id, 0) + cantidad

    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        cur.execute("""
            SELECT s.id, s.nombre, s.ciudad, s.latitud, s.longitud, i.producto_id, i.stock
            FROM sucursales s
            LEFT JOIN inventarios i ON i.sucursal_id = s.id AND i.producto_id = ANY(%s)
            WHERE s.estado = TRUE
        """, (list(cantidades),))
        sucursales = {}
        existencias = {}
        for fila in cur.fetchall():
            sucursal_id = fila["id"]
            producto_id = fila.pop("producto_id")
            stock = fila.pop("stock")
            if sucursal_id not in sucursales:
                sucursal = limpiar(fila)
                sucursal["distancia_km"] = calcular_distancia(
                    latitud, longitud, sucursal["latitud"], sucursal["longitud"]
                )
                sucursales[sucursal_id] = sucursal
                existencias[sucursal_id] = {}
            if producto_id is not None:
                existencias[sucursal_id][producto_id] = stock

        candidatas = sorted(sucursales.values(), key=lambda s: (s["distancia_km"], s["id"]))
        for sucursal in candidatas:
            stock = existencias[sucursal["id"]]
            sucursal["tiene_stock"] = all(
                stock.get(producto_id, 0) >= cantidad
                for producto_id, cantidad in cantidades.items()
            )

        asignada = next((s for s in candidatas if s["tiene_stock"]), None)
        if asignada is None:
            return jsonify(
                mensaje="Ninguna sucursal tiene stock suficiente para todos los productos",
                sucursales=candidatas,
            ), 409
        return jsonify(
            sucursal_id=asignada["id"], sucursal=asignada["nombre"],
            distancia_km=asignada["distancia_km"], sucursales=candidatas,
        ), 200
    except psycopg2.OperationalError:
        return jsonify(mensaje=MENSAJE_BD), 503
    finally:
        if conn is not None:
            conn.close()


@app.post("/api/despachos")
@token_requerido(ROLES)
def crear_despacho():
    datos = request.get_json(silent=True)
    if not isinstance(datos, dict) or not id_valido(datos.get("pedido_id")):
        return jsonify(mensaje="pedido_id invalido"), 400

    pedido_id = datos["pedido_id"]
    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        cur.execute("""
            SELECT p.direccion_destino, p.latitud_destino, p.longitud_destino,
                   p.distancia_km, p.estado, p.cliente_id, f.id AS factura_id
            FROM pedidos p LEFT JOIN facturas f ON f.pedido_id = p.id
            WHERE p.id = %s
        """, (pedido_id,))
        pedido = cur.fetchone()
        if pedido is None:
            return jsonify(mensaje="Pedido no encontrado"), 404
        if g.usuario["rol"] == "cliente" and pedido["cliente_id"] != g.usuario.get("cliente_id"):
            return jsonify(mensaje="Pedido no encontrado"), 404
        if pedido["estado"] != "FACTURADO" or pedido["factura_id"] is None:
            return jsonify(mensaje="El pedido debe estar facturado antes del despacho"), 409

        costo_envio = round(Decimal("2.50") + Decimal("0.50") * pedido["distancia_km"], 2)
        cur.execute("""
            INSERT INTO despachos (pedido_id, direccion, latitud_destino, longitud_destino,
                                   costo_envio, estado)
            VALUES (%s, %s, %s, %s, %s, %s)
            ON CONFLICT (pedido_id) DO NOTHING
            RETURNING *
        """, (pedido_id, pedido["direccion_destino"], pedido["latitud_destino"],
              pedido["longitud_destino"], costo_envio, "EN_PREPARACION"))
        despacho = cur.fetchone()
        codigo = 201
        if despacho is None:
            cur.execute("SELECT * FROM despachos WHERE pedido_id = %s", (pedido_id,))
            despacho = cur.fetchone()
            codigo = 200
        conn.commit()
        return jsonify(limpiar(despacho)), codigo
    except psycopg2.OperationalError:
        return jsonify(mensaje=MENSAJE_BD), 503
    finally:
        if conn is not None:
            conn.close()


@app.get("/api/despachos")
@app.get("/api/despachos/<int:despacho_id>")
@token_requerido(ROLES)
def obtener_despachos(despacho_id=None):
    if despacho_id is not None and not id_valido(despacho_id):
        return jsonify(mensaje="Despacho no encontrado"), 404
    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        consulta = """
            SELECT d.*, c.nombres AS cliente, s.nombre AS sucursal, p.total AS total
            FROM despachos d
            JOIN pedidos p ON p.id = d.pedido_id
            JOIN clientes c ON c.id = p.cliente_id
            JOIN sucursales s ON s.id = p.sucursal_id
        """
        if despacho_id is None:
            if g.usuario["rol"] == "cliente":
                cur.execute(consulta + " WHERE p.cliente_id = %s ORDER BY d.id",
                            (g.usuario["cliente_id"],))
            else:
                cur.execute(consulta + " ORDER BY d.id")
            return jsonify([limpiar(fila) for fila in cur.fetchall()]), 200

        if g.usuario["rol"] == "cliente":
            cur.execute(consulta + " WHERE d.id = %s AND p.cliente_id = %s",
                        (despacho_id, g.usuario["cliente_id"]))
        else:
            cur.execute(consulta + " WHERE d.id = %s", (despacho_id,))
        despacho = cur.fetchone()
        if despacho is None:
            return jsonify(mensaje="Despacho no encontrado"), 404
        return jsonify(limpiar(despacho)), 200
    except psycopg2.OperationalError:
        return jsonify(mensaje=MENSAJE_BD), 503
    finally:
        if conn is not None:
            conn.close()


@app.route("/api/despachos/<int:despacho_id>/estado", methods=["PUT"])
@token_requerido(("admin",))
def actualizar_estado_despacho(despacho_id):
    datos = request.get_json(silent=True)
    if not isinstance(datos, dict):
        return jsonify({"mensaje": "Se requiere un objeto JSON"}), 400
    estado = datos.get("estado")
    if estado not in ("EN_PREPARACION", "EN_CAMINO", "ENTREGADO"):
        return jsonify({"mensaje": "Estado de despacho invalido"}), 400
    if not 0 < despacho_id <= 2147483647:
        return jsonify({"mensaje": "Despacho no encontrado"}), 404

    conn = None
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        cur.execute("""
            SELECT estado FROM despachos WHERE id = %s FOR UPDATE
        """, (despacho_id,))
        despacho = cur.fetchone()
        if despacho is None:
            conn.rollback()
            return jsonify({"mensaje": "Despacho no encontrado"}), 404

        estado_actual = despacho["estado"]
        if not ((estado_actual == "EN_PREPARACION" and estado == "EN_CAMINO")
                or (estado_actual == "EN_CAMINO" and estado == "ENTREGADO")):
            conn.rollback()
            return jsonify({"mensaje": "Transicion de estado no permitida"}), 409

        cur.execute("""
            UPDATE despachos SET estado = %s WHERE id = %s RETURNING *
        """, (estado, despacho_id))
        despacho = cur.fetchone()
        conn.commit()
        return jsonify(limpiar(despacho)), 200
    except psycopg2.OperationalError:
        return jsonify({"mensaje": MENSAJE_BD}), 503
    finally:
        if conn is not None:
            conn.close()


@app.get("/health")
def salud():
    return jsonify(servicio="logistica", estado="ok")


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=int(os.getenv("PUERTO", "5005")), debug=False)
