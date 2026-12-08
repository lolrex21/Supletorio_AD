class Producto {
  final int id;
  final int categoriaId;
  final String nombre;
  final double precio;
  final bool estado;
  final String? categoria;
  const Producto({
    required this.id,
    required this.categoriaId,
    required this.nombre,
    required this.precio,
    required this.estado,
    this.categoria,
  });

  factory Producto.fromJson(Map<String, dynamic> json) => Producto(
    id: json['id'] as int,
    categoriaId: json['categoria_id'] as int,
    nombre: json['nombre'] as String,
    precio: (json['precio'] as num).toDouble(),
    estado: json['estado'] as bool,
    categoria: json['categoria'] as String?,
  );
  Map<String, dynamic> toJson() => {
    'categoria_id': categoriaId,
    'nombre': nombre,
    'precio': precio,
    'estado': estado,
  };
}
