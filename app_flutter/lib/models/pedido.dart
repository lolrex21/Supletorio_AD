import 'despacho.dart';
import 'detalle_pedido.dart';
import 'factura.dart';

class Pedido {
  final int id;
  final String cliente, sucursal, estado, fecha;
  final double total;
  final String? direccionDestino;
  final double? latitudDestino, longitudDestino, distanciaKm;
  final List<DetallePedido> detalles;
  final Factura? factura;
  final Despacho? despacho;

  const Pedido({
    required this.id,
    required this.cliente,
    required this.sucursal,
    required this.estado,
    required this.fecha,
    required this.total,
    this.direccionDestino,
    this.latitudDestino,
    this.longitudDestino,
    this.distanciaKm,
    this.detalles = const [],
    this.factura,
    this.despacho,
  });

  factory Pedido.fromJson(Map<String, dynamic> json) => Pedido(
    id: json['id'] as int,
    cliente: json['cliente'] as String,
    sucursal: json['sucursal'] as String,
    estado: json['estado'] as String,
    fecha: json['fecha'] as String,
    total: (json['total'] as num).toDouble(),
    direccionDestino: json['direccion_destino'] as String?,
    latitudDestino: (json['latitud_destino'] as num?)?.toDouble(),
    longitudDestino: (json['longitud_destino'] as num?)?.toDouble(),
    distanciaKm: (json['distancia_km'] as num?)?.toDouble(),
    detalles: [
      for (final detalle in json['detalles'] as List<dynamic>? ?? [])
        DetallePedido.fromJson(detalle as Map<String, dynamic>),
    ],
    factura: json['factura'] == null
        ? null
        : Factura.fromJson(json['factura'] as Map<String, dynamic>),
    despacho: json['despacho'] == null
        ? null
        : Despacho.fromJson(json['despacho'] as Map<String, dynamic>),
  );
}
