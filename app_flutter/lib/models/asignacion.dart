import 'distancia_sucursal.dart';

class Asignacion {
  final int sucursalId;
  final String sucursal;
  final double distanciaKm;
  final List<DistanciaSucursal> sucursales;

  const Asignacion(
    this.sucursalId,
    this.sucursal,
    this.distanciaKm,
    this.sucursales,
  );

  factory Asignacion.fromJson(Map<String, dynamic> json) => Asignacion(
    json['sucursal_id'] as int,
    json['sucursal'] as String,
    (json['distancia_km'] as num).toDouble(),
    (json['sucursales'] as List<dynamic>)
        .map((fila) => DistanciaSucursal.fromJson(fila as Map<String, dynamic>))
        .toList(),
  );
}
