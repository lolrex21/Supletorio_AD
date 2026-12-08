class LineaPedido {
  final int productoId;
  final int cantidad;
  const LineaPedido({required this.productoId, required this.cantidad});

  factory LineaPedido.fromJson(Map<String, dynamic> json) => LineaPedido(
    productoId: json['producto_id'] as int,
    cantidad: json['cantidad'] as int,
  );
  Map<String, dynamic> toJson() => {
    'producto_id': productoId,
    'cantidad': cantidad,
  };
}
