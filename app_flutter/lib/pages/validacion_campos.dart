import 'package:flutter/services.dart';

const letrasNombre = 'A-Za-zÁÉÍÓÚáéíóúÑñÜü0-9 ,';
final patronNombre = RegExp('^[$letrasNombre]+\$');
final patronDireccion = RegExp('^[$letrasNombre.#-]+\$');
final patronCorreo = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
final patronPrecio = RegExp(r'^\d+(\.\d{1,2})?$');
final patronCoordenada = RegExp(r'^-?\d+(\.\d+)?$');
final patronCedula = RegExp(r'^\d{10}$');
final patronTelefono = RegExp(r'^\d{0,15}$');
final patronStock = RegExp(r'^\d+$');

TextInputFormatter formatoCompleto(RegExp patron) {
  return TextInputFormatter.withFunction(
    (anterior, nuevo) => patron.hasMatch(nuevo.text) ? nuevo : anterior,
  );
}

String? validarNombre(String? texto, int maximo) {
  final valor = texto?.trim() ?? '';
  if (!patronNombre.hasMatch(valor) || valor.length > maximo) {
    return 'Usa letras, números, espacios y comas (máximo $maximo).';
  }
  return null;
}

String? validarDireccion(String? texto) {
  final valor = texto?.trim() ?? '';
  if (!patronDireccion.hasMatch(valor) || valor.length > 200) {
    return 'Usa letras, números, espacios, comas, puntos, # y guiones.';
  }
  return null;
}

String? validarCorreo(String? texto) {
  final valor = texto?.trim() ?? '';
  if (!patronCorreo.hasMatch(valor) || valor.length > 150) {
    return 'Ingresa un correo válido.';
  }
  return null;
}

String? validarPrecio(String? texto) {
  final valor = texto ?? '';
  final numero = double.tryParse(valor);
  if (!patronPrecio.hasMatch(valor) ||
      numero == null ||
      !numero.isFinite ||
      numero <= 0 ||
      numero >= 100000000) {
    return 'Ingresa un precio mayor a cero, con hasta dos decimales.';
  }
  return null;
}

String? validarCoordenada(String? texto, int limite) {
  final valor = texto ?? '';
  final numero = double.tryParse(valor);
  if (!patronCoordenada.hasMatch(valor) ||
      numero == null ||
      numero < -limite ||
      numero > limite) {
    return 'Ingresa un número entre -$limite y $limite.';
  }
  return null;
}

String? validarCedula(String? texto) => patronCedula.hasMatch(texto ?? '')
    ? null
    : 'Ingresa exactamente 10 dígitos.';

String? validarTelefono(String? texto) =>
    patronTelefono.hasMatch(texto ?? '') ? null : 'Usa hasta 15 dígitos.';

String? validarPassword(String? texto) =>
    (texto ?? '').length >= 6 ? null : 'Usa al menos 6 caracteres.';

String? confirmarPassword(String? texto, String clave) =>
    texto == clave ? null : 'Las contraseñas no coinciden.';

String? validarStock(String? texto) {
  final valor = texto ?? '';
  final numero = int.tryParse(valor);
  if (!patronStock.hasMatch(valor) || numero == null || numero > 2147483647) {
    return 'Ingresa una cantidad entera válida, desde cero.';
  }
  return null;
}
