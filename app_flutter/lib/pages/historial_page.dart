import 'package:material_ui/material_ui.dart';

import '../models/historial_pedido.dart';
import '../services/api_service.dart';
import 'instancia_pedidos.dart';

class HistorialPage extends StatefulWidget {
  const HistorialPage({super.key});

  @override
  State<HistorialPage> createState() => _HistorialPageState();
}

class _HistorialPageState extends State<HistorialPage> {
  List<HistorialPedido> filas = [];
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
      final datos = await ApiService.obtenerHistorial();
      if (mounted) setState(() => filas = datos);
    } catch (error) {
      if (mounted) setState(() => mensaje = error.toString());
    } finally {
      if (mounted) setState(() => cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Historial'),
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
            title: Text('Pedido #${fila.pedidoId} - ${fila.ultimoEvento}'),
            subtitle: Text(
              '${fila.cliente} | ${fila.sucursal} | ${fila.estado}\n${fila.fecha} | ${fila.instancia} | Total: ${fila.total.toStringAsFixed(2)}',
            ),
          ),
      ],
    ),
  );
}
