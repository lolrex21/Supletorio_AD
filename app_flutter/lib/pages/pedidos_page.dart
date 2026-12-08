import 'package:material_ui/material_ui.dart';

import 'package:latlong2/latlong.dart';

import '../models/pedido.dart';
import '../services/api_service.dart';
import 'instancia_pedidos.dart';
import 'detalle_factura.dart';
import 'mapa_sucursales.dart';

class PedidosPage extends StatefulWidget {
  const PedidosPage({super.key});

  @override
  State<PedidosPage> createState() => _PedidosPageState();
}

class _PedidosPageState extends State<PedidosPage> {
  List<Pedido> filas = [];
  String? mensaje;
  bool cargando = false;

  @override
  void initState() {
    super.initState();
    cargar();
  }

  Future<void> cargar() async {
    setState(() {
      cargando = true;
      mensaje = null;
    });
    try {
      final datos = await ApiService.obtenerPedidos();
      if (mounted) setState(() => filas = datos);
    } catch (error) {
      if (mounted) setState(() => mensaje = error.toString());
    } finally {
      if (mounted) setState(() => cargando = false);
    }
  }

  void verDetalle(int id, String titulo) {
    final consulta = ApiService.obtenerPedido(id);
    showDialog<void>(
      context: context,
      builder: (contexto) => AlertDialog(
        title: Text(titulo),
        content: SizedBox(
          width: 520,
          child: FutureBuilder<Pedido>(
            future: consulta,
            builder: (_, respuesta) {
              final dato = respuesta.data;
              final latitud = dato?.latitudDestino;
              final longitud = dato?.longitudDestino;
              return SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const InstanciaPedidos(),
                    if (respuesta.hasError)
                      Text(respuesta.error.toString())
                    else if (dato == null)
                      const LinearProgressIndicator()
                    else ...[
                      Text(
                        'Sucursal: ${dato.sucursal} | ${dato.distanciaKm} km',
                      ),
                      Text('Estado: ${dato.estado} | Fecha: ${dato.fecha}'),
                      Text(
                        'Destino: ${dato.direccionDestino} (${dato.latitudDestino}, ${dato.longitudDestino})',
                      ),
                      if (latitud != null && longitud != null)
                        SizedBox(
                          height: 210,
                          child: MapaSucursales(
                            sucursales: const [],
                            destino: LatLng(latitud, longitud),
                            centro: LatLng(latitud, longitud),
                            zoom: 14,
                          ),
                        ),
                      const Divider(),
                      DetalleFactura(pedido: dato),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(contexto).pop(),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(ApiService.esAdmin ? 'Pedidos' : 'Mis pedidos'),
      actions: [
        IconButton(
          onPressed: cargando ? null : cargar,
          icon: const Icon(Icons.refresh),
          tooltip: 'Actualizar',
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const InstanciaPedidos(),
        if (cargando) const LinearProgressIndicator(),
        if (mensaje != null) Text(mensaje!),
        if (!cargando && mensaje == null && filas.isEmpty)
          const Text('No hay registros'),
        for (final fila in filas)
          ListTile(
            title: Text('Pedido #${fila.id} - ${fila.cliente}'),
            subtitle: Text(
              '${fila.sucursal} | ${fila.estado} | Total: ${fila.total.toStringAsFixed(2)}',
            ),
            onTap: () =>
                verDetalle(fila.id, 'Pedido #${fila.id} - ${fila.cliente}'),
          ),
      ],
    ),
  );
}
