import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';
import 'inicio_page.dart';
import 'registro_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final correo = TextEditingController();
  final clave = TextEditingController();
  bool cargando = false;
  String? mensaje;

  Future<void> entrar() async {
    if (cargando) return;
    setState(() {
      cargando = true;
      mensaje = null;
    });
    try {
      await ApiService.iniciarSesion(correo.text.trim(), clave.text);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const InicioPage()),
      );
    } catch (error) {
      if (mounted) setState(() => mensaje = error.toString());
    } finally {
      if (mounted) setState(() => cargando = false);
    }
  }

  @override
  void dispose() {
    correo.dispose();
    clave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.storefront,
                    size: 52,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  Text(
                    'DistriStore 360',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: correo,
                    enabled: !cargando,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => entrar(),
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Correo'),
                  ),
                  TextField(
                    controller: clave,
                    enabled: !cargando,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => entrar(),
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Contrasena'),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: cargando ? null : entrar,
                    child: cargando
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Ingresar'),
                  ),
                  TextButton(
                    onPressed: cargando
                        ? null
                        : () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const RegistroPage(),
                              ),
                            );
                          },
                    child: const Text('Crear cuenta'),
                  ),
                  if (mensaje != null) Text(mensaje!),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
