class ExistenciaSucursal {
  final int id;
  final int productoId;
  final String producto;
  final double precio;
  final int stock;
  final bool estadoProducto;
  const ExistenciaSucursal({
    required this.id,
    required this.productoId,
    required this.producto,
    required this.precio,
    required this.stock,
    required this.estadoProducto,
  });

  factory ExistenciaSucursal.fromJson(Map<String, dynamic> json) =>
      ExistenciaSucursal(
        id: json['id'] as int,
        productoId: json['producto_id'] as int,
        producto: json['producto'] as String,
        precio: (json['precio'] as num).toDouble(),
        stock: json['stock'] as int,
        estadoProducto: json['estado_producto'] as bool,
      );
}
