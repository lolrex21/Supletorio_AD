import 'package:material_ui/material_ui.dart';

import 'pages/login_page.dart';
import 'services/api_service.dart';

void main() => runApp(const DistriStore());

class DistriStore extends StatefulWidget {
  const DistriStore({super.key});

  @override
  State<DistriStore> createState() => _DistriStoreState();
}

class _DistriStoreState extends State<DistriStore> {
  final navegador = GlobalKey<NavigatorState>();
  final avisos = GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    ApiService.alExpirar = () {
      navegador.currentState?.pushNamedAndRemoveUntil('/', (_) => false);
      avisos.currentState?.showSnackBar(
        const SnackBar(content: Text('Sesion expirada')),
      );
    };
  }

  @override
  void dispose() {
    ApiService.alExpirar = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'DistriStore 360',
    debugShowCheckedModeBanner: false,
    navigatorKey: navegador,
    scaffoldMessengerKey: avisos,
    theme: ThemeData(colorSchemeSeed: Colors.teal),
    home: const LoginPage(),
  );
}
