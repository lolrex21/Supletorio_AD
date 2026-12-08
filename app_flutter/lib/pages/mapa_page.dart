import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart';

import '../models/existencia_sucursal.dart';
import '../models/sucursal.dart';
import '../services/api_service.dart';
import 'mapa_sucursales.dart';

class MapaPage extends StatefulWidget {
  const MapaPage({super.key});

  @override
  State<MapaPage> createState() => _MapaPageState();
}

class _MapaPageState extends State<MapaPage> {
  List<Sucursal> sucursales = [];
  LatLng? destino;
  String? mensaje;

  @override
  void initState() {
    super.initState();
    cargar();
  }

  Future<void> cargar() async {
    try {
      final resultado = await ApiService.obtenerSucursales();
      if (mounted) {
        setState(() {
          sucursales = resultado;
          mensaje = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => mensaje = error.toString());
    }
  }

  void verInventario(Sucursal sucursal) {
    final consulta = ApiService.obtenerInventarioSucursal(sucursal.id);
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => SafeArea(
        child: FutureBuilder<List<ExistenciaSucursal>>(
          future: consulta,
          builder: (_, resultado) {
            if (resultado.hasError) {
              return Padding(
                padding: const EdgeInsets.all(16),
                child: Text(resultado.error.toString()),
              );
            }
            if (!resultado.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return ListView(
              children: [
                ListTile(
                  title: Text(sucursal.nombre),
                  subtitle: Text(sucursal.direccion),
                ),
                if (resultado.data!.isEmpty)
                  const ListTile(title: Text('No hay inventario')),
                for (final fila in resultado.data!)
                  ListTile(
                    title: Text(fila.producto),
                    subtitle: Text(
                      'Stock: ${fila.stock} | Precio: ${fila.precio.toStringAsFixed(2)}',
                    ),
                    textColor: fila.estadoProducto ? null : Colors.grey,
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Mapa de sucursales'),
      actions: [
        IconButton(
          onPressed: cargar,
          icon: const Icon(Icons.refresh),
          tooltip: 'Actualizar',
        ),
      ],
    ),
    body: ListView(
      children: [
        if (mensaje != null) Text(mensaje!),
        if (destino != null)
          Text(
            'Destino: ${destino!.latitude.toStringAsFixed(6)}, ${destino!.longitude.toStringAsFixed(6)}',
          ),
        SizedBox(
          height: 380,
          child: MapaSucursales(
            sucursales: sucursales,
            destino: destino,
            alElegirDestino: (punto) => setState(() => destino = punto),
            alTocarSucursal: verInventario,
          ),
        ),
      ],
    ),
  );
}
