import os
from datetime import datetime
from decimal import Decimal
from xml.etree import ElementTree as ET

import psycopg2
from dotenv import load_dotenv
from flask import Flask, Response, jsonify, request, send_file
from flask_cors import CORS
from psycopg2.extras import RealDictCursor

from conexion import get_connection

load_dotenv()

app = Flask(__name__)
CORS(app)

SOAP = "http://schemas.xmlsoap.org/soap/envelope/"
FACTURACION = "http://distristore.com/facturacion"

ET.register_namespace("soap", SOAP)
ET.register_namespace("tns", FACTURACION)


def crear_sobre():
    sobre = ET.Element(f"{{{SOAP}}}Envelope")
    cuerpo = ET.SubElement(sobre, f"{{{SOAP}}}Body")
    return sobre, cuerpo


def agregar_texto(padre, etiqueta, valor):
    ET.SubElement(padre, etiqueta).text = str(valor)


def responder_xml(sobre, estado=200):
    return Response(
        ET.tostring(sobre, encoding="utf-8", xml_declaration=True),
        status=estado,
        mimetype="text/xml",
    )


def responder_fallo(codigo, mensaje):
    sobre, cuerpo = crear_sobre()
    fallo = ET.SubElement(cuerpo, f"{{{SOAP}}}Fault")
    agregar_texto(fallo, "faultcode", f"soap:{codigo}")
    agregar_texto(fallo, "faultstring", mensaje)
    return responder_xml(sobre, 500)


def responder_factura(factura, duplicada):
    sobre, cuerpo = crear_sobre()
    respuesta = ET.SubElement(cuerpo, f"{{{FACTURACION}}}GenerarFacturaResponse")
    for campo in ("numero", "subtotal", "impuesto", "total"):
        agregar_texto(respuesta, campo, factura[campo])
    agregar_texto(respuesta, "duplicada", "true" if duplicada else "false")
    agregar_texto(respuesta, "xml_factura", factura["xml"])
    return responder_xml(sobre)


def construir_factura(numero, fecha, pedido, detalles, subtotal, impuesto, total):
    factura = ET.Element("factura")
    agregar_texto(factura, "numero", numero)
    agregar_texto(factura, "fecha", fecha.isoformat())
    cliente = ET.SubElement(factura, "cliente")
    for campo in ("cedula", "nombres", "correo"):
        agregar_texto(cliente, campo, pedido[campo])

    productos = ET.SubElement(factura, "productos")
    for detalle in detalles:
        producto = ET.SubElement(productos, "producto")
        for campo in ("nombre", "cantidad", "precio", "subtotal"):
            agregar_texto(producto, campo, detalle[campo])

    agregar_texto(factura, "subtotal", subtotal)
    ET.SubElement(factura, "impuesto", porcentaje="15").text = str(impuesto)
    agregar_texto(factura, "total", total)
    return ET.tostring(factura, encoding="unicode")


@app.route("/soap", methods=["POST"])
def generar_factura():
    try:
        sobre = ET.fromstring(request.get_data())
        if sobre.tag != f"{{{SOAP}}}Envelope":
            raise ValueError
        cuerpo = sobre.find(f"{{{SOAP}}}Body")
        if cuerpo is None:
            raise ValueError
        operacion = cuerpo.find("{*}GenerarFactura")
        if operacion is None:
            raise ValueError
        pedido_id = int(operacion.findtext(".//{*}pedido_id", default=""))
    except (ET.ParseError, ValueError):
        return responder_fallo("Client", "Solicitud SOAP invalida")

    conn = None
    cur = None
    consulta_factura = """
        SELECT numero, subtotal, impuesto, total, xml
        FROM facturas WHERE pedido_id = %s
    """
    try:
        conn = get_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)
        cur.execute("""
            SELECT c.cedula, c.nombres, c.correo
            FROM pedidos p JOIN clientes c ON c.id = p.cliente_id
            WHERE p.id = %s
        """, (pedido_id,))
        pedido = cur.fetchone()
        if pedido is None:
            conn.rollback()
            return responder_fallo("Client", "Pedido no existe")

        cur.execute(consulta_factura, (pedido_id,))
        factura = cur.fetchone()
        if factura is not None:
            conn.commit()
            return responder_factura(factura, True)

        cur.execute("""
            SELECT p.nombre, d.cantidad, d.precio, d.subtotal
            FROM detalle_pedido d JOIN productos p ON p.id = d.producto_id
            WHERE d.pedido_id = %s ORDER BY d.id
        """, (pedido_id,))
        detalles = cur.fetchall()

        numero = f"FAC-{pedido_id:06d}"
        fecha = datetime.now()
        subtotal = sum((detalle["subtotal"] for detalle in detalles), Decimal("0.00"))
        impuesto = round(subtotal * Decimal("0.15"), 2)
        total = subtotal + impuesto
        xml = construir_factura(numero, fecha, pedido, detalles, subtotal, impuesto, total)

        cur.execute("""
            INSERT INTO facturas (pedido_id, numero, fecha, subtotal, impuesto, total, xml)
            VALUES (%s, %s, %s, %s, %s, %s, %s)
            ON CONFLICT (pedido_id) DO NOTHING
        """, (pedido_id, numero, fecha, subtotal, impuesto, total, xml))
        duplicada = cur.rowcount == 0
        cur.execute(consulta_factura, (pedido_id,))
        factura = cur.fetchone()
        conn.commit()
        return responder_factura(factura, duplicada)
    except psycopg2.OperationalError:
        return responder_fallo("Server", "Base de datos no disponible")
    except psycopg2.Error:
        if conn is not None and not conn.closed:
            conn.rollback()
        return responder_fallo("Server", "No se pudo generar la factura")
    finally:
        if cur is not None:
            cur.close()
        if conn is not None:
            conn.close()


@app.route("/soap", methods=["GET"])
def servir_wsdl():
    if "wsdl" not in request.args:
        return jsonify({"mensaje": "Use /soap?wsdl para consultar el contrato"}), 400
    return send_file("factura.wsdl", mimetype="text/xml")


@app.route("/soap/wsdl", methods=["GET"])
def servir_archivo_wsdl():
    return send_file("factura.wsdl", mimetype="text/xml")


@app.route("/health", methods=["GET"])
def salud():
    return jsonify({"servicio": "facturacion", "estado": "ok"})


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=int(os.getenv("PUERTO", "5004")), debug=False)
