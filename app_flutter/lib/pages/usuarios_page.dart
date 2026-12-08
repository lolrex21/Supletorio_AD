import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/cliente.dart';
import '../models/usuario.dart';
import '../services/api_service.dart';
import 'validacion_campos.dart';

class UsuariosPage extends StatefulWidget {
  const UsuariosPage({super.key});

  @override
  State<UsuariosPage> createState() => _UsuariosPageState();
}

class _UsuariosPageState extends State<UsuariosPage> {
  List<Usuario> usuarios = [];
  String? mensaje;
  bool ocupado = true;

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
      final datos = await ApiService.obtenerUsuarios();
      if (mounted) setState(() => usuarios = datos);
    } catch (error) {
      if (mounted) setState(() => mensaje = error.toString());
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

  void avisar(String texto) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  Future<void> abrirFormulario([Usuario? usuario]) async {
    setState(() => ocupado = true);
    try {
      final clientes = await ApiService.obtenerClientes();
      if (!mounted) return;
      final guardado = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) =>
            _FormularioUsuario(usuario: usuario, clientes: clientes),
      );
      if (mounted && guardado == true) await cargar();
    } catch (error) {
      avisar(error.toString());
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

  Future<void> resetear(Usuario usuario) async {
    final formulario = GlobalKey<FormState>();
    var clave = '';
    final nueva = await showDialog<String>(
      context: context,
      builder: (dialogo) => AlertDialog(
        title: Text('Restablecer contraseña de ${usuario.nombre}'),
        content: Form(
          key: formulario,
          child: TextFormField(
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Nueva contraseña'),
            validator: validarPassword,
            onSaved: (texto) => clave = texto!,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogo),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (!formulario.currentState!.validate()) return;
              formulario.currentState!.save();
              Navigator.pop(dialogo, clave);
            },
            child: const Text('Restablecer'),
          ),
        ],
      ),
    );
    if (nueva == null || !mounted) return;
    setState(() => ocupado = true);
    try {
      await ApiService.resetearPassword(usuario.id, nueva);
      avisar('Contraseña restablecida');
    } catch (error) {
      avisar(error.toString());
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

  Future<void> desactivar(Usuario usuario) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogo) => AlertDialog(
        title: Text('¿Desactivar a ${usuario.nombre}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogo),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogo, true),
            child: const Text('Desactivar'),
          ),
        ],
      ),
    );
    if (confirmado != true || !mounted) return;
    setState(() => ocupado = true);
    try {
      await ApiService.desactivarUsuario(usuario.id);
      if (mounted) await cargar();
    } catch (error) {
      avisar(error.toString());
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ApiService.esAdmin) {
      return Scaffold(
        appBar: AppBar(title: const Text('Usuarios')),
        body: const Center(
          child: Text('No tiene permisos para esta operación'),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Usuarios')),
      floatingActionButton: FloatingActionButton(
        onPressed: ocupado ? null : abrirFormulario,
        tooltip: 'Agregar usuario',
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          if (ocupado) const LinearProgressIndicator(),
          if (mensaje != null) ...[
            Text(mensaje!),
            TextButton(onPressed: cargar, child: const Text('Reintentar')),
          ],
          if (!ocupado && mensaje == null && usuarios.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('No hay usuarios'),
            ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 80),
              children: [
                for (final usuario in usuarios)
                  Card(
                    child: ListTile(
                      title: Text(
                        usuario.nombre,
                        style: TextStyle(
                          color: usuario.estado ? null : Colors.grey,
                        ),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(usuario.correo),
                          if (usuario.cliente != null)
                            Text('Cliente: ${usuario.cliente}'),
                          Wrap(
                            spacing: 6,
                            children: [
                              Chip(label: Text(usuario.rol)),
                              if (!usuario.estado)
                                const Chip(label: Text('Inactivo')),
                            ],
                          ),
                          Wrap(
                            children: [
                              IconButton(
                                onPressed: ocupado
                                    ? null
                                    : () => abrirFormulario(usuario),
                                icon: const Icon(Icons.edit),
                                tooltip: 'Editar usuario',
                              ),
                              IconButton(
                                onPressed: ocupado
                                    ? null
                                    : () => resetear(usuario),
                                icon: const Icon(Icons.lock_reset),
                                tooltip: 'Restablecer contraseña',
                              ),
                              if (usuario.estado)
                                IconButton(
                                  onPressed: ocupado
                                      ? null
                                      : () => desactivar(usuario),
                                  icon: const Icon(Icons.toggle_off),
                                  tooltip: 'Desactivar usuario',
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FormularioUsuario extends StatefulWidget {
  final Usuario? usuario;
  final List<Cliente> clientes;

  const _FormularioUsuario({required this.usuario, required this.clientes});

  @override
  State<_FormularioUsuario> createState() => _FormularioUsuarioState();
}

class _FormularioUsuarioState extends State<_FormularioUsuario> {
  final formulario = GlobalKey<FormState>();
  final nombre = TextEditingController();
  final correo = TextEditingController();
  final clave = TextEditingController();
  String rol = 'cliente';
  bool estado = true;
  int? cliente;
  bool guardando = false;
  String? mensaje;

  @override
  void initState() {
    super.initState();
    final usuario = widget.usuario;
    if (usuario == null) return;
    nombre.text = usuario.nombre;
    rol = usuario.rol;
    estado = usuario.estado;
    if (widget.clientes.any((fila) => fila.id == usuario.clienteId)) {
      cliente = usuario.clienteId;
    }
  }

  @override
  void dispose() {
    nombre.dispose();
    correo.dispose();
    clave.dispose();
    super.dispose();
  }

  Future<void> guardar() async {
    if (guardando || !formulario.currentState!.validate()) return;
    setState(() {
      guardando = true;
      mensaje = null;
    });
    try {
      final usuario = widget.usuario;
      final clienteId = rol == 'cliente' ? cliente : null;
      if (usuario == null) {
        await ApiService.crearUsuario(
          nombre.text.trim(),
          correo.text.trim(),
          clave.text,
          rol,
          clienteId,
        );
      } else {
        await ApiService.editarUsuario(
          usuario.id,
          nombre.text.trim(),
          rol,
          estado,
          clienteId,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) setState(() => mensaje = error.toString());
    } finally {
      if (mounted) setState(() => guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final nuevo = widget.usuario == null;
    return PopScope(
      canPop: !guardando,
      child: AlertDialog(
        title: Text(nuevo ? 'Agregar usuario' : 'Editar usuario'),
        scrollable: true,
        content: Form(
          key: formulario,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nombre,
                enabled: !guardando,
                maxLength: 100,
                decoration: const InputDecoration(labelText: 'Nombre'),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp('[$letrasNombre]')),
                ],
                validator: (texto) => validarNombre(texto, 100),
              ),
              if (nuevo) ...[
                TextFormField(
                  controller: correo,
                  enabled: !guardando,
                  maxLength: 150,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Correo'),
                  validator: validarCorreo,
                ),
                TextFormField(
                  controller: clave,
                  enabled: !guardando,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Contraseña'),
                  validator: validarPassword,
                ),
              ],
              DropdownButtonFormField<String>(
                initialValue: rol,
                decoration: const InputDecoration(labelText: 'Rol'),
                items: const [
                  DropdownMenuItem(
                    value: 'admin',
                    child: Text('Administrador'),
                  ),
                  DropdownMenuItem(value: 'cliente', child: Text('Cliente')),
                ],
                onChanged: guardando
                    ? null
                    : (valor) => setState(() => rol = valor!),
              ),
              if (rol == 'cliente')
                DropdownButtonFormField<int>(
                  initialValue: cliente,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Cliente asociado',
                  ),
                  items: [
                    for (final fila in widget.clientes)
                      DropdownMenuItem(
                        value: fila.id,
                        child: Text(
                          fila.nombres,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: guardando
                      ? null
                      : (valor) => setState(() => cliente = valor),
                  validator: (_) =>
                      cliente == null ? 'Selecciona un cliente.' : null,
                ),
              if (!nuevo)
                SwitchListTile(
                  title: const Text('Activo'),
                  value: estado,
                  onChanged: guardando
                      ? null
                      : (valor) => setState(() => estado = valor),
                ),
              if (mensaje != null) Text(mensaje!),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: guardando ? null : () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: guardando ? null : guardar,
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }
}
