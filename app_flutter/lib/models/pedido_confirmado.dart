class PedidoConfirmado {
  final int pedidoId;
  final String mensaje;
  final String sucursal;
  final int sucursalId;
  final double distanciaKm;
  final double total;
  final String estado;
  final String instancia;
  const PedidoConfirmado({
    required this.pedidoId,
    required this.mensaje,
    required this.sucursal,
    required this.sucursalId,
    required this.distanciaKm,
    required this.total,
    required this.estado,
    required this.instancia,
  });

  factory PedidoConfirmado.fromJson(Map<String, dynamic> json) =>
      PedidoConfirmado(
        pedidoId: json['pedido_id'] as int,
        mensaje: json['mensaje'] as String,
        sucursal: json['sucursal'] as String,
        sucursalId: json['sucursal_id'] as int,
        distanciaKm: (json['distancia_km'] as num).toDouble(),
        total: (json['total'] as num).toDouble(),
        estado: json['estado'] as String,
        instancia: json['instancia'] as String,
      );
}
