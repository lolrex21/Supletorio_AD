import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'validacion_campos.dart';

import '../models/sucursal.dart';
import '../services/api_service.dart';

class SucursalesPage extends StatefulWidget {
  const SucursalesPage({super.key});

  @override
  State<SucursalesPage> createState() => _SucursalesPageState();
}

class _SucursalesPageState extends State<SucursalesPage> {
  List<Sucursal> filas = [];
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
      final resultado = await ApiService.obtenerSucursales();
      if (mounted) setState(() => filas = resultado);
    } catch (error) {
      if (mounted) setState(() => mensaje = error.toString());
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

  Future<void> formulario([Sucursal? fila]) async {
    final nombre = TextEditingController(text: fila?.nombre);
    final ciudad = TextEditingController(text: fila?.ciudad);
    final direccion = TextEditingController(text: fila?.direccion);
    final latitud = TextEditingController(text: fila?.latitud.toString());
    final longitud = TextEditingController(text: fila?.longitud.toString());
    var estado = fila?.estado ?? true;
    final formularioClave = GlobalKey<FormState>();
    final ruta = DialogRoute<Sucursal>(
      context: context,
      builder: (contexto) => StatefulBuilder(
        builder: (contexto, cambiar) => AlertDialog(
          title: Text(fila == null ? 'Agregar sucursal' : 'Editar sucursal'),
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
                    TextFormField(
                      controller: nombre,
                      validator: (valor) => validarNombre(valor, 100),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp('[$letrasNombre]'),
                        ),
                      ],
                      maxLength: 100,

                      decoration: const InputDecoration(labelText: 'Nombre'),
                    ),
                    TextFormField(
                      controller: ciudad,
                      validator: (valor) => validarNombre(valor, 100),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp('[$letrasNombre]'),
                        ),
                      ],
                      maxLength: 100,

                      decoration: const InputDecoration(labelText: 'Ciudad'),
                    ),
                    TextFormField(
                      controller: direccion,
                      validator: validarDireccion,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp('[$letrasNombre.#-]'),
                        ),
                      ],
                      maxLength: 200,

                      decoration: const InputDecoration(labelText: 'Direccion'),
                    ),
                    TextFormField(
                      controller: latitud,
                      validator: (valor) => validarCoordenada(valor, 90),
                      inputFormatters: [
                        formatoCompleto(RegExp(r'^-?\d*(\.\d*)?$')),
                      ],

                      decoration: const InputDecoration(labelText: 'Latitud'),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                    ),
                    TextFormField(
                      controller: longitud,
                      validator: (valor) => validarCoordenada(valor, 180),
                      inputFormatters: [
                        formatoCompleto(RegExp(r'^-?\d*(\.\d*)?$')),
                      ],

                      decoration: const InputDecoration(labelText: 'Longitud'),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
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
                  validarNombre(nombre.text, 100) != null ||
                      validarNombre(ciudad.text, 100) != null ||
                      validarDireccion(direccion.text) != null ||
                      validarCoordenada(latitud.text, 90) != null ||
                      validarCoordenada(longitud.text, 180) != null
                  ? null
                  : () {
                      if (formularioClave.currentState?.validate() != true) {
                        return;
                      }
                      Navigator.of(contexto).pop(
                        Sucursal(
                          id: fila?.id ?? 0,

                          nombre: nombre.text.trim(),
                          ciudad: ciudad.text.trim(),
                          direccion: direccion.text.trim(),
                          latitud: double.parse(latitud.text),
                          longitud: double.parse(longitud.text),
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
    ciudad.dispose();
    direccion.dispose();
    latitud.dispose();
    longitud.dispose();
    if (!mounted || datos == null) return;
    setState(() {
      ocupado = true;
      mensaje = null;
    });
    try {
      if (fila == null) {
        await ApiService.crearSucursal(datos);
      } else {
        await ApiService.editarSucursal(fila.id, datos);
      }
      if (mounted) await cargar();
    } catch (error) {
      if (mounted) setState(() => mensaje = error.toString());
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

  Future<void> reactivar(Sucursal fila) async {
    setState(() {
      ocupado = true;
      mensaje = null;
    });
    try {
      await ApiService.editarSucursal(
        fila.id,
        Sucursal(
          id: fila.id,
          nombre: fila.nombre,
          ciudad: fila.ciudad,
          direccion: fila.direccion,
          latitud: fila.latitud,
          longitud: fila.longitud,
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

  Future<void> desactivar(Sucursal fila) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (contexto) => AlertDialog(
        title: const Text('¿Desactivar sucursal?'),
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
      await ApiService.desactivarSucursal(fila.id);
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
      title: const Text('Sucursales'),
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
              '${fila.ciudad} | ${fila.direccion}\n${fila.latitud}, ${fila.longitud}',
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
