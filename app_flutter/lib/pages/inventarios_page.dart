import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'validacion_campos.dart';

import '../models/inventario.dart';
import '../models/producto.dart';
import '../models/sucursal.dart';
import '../services/api_service.dart';

class InventariosPage extends StatefulWidget {
  const InventariosPage({super.key});

  @override
  State<InventariosPage> createState() => _InventariosPageState();
}

class _InventariosPageState extends State<InventariosPage> {
  List<Inventario> filas = [];
  bool ocupado = false;
  String? mensaje;

  @override
  void initState() {
    super.initState();
    cargar();
  }

  Future<void> cargar() async {
    setState(() {
      ocupado = true;
      mensaje = null;
    });
    try {
      final resultado = await ApiService.obtenerInventarios();
      if (mounted) setState(() => filas = resultado);
    } catch (error) {
      if (mounted) setState(() => mensaje = error.toString());
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

  Future<void> formulario([Inventario? fila]) async {
    setState(() => ocupado = true);
    final List<Sucursal> sucursales;
    final List<Producto> productos;
    try {
      sucursales = await ApiService.obtenerSucursales();
      productos = await ApiService.obtenerProductos();
    } catch (error) {
      if (mounted) setState(() => mensaje = error.toString());
      return;
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
    if (!mounted) return;
    var sucursalId = fila?.sucursalId;
    var productoId = fila?.productoId;
    final stock = TextEditingController(text: fila?.stock.toString());

    final formularioClave = GlobalKey<FormState>();
    final ruta = DialogRoute<Inventario>(
      context: context,
      builder: (contexto) => StatefulBuilder(
        builder: (contexto, cambiar) => AlertDialog(
          title: Text(
            fila == null ? 'Agregar inventario' : 'Editar inventario',
          ),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Form(
                key: formularioClave,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                onChanged: () => cambiar(() {}),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (fila == null)
                      DropdownButton<int>(
                        isExpanded: true,
                        value: sucursales.any((dato) => dato.id == sucursalId)
                            ? sucursalId
                            : null,
                        hint: const Text('Seleccionar sucursal'),
                        items: [
                          for (final dato in sucursales)
                            DropdownMenuItem(
                              value: dato.id,
                              child: Text(
                                dato.nombre,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (valor) => cambiar(() => sucursalId = valor),
                      ),
                    if (fila == null)
                      DropdownButton<int>(
                        isExpanded: true,
                        value: productos.any((dato) => dato.id == productoId)
                            ? productoId
                            : null,
                        hint: const Text('Seleccionar producto'),
                        items: [
                          for (final dato in productos)
                            DropdownMenuItem(
                              value: dato.id,
                              child: Text(
                                dato.nombre,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (valor) => cambiar(() => productoId = valor),
                      ),
                    TextFormField(
                      controller: stock,
                      validator: validarStock,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],

                      decoration: const InputDecoration(labelText: 'Stock'),
                      keyboardType: TextInputType.number,
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(contexto).pop(),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed:
                  validarStock(stock.text) != null ||
                      sucursalId == null ||
                      productoId == null
                  ? null
                  : () {
                      if (formularioClave.currentState?.validate() != true) {
                        return;
                      }
                      Navigator.of(contexto).pop(
                        Inventario(
                          id: fila?.id ?? 0,
                          sucursalId: sucursalId!,
                          productoId: productoId!,
                          stock: int.parse(stock.text),
                        ),
                      );
                    },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
    final datos = await Navigator.of(context).push(ruta);
    await ruta.completed;
    stock.dispose();
    if (!mounted || datos == null) return;
    setState(() {
      ocupado = true;
      mensaje = null;
    });
    try {
      if (fila == null) {
        await ApiService.crearInventario(datos);
      } else {
        await ApiService.editarInventario(fila.id, datos.stock);
      }
      if (mounted) await cargar();
    } catch (error) {
      if (mounted) setState(() => mensaje = error.toString());
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

  Future<void> eliminar(Inventario fila) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (contexto) => AlertDialog(
        title: const Text('Eliminar inventario'),
        content: Text('${fila.sucursal} / ${fila.producto}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(contexto).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(contexto).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (!mounted || confirmar != true) return;
    setState(() {
      ocupado = true;
      mensaje = null;
    });
    try {
      await ApiService.eliminarInventario(fila.id);
      if (mounted) await cargar();
    } catch (error) {
      if (mounted) setState(() => mensaje = error.toString());
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Inventarios'),
      actions: [
        IconButton(
          onPressed: ocupado ? null : cargar,
          icon: const Icon(Icons.refresh),
          tooltip: 'Actualizar',
        ),
      ],
    ),
    floatingActionButton: ApiService.esAdmin
        ? FloatingActionButton(
            onPressed: ocupado ? null : formulario,
            tooltip: 'Agregar',
            child: const Icon(Icons.add),
          )
        : null,
    body: ListView(
      padding: const EdgeInsets.all(12),
      children: [
        if (ocupado) const LinearProgressIndicator(),
        if (mensaje != null) Text(mensaje!),
        if (!ocupado && mensaje == null && filas.isEmpty)
          const Text('No hay registros'),
        for (final fila in filas)
          ListTile(
            title: Text('${fila.sucursal} / ${fila.producto}'),
            subtitle: Text('Stock: ${fila.stock}'),

            onTap: ApiService.esAdmin && !ocupado
                ? () => formulario(fila)
                : null,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (ApiService.esAdmin) ...[
                  IconButton(
                    onPressed: ocupado ? null : () => formulario(fila),
                    icon: const Icon(Icons.edit),
                    tooltip: 'Editar',
                  ),
                  IconButton(
                    onPressed: ocupado ? null : () => eliminar(fila),
                    icon: const Icon(Icons.delete_outline),
                    tooltip: 'Eliminar',
                  ),
                ],
              ],
            ),
          ),
      ],
    ),
  );
}
