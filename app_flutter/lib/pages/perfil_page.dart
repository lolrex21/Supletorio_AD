import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/perfil.dart';
import '../services/api_service.dart';
import 'validacion_campos.dart';

class PerfilPage extends StatefulWidget {
  const PerfilPage({super.key});

  @override
  State<PerfilPage> createState() => _PerfilPageState();
}

class _PerfilPageState extends State<PerfilPage> {
  final formularioPerfil = GlobalKey<FormState>();
  final formularioClave = GlobalKey<FormState>();
  final nombre = TextEditingController();
  final telefono = TextEditingController();
  final actual = TextEditingController();
  final nueva = TextEditingController();
  final confirmar = TextEditingController();
  Perfil? perfil;
  String? errorCarga;
  bool ocupado = false;

  @override
  void initState() {
    super.initState();
    cargar();
  }

  Future<void> cargar() async {
    setState(() => errorCarga = null);
    try {
      final datos = await ApiService.obtenerPerfil();
      if (!mounted) return;
      setState(() {
        perfil = datos;
        nombre.text = datos.nombres ?? datos.nombre;
        telefono.text = datos.telefono ?? '';
      });
    } catch (error) {
      if (mounted) setState(() => errorCarga = error.toString());
    }
  }

  Future<void> guardarPerfil() async {
    if (ocupado || !formularioPerfil.currentState!.validate()) return;
    setState(() => ocupado = true);
    try {
      await ApiService.editarPerfil(
        nombre.text.trim(),
        telefono: telefono.text,
      );
      avisar('Perfil actualizado');
    } catch (error) {
      avisar(error.toString());
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

  Future<void> guardarClave() async {
    if (ocupado || !formularioClave.currentState!.validate()) return;
    setState(() => ocupado = true);
    try {
      await ApiService.cambiarPassword(actual.text, nueva.text);
      if (!mounted) return;
      formularioClave.currentState!.reset();
      actual.clear();
      nueva.clear();
      confirmar.clear();
      avisar('Contraseña actualizada');
    } catch (error) {
      avisar(error.toString());
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

  void avisar(String mensaje) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(mensaje)));
  }

  @override
  void dispose() {
    for (final campo in [nombre, telefono, actual, nueva, confirmar]) {
      campo.dispose();
    }
    super.dispose();
  }

  Widget dato(String etiqueta, String valor) => Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: '$etiqueta: ',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        TextSpan(text: valor),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final datos = perfil;
    final esCliente = datos?.rol == 'cliente';
    return Scaffold(
      appBar: AppBar(title: const Text('Mi perfil')),
      body: datos == null
          ? Center(
              child: errorCarga == null
                  ? const CircularProgressIndicator()
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(errorCarga!),
                        TextButton(
                          onPressed: cargar,
                          child: const Text('Reintentar'),
                        ),
                      ],
                    ),
            )
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                dato('Correo', datos.correo),
                dato('Rol', datos.rol),
                if (datos.cedula != null) dato('Cédula', datos.cedula!),
                const Divider(),
                Form(
                  key: formularioPerfil,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Datos personales',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      TextFormField(
                        controller: nombre,
                        enabled: !ocupado,
                        maxLength: 100,
                        decoration: InputDecoration(
                          labelText: esCliente ? 'Nombres' : 'Nombre',
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp('[$letrasNombre]'),
                          ),
                        ],
                        validator: (texto) => validarNombre(texto, 100),
                      ),
                      if (esCliente)
                        TextFormField(
                          controller: telefono,
                          enabled: !ocupado,
                          maxLength: 15,
                          decoration: const InputDecoration(
                            labelText: 'Teléfono (opcional)',
                          ),
                          keyboardType: TextInputType.phone,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          validator: validarTelefono,
                        ),
                      FilledButton(
                        onPressed: ocupado ? null : guardarPerfil,
                        child: const Text('Guardar perfil'),
                      ),
                    ],
                  ),
                ),
                const Divider(),
                Form(
                  key: formularioClave,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Cambiar contraseña',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      TextFormField(
                        controller: actual,
                        enabled: !ocupado,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Contraseña actual',
                        ),
                        validator: (texto) => (texto ?? '').isEmpty
                            ? 'Ingresa tu contraseña actual.'
                            : null,
                      ),
                      TextFormField(
                        controller: nueva,
                        enabled: !ocupado,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Nueva contraseña',
                        ),
                        validator: (texto) => texto == actual.text
                            ? 'La nueva contraseña debe ser distinta.'
                            : validarPassword(texto),
                      ),
                      TextFormField(
                        controller: confirmar,
                        enabled: !ocupado,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Confirmar contraseña',
                        ),
                        validator: (texto) =>
                            confirmarPassword(texto, nueva.text),
                      ),
                      const SizedBox(height: 8),
                      FilledButton(
                        onPressed: ocupado ? null : guardarClave,
                        child: const Text('Cambiar contraseña'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
