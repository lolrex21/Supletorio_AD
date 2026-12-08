class Sucursal {
  final int id;
  final String nombre;
  final String ciudad;
  final String direccion;
  final double latitud;
  final double longitud;
  final bool estado;
  const Sucursal({
    required this.id,
    required this.nombre,
    required this.ciudad,
    required this.direccion,
    required this.latitud,
    required this.longitud,
    required this.estado,
  });

  factory Sucursal.fromJson(Map<String, dynamic> json) => Sucursal(
    id: json['id'] as int,
    nombre: json['nombre'] as String,
    ciudad: json['ciudad'] as String,
    direccion: json['direccion'] as String,
    latitud: (json['latitud'] as num).toDouble(),
    longitud: (json['longitud'] as num).toDouble(),
    estado: json['estado'] as bool,
  );
  Map<String, dynamic> toJson() => {
    'nombre': nombre,
    'ciudad': ciudad,
    'direccion': direccion,
    'latitud': latitud,
    'longitud': longitud,
    'estado': estado,
  };
}
