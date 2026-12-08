import 'despacho.dart';
import 'factura.dart';

class ResultadoFacturacion {
  final String mensaje;
  final Factura factura;
  final bool duplicada;
  final Despacho? despacho;

  const ResultadoFacturacion(
    this.mensaje,
    this.factura,
    this.duplicada,
    this.despacho,
  );

  factory ResultadoFacturacion.fromJson(Map<String, dynamic> json) =>
      ResultadoFacturacion(
        json['mensaje'] as String,
        Factura.fromJson(json['factura'] as Map<String, dynamic>),
        json['duplicada'] as bool,
        json['despacho'] == null
            ? null
            : Despacho.fromJson(json['despacho'] as Map<String, dynamic>),
      );
}
