import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/inventario.dart';
import '../services/api_service.dart';

class StockBajoPage extends StatefulWidget {
  const StockBajoPage({super.key});

  @override
  State<StockBajoPage> createState() => _StockBajoPageState();
}

class _StockBajoPageState extends State<StockBajoPage> {
  final umbral = TextEditingController(text: '5');
  Map<int, List<Inventario>> grupos = {};
  String? mensaje;
  bool cargando = false;

  @override
  void initState() {
    super.initState();
    cargar();
  }

  @override
  void dispose() {
    umbral.dispose();
    super.dispose();
  }

  Future<void> cargar() async {
    if (cargando) return;
    final limite = int.tryParse(umbral.text);
    if (limite == null || limite < 0 || limite > 1000) {
      setState(() => mensaje = 'Ingresa un umbral entre 0 y 1000');
      return;
    }
    setState(() {
      cargando = true;
      mensaje = null;
      grupos = {};
    });
    try {
      final filas = await ApiService.obtenerStockBajo(limite);
      final agrupadas = <int, List<Inventario>>{};
      for (final fila in filas) {
        (agrupadas[fila.sucursalId] ??= []).add(fila);
      }
      if (mounted) setState(() => grupos = agrupadas);
    } catch (error) {
      if (mounted) setState(() => mensaje = error.toString());
    } finally {
      if (mounted) setState(() => cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Stock bajo')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: umbral,
          enabled: !cargando,
          decoration: const InputDecoration(labelText: 'Umbral de stock'),
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onSubmitted: (_) => cargar(),
        ),
        FilledButton(
          onPressed: cargando ? null : cargar,
          child: const Text('Consultar'),
        ),
        if (cargando)
          const LinearProgressIndicator()
        else if (mensaje != null)
          Text(mensaje!)
        else if (grupos.isEmpty)
          const Text('No hay productos con ese nivel de stock')
        else
          for (final filas in grupos.values) ...[
            ListTile(
              title: Text(
                filas.first.sucursal ?? 'Sucursal ${filas.first.sucursalId}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            for (final fila in filas)
              ListTile(
                title: Text(fila.producto ?? 'Producto ${fila.productoId}'),
                trailing: Chip(
                  label: Text('Stock: ${fila.stock}'),
                  backgroundColor: fila.stock == 0
                      ? Colors.red.shade100
                      : Colors.orange.shade100,
                ),
              ),
          ],
      ],
    ),
  );
}
