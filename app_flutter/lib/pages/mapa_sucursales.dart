import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/sucursal.dart';

class MapaSucursales extends StatelessWidget {
  final List<Sucursal> sucursales;
  final LatLng? destino;
  final int? sucursalId;
  final LatLng centro;
  final double zoom;
  final ValueChanged<LatLng>? alElegirDestino;
  final ValueChanged<Sucursal>? alTocarSucursal;

  const MapaSucursales({
    super.key,
    required this.sucursales,
    this.destino,
    this.sucursalId,
    this.centro = const LatLng(-1.8312, -78.1834),
    this.zoom = 6,
    this.alElegirDestino,
    this.alTocarSucursal,
  });

  Color colorSucursal(Sucursal sucursal) {
    if (sucursal.id == sucursalId) return Colors.deepPurple;
    if (sucursal.id.isEven) return Colors.red.shade800;
    return Colors.blue.shade800;
  }

  @override
  Widget build(BuildContext context) => FlutterMap(
    options: MapOptions(
      initialCenter: centro,
      initialZoom: zoom,
      onTap: (_, punto) => alElegirDestino?.call(punto),
    ),
    children: [
      TileLayer(
        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
        userAgentPackageName: 'com.distristore.app',
      ),
      if (destino != null && sucursalId != null)
        PolylineLayer(
          polylines: [
            for (final sucursal in sucursales)
              if (sucursal.id == sucursalId)
                Polyline(
                  points: [
                    LatLng(sucursal.latitud, sucursal.longitud),
                    destino!,
                  ],
                  strokeWidth: 4,
                  color: Colors.deepPurple,
                ),
          ],
        ),
      MarkerLayer(
        markers: [
          for (final sucursal in sucursales)
            Marker(
              point: LatLng(sucursal.latitud, sucursal.longitud),
              width: 110,
              height: 50,
              child: GestureDetector(
                onTap: alTocarSucursal == null
                    ? null
                    : () => alTocarSucursal!(sucursal),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.store, color: colorSucursal(sucursal)),
                    ColoredBox(
                      color: Colors.white,
                      child: Text(
                        sucursal.nombre,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (destino != null)
            Marker(
              point: destino!,
              width: 40,
              height: 40,
              child: Icon(
                Icons.location_on,
                color: Colors.green.shade800,
                size: 38,
                semanticLabel: 'Destino',
              ),
            ),
        ],
      ),
      const Align(
        alignment: Alignment.bottomRight,
        child: ColoredBox(
          color: Colors.white,
          child: Text(' OpenStreetMap contributors '),
        ),
      ),
    ],
  );
}
