import 'package:material_ui/material_ui.dart';

class SeguimientoDespacho extends StatelessWidget {
  final String estado;
  const SeguimientoDespacho({super.key, required this.estado});

  Widget paso(
    BuildContext context,
    IconData icono,
    String texto,
    String codigo,
  ) {
    final activo = estado == codigo;
    return Expanded(
      child: Column(
        children: [
          Icon(
            icono,
            color: activo ? Theme.of(context).colorScheme.primary : Colors.grey,
          ),
          Text(
            texto,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: activo ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Row(
    children: [
      paso(context, Icons.inventory, 'En preparación', 'EN_PREPARACION'),
      paso(context, Icons.local_shipping, 'En camino', 'EN_CAMINO'),
      paso(context, Icons.check_circle, 'Entregado', 'ENTREGADO'),
    ],
  );
}
