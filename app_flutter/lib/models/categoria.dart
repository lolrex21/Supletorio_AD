class Categoria {
  final int id;
  final String nombre;
  final bool estado;
  const Categoria({
    required this.id,
    required this.nombre,
    required this.estado,
  });

  factory Categoria.fromJson(Map<String, dynamic> json) => Categoria(
    id: json['id'] as int,
    nombre: json['nombre'] as String,
    estado: json['estado'] as bool,
  );
  Map<String, dynamic> toJson() => {'nombre': nombre, 'estado': estado};
}
