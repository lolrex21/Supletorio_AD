import 'package:material_ui/material_ui.dart';

import '../models/resumen_ventas.dart';
import '../services/api_service.dart';

class ReportesPage extends StatefulWidget {
  const ReportesPage({super.key});

  @override
  State<ReportesPage> createState() => _ReportesPageState();
}

class _ReportesPageState extends State<ReportesPage> {
  ResumenVentas? resumen;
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
      final datos = await ApiService.obtenerResumenVentas();
      if (mounted) setState(() => resumen = datos);
    } catch (error) {
      if (mounted) setState(() => mensaje = error.toString());
    } finally {
      if (mounted) setState(() => cargando = false);
    }
  }

  String dinero(double valor) => '\$ ${valor.toStringAsFixed(2)}';

  Widget tarjeta(String titulo, String valor) => Card(
    child: ListTile(title: Text(titulo), subtitle: Text(valor)),
  );

  @override
  Widget build(BuildContext context) {
    final datos = resumen;
    double maximo = 0;
    if (datos != null) {
      for (final fila in datos.sucursales) {
        if (fila.total > maximo) maximo = fila.total;
      }
    }
    final estilo = Theme.of(context).textTheme.titleLarge;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reportes'),
        actions: [
          IconButton(
            onPressed: cargando ? null : cargar,
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualizar',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (cargando) const LinearProgressIndicator(),
          if (mensaje != null) Text(mensaje!),
          if (datos != null) ...[
            tarjeta('Total vendido', dinero(datos.totalVentas)),
            tarjeta('Pedidos', '${datos.pedidos}'),
            tarjeta('Pendientes de facturar', '${datos.pendientes}'),
            const SizedBox(height: 16),
            Text('Ventas por sucursal', style: estilo),
            if (datos.sucursales.isEmpty)
              const Text('No hay sucursales activas'),
            for (final fila in datos.sucursales) ...[
              const SizedBox(height: 8),
              Text(
                '${fila.sucursal}: ${dinero(fila.total)} (${fila.pedidos} pedidos)',
              ),
              LayoutBuilder(
                builder: (context, espacio) => Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    height: 12,
                    width: maximo == 0
                        ? 0
                        : espacio.maxWidth * fila.total / maximo,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Text('Productos más vendidos', style: estilo),
            if (datos.productos.isEmpty)
              const Text('No hay productos vendidos')
            else
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columns: const [
                    DataColumn(label: Text('Producto')),
                    DataColumn(label: Text('Unidades'), numeric: true),
                    DataColumn(label: Text('Total'), numeric: true),
                  ],
                  rows: [
                    for (final fila in datos.productos)
                      DataRow(
                        cells: [
                          DataCell(Text(fila.producto)),
                          DataCell(Text('${fila.unidades}')),
                          DataCell(Text(dinero(fila.total))),
                        ],
                      ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
