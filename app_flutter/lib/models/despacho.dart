class Despacho {
  final int id;
  final int pedidoId;
  final String? cliente;
  final String? sucursal;
  final String direccion;
  final double latitudDestino;
  final double longitudDestino;
  final double costoEnvio;
  final String estado;
  const Despacho({
    required this.id,
    required this.pedidoId,
    this.cliente,
    this.sucursal,
    required this.direccion,
    required this.latitudDestino,
    required this.longitudDestino,
    required this.costoEnvio,
    required this.estado,
  });

  factory Despacho.fromJson(Map<String, dynamic> json) => Despacho(
    id: json['id'] as int,
    pedidoId: json['pedido_id'] as int,
    cliente: json['cliente'] as String?,
    sucursal: json['sucursal'] as String?,
    direccion: json['direccion'] as String,
    latitudDestino: (json['latitud_destino'] as num).toDouble(),
    longitudDestino: (json['longitud_destino'] as num).toDouble(),
    costoEnvio: (json['costo_envio'] as num).toDouble(),
    estado: json['estado'] as String,
  );
}
