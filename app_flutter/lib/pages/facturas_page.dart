import 'package:material_ui/material_ui.dart';

import '../models/factura.dart';
import '../services/api_service.dart';
import 'instancia_pedidos.dart';

class FacturasPage extends StatefulWidget {
  const FacturasPage({super.key});

  @override
  State<FacturasPage> createState() => _FacturasPageState();
}

class _FacturasPageState extends State<FacturasPage> {
  List<Factura> filas = [];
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
      final datos = await ApiService.obtenerFacturas();
      if (mounted) setState(() => filas = datos);
    } catch (error) {
      if (mounted) setState(() => mensaje = error.toString());
    } finally {
      if (mounted) setState(() => cargando = false);
    }
  }

  void verDetalle(int id, String titulo) {
    final consulta = ApiService.obtenerFactura(id);
    showDialog<void>(
      context: context,
      builder: (contexto) => AlertDialog(
        title: Text(titulo),
        content: SizedBox(
          width: 520,
          child: FutureBuilder<Factura>(
            future: consulta,
            builder: (_, respuesta) {
              final dato = respuesta.data;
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
                      Text('Pedido #${dato.pedidoId} | ${dato.cliente}'),
                      Text(
                        'Subtotal: ${dato.subtotal} | Impuesto: ${dato.impuesto} | Total: ${dato.total.toStringAsFixed(2)}',
                      ),
                      SelectableText(dato.xml ?? 'Sin XML'),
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
      title: const Text('Facturas'),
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
            title: Text(fila.numero),
            subtitle: Text(
              '${fila.cliente} | ${fila.fecha} | Total: ${fila.total.toStringAsFixed(2)}',
            ),
            onTap: () => verDetalle(fila.id!, fila.numero),
          ),
      ],
    ),
  );
}
