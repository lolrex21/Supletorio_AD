class Inventario {
  final int id;
  final int sucursalId;
  final int productoId;
  final int stock;
  final String? sucursal;
  final String? producto;
  const Inventario({
    required this.id,
    required this.sucursalId,
    required this.productoId,
    required this.stock,
    this.sucursal,
    this.producto,
  });

  factory Inventario.fromJson(Map<String, dynamic> json) => Inventario(
    id: json['id'] as int,
    sucursalId: json['sucursal_id'] as int,
    productoId: json['producto_id'] as int,
    stock: json['stock'] as int,
    sucursal: json['sucursal'] as String?,
    producto: json['producto'] as String?,
  );
  Map<String, dynamic> toJson() => {
    'sucursal_id': sucursalId,
    'producto_id': productoId,
    'stock': stock,
  };
}
