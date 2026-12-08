import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'validacion_campos.dart';

import '../models/cliente.dart';
import '../services/api_service.dart';

class ClientesPage extends StatefulWidget {
  const ClientesPage({super.key});

  @override
  State<ClientesPage> createState() => _ClientesPageState();
}

class _ClientesPageState extends State<ClientesPage> {
  List<Cliente> filas = [];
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
      final resultado = await ApiService.obtenerClientes();
      if (mounted) setState(() => filas = resultado);
    } catch (error) {
      if (mounted) setState(() => mensaje = error.toString());
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

  Future<void> formulario([Cliente? fila]) async {
    final cedula = TextEditingController(text: fila?.cedula);
    final nombres = TextEditingController(text: fila?.nombres);
    final correo = TextEditingController(text: fila?.correo);
    final telefono = TextEditingController(text: fila?.telefono);
    var estado = fila?.estado ?? true;
    final formularioClave = GlobalKey<FormState>();
    final ruta = DialogRoute<Cliente>(
      context: context,
      builder: (contexto) => StatefulBuilder(
        builder: (contexto, cambiar) => AlertDialog(
          title: Text(fila == null ? 'Agregar cliente' : 'Editar cliente'),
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
                      controller: cedula,
                      validator: validarCedula,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      maxLength: 10,

                      decoration: const InputDecoration(labelText: 'Cedula'),
                    ),
                    TextFormField(
                      controller: nombres,
                      validator: (valor) => validarNombre(valor, 150),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp('[$letrasNombre]'),
                        ),
                      ],
                      maxLength: 150,

                      decoration: const InputDecoration(labelText: 'Nombres'),
                    ),
                    TextFormField(
                      controller: correo,
                      validator: validarCorreo,
                      inputFormatters: [
                        FilteringTextInputFormatter.deny(RegExp(r'\s')),
                      ],
                      maxLength: 150,

                      decoration: const InputDecoration(labelText: 'Correo'),
                    ),
                    TextFormField(
                      controller: telefono,
                      validator: validarTelefono,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      maxLength: 15,

                      decoration: const InputDecoration(labelText: 'Telefono'),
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
                  validarCedula(cedula.text) != null ||
                      validarNombre(nombres.text, 150) != null ||
                      validarCorreo(correo.text) != null ||
                      validarTelefono(telefono.text) != null
                  ? null
                  : () {
                      if (formularioClave.currentState?.validate() != true) {
                        return;
                      }
                      Navigator.of(contexto).pop(
                        Cliente(
                          id: fila?.id ?? 0,

                          cedula: cedula.text.trim(),
                          nombres: nombres.text.trim(),
                          correo: correo.text.trim(),
                          telefono: telefono.text.trim(),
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
    cedula.dispose();
    nombres.dispose();
    correo.dispose();
    telefono.dispose();
    if (!mounted || datos == null) return;
    setState(() {
      ocupado = true;
      mensaje = null;
    });
    try {
      if (fila == null) {
        await ApiService.crearCliente(datos);
      } else {
        await ApiService.editarCliente(fila.id, datos);
      }
      if (mounted) await cargar();
    } catch (error) {
      if (mounted) setState(() => mensaje = error.toString());
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

  Future<void> reactivar(Cliente fila) async {
    setState(() {
      ocupado = true;
      mensaje = null;
    });
    try {
      await ApiService.editarCliente(
        fila.id,
        Cliente(
          id: fila.id,
          cedula: fila.cedula,
          nombres: fila.nombres,
          correo: fila.correo,
          telefono: fila.telefono,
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

  Future<void> desactivar(Cliente fila) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (contexto) => AlertDialog(
        title: const Text('¿Desactivar cliente?'),
        content: Text(fila.nombres),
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
      await ApiService.desactivarCliente(fila.id);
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
      title: const Text('Clientes'),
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
            title: Text(fila.nombres),
            subtitle: Text(
              '${fila.cedula} | ${fila.correo}\n${fila.telefono ?? "Sin telefono"}',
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
