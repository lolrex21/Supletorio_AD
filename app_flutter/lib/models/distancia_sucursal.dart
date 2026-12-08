class DistanciaSucursal {
  final int id;
  final String nombre;
  final String ciudad;
  final double latitud;
  final double longitud;
  final double distanciaKm;
  final bool tieneStock;
  const DistanciaSucursal({
    required this.id,
    required this.nombre,
    required this.ciudad,
    required this.latitud,
    required this.longitud,
    required this.distanciaKm,
    required this.tieneStock,
  });

  factory DistanciaSucursal.fromJson(Map<String, dynamic> json) =>
      DistanciaSucursal(
        id: json['id'] as int,
        nombre: json['nombre'] as String,
        ciudad: json['ciudad'] as String,
        latitud: (json['latitud'] as num).toDouble(),
        longitud: (json['longitud'] as num).toDouble(),
        distanciaKm: (json['distancia_km'] as num).toDouble(),
        tieneStock: json['tiene_stock'] as bool,
      );
}
