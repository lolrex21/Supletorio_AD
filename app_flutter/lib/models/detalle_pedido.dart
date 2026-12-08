class DetallePedido {
  final String producto;
  final int cantidad;
  final double precio;
  final double subtotal;
  const DetallePedido({
    required this.producto,
    required this.cantidad,
    required this.precio,
    required this.subtotal,
  });

  factory DetallePedido.fromJson(Map<String, dynamic> json) => DetallePedido(
    producto: json['producto'] as String,
    cantidad: json['cantidad'] as int,
    precio: (json['precio'] as num).toDouble(),
    subtotal: (json['subtotal'] as num).toDouble(),
  );
}
