import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../services/api_service.dart';
import 'inicio_page.dart';
import 'validacion_campos.dart';

class RegistroPage extends StatefulWidget {
  const RegistroPage({super.key});

  @override
  State<RegistroPage> createState() => _RegistroPageState();
}

class _RegistroPageState extends State<RegistroPage> {
  final formulario = GlobalKey<FormState>();
  final cedula = TextEditingController();
  final nombres = TextEditingController();
  final correo = TextEditingController();
  final telefono = TextEditingController();
  final clave = TextEditingController();
  final confirmar = TextEditingController();
  bool guardando = false;
  String? mensaje;

  Future<void> registrar() async {
    if (guardando || !formulario.currentState!.validate()) return;
    setState(() {
      guardando = true;
      mensaje = null;
    });
    try {
      await ApiService.registrar(
        cedula.text,
        nombres.text.trim(),
        correo.text.trim(),
        telefono.text,
        clave.text,
      );
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const InicioPage()),
        (_) => false,
      );
    } catch (error) {
      if (mounted) setState(() => mensaje = error.toString());
    } finally {
      if (mounted) setState(() => guardando = false);
    }
  }

  @override
  void dispose() {
    for (final campo in [cedula, nombres, correo, telefono, clave, confirmar]) {
      campo.dispose();
    }
    super.dispose();
  }

  Widget campo(
    String etiqueta,
    TextEditingController controlador,
    FormFieldValidator<String> validar, {
    int? maximo,
    TextInputFormatter? formato,
    TextInputType? tipo,
    bool ocultar = false,
  }) => TextFormField(
    controller: controlador,
    enabled: !guardando,
    decoration: InputDecoration(labelText: etiqueta),
    maxLength: maximo,
    inputFormatters: formato == null ? null : [formato],
    keyboardType: tipo,
    obscureText: ocultar,
    textInputAction: TextInputAction.done,
    onFieldSubmitted: (_) => registrar(),
    validator: validar,
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !guardando,
    child: Scaffold(
      appBar: AppBar(title: const Text('Crear cuenta')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Form(
            key: formulario,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                campo(
                  'Cédula',
                  cedula,
                  validarCedula,
                  maximo: 10,
                  formato: FilteringTextInputFormatter.digitsOnly,
                  tipo: TextInputType.number,
                ),
                campo(
                  'Nombres',
                  nombres,
                  (texto) => validarNombre(texto, 100),
                  maximo: 100,
                  formato: FilteringTextInputFormatter.allow(
                    RegExp('[$letrasNombre]'),
                  ),
                ),
                campo(
                  'Correo',
                  correo,
                  validarCorreo,
                  maximo: 150,
                  tipo: TextInputType.emailAddress,
                ),
                campo(
                  'Teléfono (opcional)',
                  telefono,
                  validarTelefono,
                  maximo: 15,
                  formato: FilteringTextInputFormatter.digitsOnly,
                  tipo: TextInputType.phone,
                ),
                campo('Contraseña', clave, validarPassword, ocultar: true),
                campo(
                  'Confirmar contraseña',
                  confirmar,
                  (texto) => confirmarPassword(texto, clave.text),
                  ocultar: true,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: guardando ? null : registrar,
                  child: Text(guardando ? 'Creando cuenta...' : 'Crear cuenta'),
                ),
                if (mensaje != null) Text(mensaje!),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
