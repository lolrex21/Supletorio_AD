import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'validacion_campos.dart';

import '../models/categoria.dart';
import '../models/producto.dart';
import '../services/api_service.dart';

class ProductosPage extends StatefulWidget {
  const ProductosPage({super.key});

  @override
  State<ProductosPage> createState() => _ProductosPageState();
}

class _ProductosPageState extends State<ProductosPage> {
  List<Producto> filas = [];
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
      final resultado = await ApiService.obtenerProductos();
      if (mounted) setState(() => filas = resultado);
    } catch (error) {
      if (mounted) setState(() => mensaje = error.toString());
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

  Future<void> formulario([Producto? fila]) async {
    setState(() => ocupado = true);
    final List<Categoria> categorias;
    try {
      categorias = await ApiService.obtenerCategorias();
    } catch (error) {
      if (mounted) setState(() => mensaje = error.toString());
      return;
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
    if (!mounted) return;
    var categoriaId = fila?.categoriaId;
    final nombre = TextEditingController(text: fila?.nombre);
    final precio = TextEditingController(text: fila?.precio.toString());
    var estado = fila?.estado ?? true;
    final formularioClave = GlobalKey<FormState>();
    final ruta = DialogRoute<Producto>(
      context: context,
      builder: (contexto) => StatefulBuilder(
        builder: (contexto, cambiar) => AlertDialog(
          title: Text(fila == null ? 'Agregar producto' : 'Editar producto'),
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
                    DropdownButton<int>(
                      isExpanded: true,
                      value: categorias.any((dato) => dato.id == categoriaId)
                          ? categoriaId
                          : null,
                      hint: const Text('Seleccionar categoria'),
                      items: [
                        for (final dato in categorias)
                          DropdownMenuItem(
                            value: dato.id,
                            child: Text(
                              dato.nombre,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (valor) => cambiar(() => categoriaId = valor),
                    ),
                    TextFormField(
                      controller: nombre,
                      validator: (valor) => validarNombre(valor, 150),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp('[$letrasNombre]'),
                        ),
                      ],
                      maxLength: 150,

                      decoration: const InputDecoration(labelText: 'Nombre'),
                    ),
                    TextFormField(
                      controller: precio,
                      validator: validarPrecio,
                      inputFormatters: [
                        formatoCompleto(RegExp(r'^(\d+(\.\d{0,2})?)?$')),
                      ],

                      decoration: const InputDecoration(labelText: 'Precio'),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: false,
                      ),
                    ),
                    SwitchListTile(
                      title: const Text('Activo'),
                      value: estado,
                      onChanged: (valor) => cambiar(() => estado = valor),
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
                  validarNombre(nombre.text, 150) != null ||
                      validarPrecio(precio.text) != null ||
                      !categorias.any((dato) => dato.id == categoriaId)
                  ? null
                  : () {
                      if (formularioClave.currentState?.validate() != true) {
                        return;
                      }
                      Navigator.of(contexto).pop(
                        Producto(
                          id: fila?.id ?? 0,
                          categoriaId: categoriaId!,
                          nombre: nombre.text.trim(),
                          precio: double.parse(precio.text),
                          estado: estado,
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
    nombre.dispose();
    precio.dispose();
    if (!mounted || datos == null) return;
    setState(() {
      ocupado = true;
      mensaje = null;
    });
    try {
      if (fila == null) {
        await ApiService.crearProducto(datos);
      } else {
        await ApiService.editarProducto(fila.id, datos);
      }
      if (mounted) await cargar();
    } catch (error) {
      if (mounted) setState(() => mensaje = error.toString());
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

  Future<void> reactivar(Producto fila) async {
    setState(() {
      ocupado = true;
      mensaje = null;
    });
    try {
      await ApiService.editarProducto(
        fila.id,
        Producto(
          id: fila.id,
          categoriaId: fila.categoriaId,
          nombre: fila.nombre,
          precio: fila.precio,
          estado: true,
        ),
      );
      if (mounted) await cargar();
    } catch (error) {
      if (mounted) setState(() => mensaje = error.toString());
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

  Future<void> desactivar(Producto fila) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (contexto) => AlertDialog(
        title: const Text('¿Desactivar producto?'),
        content: Text(fila.nombre),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(contexto).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(contexto).pop(true),
            child: const Text('Desactivar'),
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
      await ApiService.desactivarProducto(fila.id);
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
      title: const Text('Productos'),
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
            title: Text(fila.nombre),
            subtitle: Text(
              '${fila.categoria} | Precio: ${fila.precio.toStringAsFixed(2)}',
            ),
            textColor: fila.estado ? null : Colors.grey,
            onTap: ApiService.esAdmin && !ocupado
                ? () => formulario(fila)
                : null,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!fila.estado) const Chip(label: Text('Inactivo')),
                if (ApiService.esAdmin) ...[
                  IconButton(
                    onPressed: ocupado ? null : () => formulario(fila),
                    icon: const Icon(Icons.edit),
                    tooltip: 'Editar',
                  ),
                  IconButton(
                    onPressed: ocupado
                        ? null
                        : () {
                            if (fila.estado) {
                              desactivar(fila);
                            } else {
                              reactivar(fila);
                            }
                          },
                    icon: Icon(
                      fila.estado ? Icons.toggle_off : Icons.toggle_on,
                    ),
                    tooltip: fila.estado ? 'Desactivar' : 'Reactivar',
                  ),
                ],
              ],
            ),
          ),
      ],
    ),
  );
}
