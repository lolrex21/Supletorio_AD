import os
from functools import wraps

import jwt
from flask import g, jsonify, request


def token_requerido(roles):
    def decorar(funcion):
        @wraps(funcion)
        def verificar(*args, **kwargs):
            esquema, _, token = request.headers.get("Authorization", "").partition(" ")
            if esquema != "Bearer" or not token.strip():
                return jsonify(mensaje="Token invalido o no enviado"), 401
            secreto = os.getenv("JWT_SECRET")
            if not secreto:
                return jsonify(mensaje="Token invalido o no enviado"), 401
            try:
                datos = jwt.decode(token.strip(), secreto, algorithms=["HS256"],
                                   options={"require": ["id", "nombre", "rol", "exp"]})
            except jwt.ExpiredSignatureError:
                return jsonify(mensaje="Token expirado"), 401
            except jwt.InvalidTokenError:
                return jsonify(mensaje="Token invalido o no enviado"), 401
            if datos["rol"] not in roles:
                return jsonify(mensaje="No tiene permisos para esta operacion"), 403
            datos.setdefault("cliente_id", None)
            g.usuario = datos
            return funcion(*args, **kwargs)
        return verificar
    return decorar
