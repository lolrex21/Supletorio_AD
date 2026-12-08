import 'package:material_ui/material_ui.dart';

import '../models/salud.dart';
import '../services/api_service.dart';
import 'instancia_pedidos.dart';
import 'categorias_page.dart';
import 'productos_page.dart';
import 'sucursales_page.dart';
import 'clientes_page.dart';
import 'inventarios_page.dart';
import 'mapa_page.dart';
import 'nuevo_pedido_page.dart';
import 'pedidos_page.dart';
import 'facturas_page.dart';
import 'despachos_page.dart';
import 'historial_page.dart';
import 'perfil_page.dart';
import 'usuarios_page.dart';
import 'stock_bajo_page.dart';
import 'reportes_page.dart';

class InicioPage extends StatefulWidget {
  const InicioPage({super.key});

  @override
  State<InicioPage> createState() => _InicioPageState();
}

class _InicioPageState extends State<InicioPage> {
  Salud? salud;
  String? mensaje;

  @override
  void initState() {
    super.initState();
    if (ApiService.esAdmin) consultarSalud();
  }

  Future<void> consultarSalud() async {
    try {
      final resultado = await ApiService.obtenerSalud();
      if (!mounted) return;
      setState(() {
        salud = resultado;
        mensaje = null;
      });
    } catch (error) {
      if (mounted) setState(() => mensaje = error.toString());
    }
  }

  Widget opcion(
    String titulo,
    String subtitulo,
    IconData icono,
    Widget pagina, {
    bool actualizarAlVolver = false,
  }) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () async {
        await Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => pagina));
        if (mounted && actualizarAlVolver) setState(() {});
      },
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icono, size: 30, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 6),
            Text(
              titulo,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(subtitulo, textAlign: TextAlign.center),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('DistriStore 360'),
      actions: [
        if (ApiService.esAdmin)
          IconButton(
            onPressed: consultarSalud,
            icon: const Icon(Icons.refresh),
            tooltip: 'Consultar salud',
          ),
        IconButton(
          onPressed: () {
            ApiService.cerrarSesion();
            Navigator.of(context).pushNamedAndRemoveUntil('/', (_) => false);
          },
          icon: const Icon(Icons.logout),
          tooltip: 'Cerrar sesion',
        ),
      ],
    ),
    body: Column(
      children: [
        ListTile(
          title: Text(
            'Hola, ${ApiService.nombre}',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          trailing: Chip(
            label: Text(ApiService.esAdmin ? 'Administrador' : 'Cliente'),
          ),
        ),
        const InstanciaPedidos(),
        if (salud != null)
          Text(
            '/api/health: ${salud!.estado} | BD: ${salud!.baseDatos} | Host: ${salud!.host}',
          ),
        if (mensaje != null) Text(mensaje!),
        Expanded(
          child: GridView.extent(
            maxCrossAxisExtent: 220,
            mainAxisExtent: 145,
            padding: const EdgeInsets.all(16),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            children: [
              opcion(
                'Mi perfil',
                'Editar datos y contraseña',
                Icons.person,
                const PerfilPage(),
                actualizarAlVolver: true,
              ),
              if (ApiService.esAdmin) ...[
                opcion(
                  'Stock bajo',
                  'Revisar existencias bajas',
                  Icons.warning_amber,
                  const StockBajoPage(),
                ),
                opcion(
                  'Reportes',
                  'Consultar ventas',
                  Icons.bar_chart,
                  const ReportesPage(),
                ),
                opcion(
                  'Usuarios',
                  'Gestionar cuentas',
                  Icons.manage_accounts,
                  const UsuariosPage(),
                ),
                opcion(
                  'Categorías',
                  'Gestionar categorías',
                  Icons.category,
                  const CategoriasPage(),
                ),
                opcion(
                  'Productos',
                  'Gestionar catálogo',
                  Icons.inventory_2,
                  const ProductosPage(),
                ),
                opcion(
                  'Sucursales',
                  'Gestionar tiendas',
                  Icons.store,
                  const SucursalesPage(),
                ),
                opcion(
                  'Clientes',
                  'Gestionar clientes',
                  Icons.people,
                  const ClientesPage(),
                ),
                opcion(
                  'Inventarios',
                  'Consultar existencias',
                  Icons.warehouse,
                  const InventariosPage(),
                ),
                opcion(
                  'Nuevo pedido',
                  'Registrar una compra',
                  Icons.shopping_cart,
                  const NuevoPedidoPage(),
                ),
                opcion(
                  'Pedidos',
                  'Revisar pedidos',
                  Icons.receipt_long,
                  const PedidosPage(),
                ),
                opcion(
                  'Facturas',
                  'Consultar comprobantes',
                  Icons.request_quote,
                  const FacturasPage(),
                ),
                opcion(
                  'Despachos',
                  'Consultar envíos',
                  Icons.local_shipping,
                  const DespachosPage(),
                ),
                opcion(
                  'Historial',
                  'Consultar eventos',
                  Icons.history,
                  const HistorialPage(),
                ),
              ] else ...[
                opcion(
                  'Comprar',
                  'Armar tu pedido',
                  Icons.shopping_cart,
                  const NuevoPedidoPage(),
                ),
                opcion(
                  'Mis pedidos',
                  'Ver compras y facturas',
                  Icons.receipt_long,
                  const PedidosPage(),
                ),
                opcion(
                  'Mis despachos',
                  'Seguir tus envíos',
                  Icons.local_shipping,
                  const DespachosPage(),
                ),
                opcion(
                  'Historial',
                  'Consultar tus compras',
                  Icons.history,
                  const HistorialPage(),
                ),
              ],
              opcion(
                'Mapa de sucursales',
                'Encontrar tiendas',
                Icons.map,
                const MapaPage(),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
