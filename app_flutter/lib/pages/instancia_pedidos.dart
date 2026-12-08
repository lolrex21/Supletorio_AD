import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';

class InstanciaPedidos extends StatelessWidget {
  const InstanciaPedidos({super.key});

  @override
  Widget build(BuildContext context) => !ApiService.esAdmin
      ? const SizedBox.shrink()
      : ValueListenableBuilder<String>(
          valueListenable: ApiService.instancia,
          builder: (_, instancia, _) =>
              Text('Instancia de pedidos: $instancia'),
        );
}
