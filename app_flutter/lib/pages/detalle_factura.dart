import 'package:material_ui/material_ui.dart';

import 'seguimiento_despacho.dart';

import '../models/pedido.dart';

class DetalleFactura extends StatelessWidget {
  final Pedido pedido;

  const DetalleFactura({super.key, required this.pedido});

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

  Widget seccion(String titulo) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 4),
    child: Text(
      titulo,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
    ),
  );

  String dinero(double? valor) =>
      valor == null ? '—' : '\$ ${valor.toStringAsFixed(2)}';

  @override
  Widget build(BuildContext context) {
    final factura = pedido.factura;
    final despacho = pedido.despacho;
    final xml = factura?.xml;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (factura != null)
          Text(
            'Factura ${factura.numero}',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          )
        else
          const Text('Pedido sin factura'),
        const Divider(),
        seccion('Cliente'),
        dato('Nombre', pedido.cliente),
        const Divider(),
        seccion('Productos'),
        Table(
          border: TableBorder(
            horizontalInside: BorderSide(color: Theme.of(context).dividerColor),
          ),
          columnWidths: const {
            0: FlexColumnWidth(2),
            1: FlexColumnWidth(0.75),
            2: FlexColumnWidth(1.2),
            3: FlexColumnWidth(1.2),
          },
          children: [
            TableRow(
              children: [
                for (final titulo in [
                  'Producto',
                  'Cant.',
                  'Precio',
                  'Subtotal',
                ])
                  Padding(
                    padding: const EdgeInsets.all(3),
                    child: Text(
                      titulo,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
              ],
            ),
            for (final linea in pedido.detalles)
              TableRow(
                children: [
                  for (final valor in [
                    linea.producto,
                    '${linea.cantidad}',
                    dinero(linea.precio),
                    dinero(linea.subtotal),
                  ])
                    Padding(
                      padding: const EdgeInsets.all(3),
                      child: Text(valor),
                    ),
                ],
              ),
          ],
        ),
        const Divider(),
        seccion('Totales'),
        if (factura != null) ...[
          dato('Subtotal', dinero(factura.subtotal)),
          dato('IVA 15%', dinero(factura.impuesto)),
        ],
        dato('TOTAL', dinero(factura?.total ?? pedido.total)),
        const Divider(),
        seccion('Despacho'),
        if (despacho == null)
          const Text('Despacho pendiente')
        else ...[
          dato('Estado', despacho.estado),
          SeguimientoDespacho(estado: despacho.estado),
          dato('Costo de envío', dinero(despacho.costoEnvio)),
          dato('Dirección', despacho.direccion),
        ],
        if (xml != null)
          OutlinedButton.icon(
            icon: const Icon(Icons.code),
            label: const Text('Ver XML'),
            onPressed: () => showDialog<void>(
              context: context,
              builder: (dialogo) => AlertDialog(
                title: const Text('XML de la factura'),
                content: SizedBox(
                  width: 520,
                  child: SingleChildScrollView(
                    child: SelectableText(
                      xml,
                      style: const TextStyle(fontFamily: 'monospace'),
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogo),
                    child: const Text('Cerrar'),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
