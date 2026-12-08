class HistorialPedido {
  final int pedidoId;
  final String cliente;
  final String sucursal;
  final double total;
  final String estado;
  final String ultimoEvento;
  final String? facturaNumero;
  final String fecha;
  final String instancia;
  const HistorialPedido({
    required this.pedidoId,
    required this.cliente,
    required this.sucursal,
    required this.total,
    required this.estado,
    required this.ultimoEvento,
    this.facturaNumero,
    required this.fecha,
    required this.instancia,
  });

  factory HistorialPedido.fromJson(Map<String, dynamic> json) =>
      HistorialPedido(
        pedidoId: json['pedido_id'] as int,
        cliente: json['cliente'] as String,
        sucursal: json['sucursal'] as String,
        total: (json['total'] as num).toDouble(),
        estado: json['estado'] as String,
        ultimoEvento: json['ultimo_evento'] as String,
        facturaNumero: json['factura_numero'] as String?,
        fecha: json['fecha'] as String,
        instancia: json['instancia'] as String,
      );
}
