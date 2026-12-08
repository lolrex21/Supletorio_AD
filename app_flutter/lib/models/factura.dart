class Factura {
  final int? id;
  final int? pedidoId;
  final String numero;
  final String? cliente;
  final String? fecha;
  final double? subtotal;
  final double? impuesto;
  final double total;
  final String? xml;
  const Factura({
    this.id,
    this.pedidoId,
    required this.numero,
    this.cliente,
    this.fecha,
    this.subtotal,
    this.impuesto,
    required this.total,
    this.xml,
  });

  factory Factura.fromJson(Map<String, dynamic> json) => Factura(
    id: json['id'] as int?,
    pedidoId: json['pedido_id'] as int?,
    numero: json['numero'] as String,
    cliente: json['cliente'] as String?,
    fecha: json['fecha'] as String?,
    subtotal: (json['subtotal'] as num?)?.toDouble(),
    impuesto: (json['impuesto'] as num?)?.toDouble(),
    total: (json['total'] as num).toDouble(),
    xml: json['xml'] as String?,
  );
}
