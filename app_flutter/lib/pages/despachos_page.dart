import 'package:material_ui/material_ui.dart';

import 'seguimiento_despacho.dart';

import '../models/despacho.dart';
import '../services/api_service.dart';

class DespachosPage extends StatefulWidget {
  const DespachosPage({super.key});

  @override
  State<DespachosPage> createState() => _DespachosPageState();
}

class _DespachosPageState extends State<DespachosPage> {
  List<Despacho> filas = [];
  String? mensaje;
  bool cargando = false;

  @override
  void initState() {
    super.initState();
    cargar();
  }

  Future<void> cargar() async {
    setState(() {
      cargando = true;
      mensaje = null;
    });
    try {
      final datos = await ApiService.obtenerDespachos();
      if (mounted) setState(() => filas = datos);
    } catch (error) {
      if (mounted) setState(() => mensaje = error.toString());
    } finally {
      if (mounted) setState(() => cargando = false);
    }
  }

  String? siguienteEstado(String estado) {
    if (estado == 'EN_PREPARACION') return 'EN_CAMINO';
    if (estado == 'EN_CAMINO') return 'ENTREGADO';
    return null;
  }

  Future<void> avanzar(Despacho fila, String siguiente) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (contexto) => AlertDialog(
        title: const Text('Avanzar estado'),
        content: Text(
          '¿Cambiar el despacho del pedido #${fila.pedidoId} a $siguiente?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(contexto).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(contexto).pop(true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    if (!mounted || confirmado != true || cargando) return;
    setState(() {
      cargando = true;
      mensaje = null;
    });
    try {
      await ApiService.avanzarEstadoDespacho(fila.id, siguiente);
      if (mounted) await cargar();
    } catch (error) {
      if (mounted) setState(() => mensaje = error.toString());
    } finally {
      if (mounted) setState(() => cargando = false);
    }
  }

  void verDetalle(int id, String titulo) {
    final consulta = ApiService.obtenerDespacho(id);
    showDialog<void>(
      context: context,
      builder: (contexto) => AlertDialog(
        title: Text(titulo),
        content: SizedBox(
          width: 520,
          child: FutureBuilder<Despacho>(
            future: consulta,
            builder: (_, respuesta) {
              final dato = respuesta.data;
              return SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (respuesta.hasError)
                      Text(respuesta.error.toString())
                    else if (dato == null)
                      const LinearProgressIndicator()
                    else ...[
                      Text('Pedido #${dato.pedidoId} | ${dato.cliente}'),
                      if (!ApiService.esAdmin)
                        SeguimientoDespacho(estado: dato.estado),
                      Text(
                        'Sucursal: ${dato.sucursal} | Estado: ${dato.estado}',
                      ),
                      Text(
                        'Destino: ${dato.direccion} (${dato.latitudDestino}, ${dato.longitudDestino})',
                      ),
                      Text(
                        'Costo de envio: ${dato.costoEnvio.toStringAsFixed(2)}',
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(contexto).pop(),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(ApiService.esAdmin ? 'Despachos' : 'Mis despachos'),
      actions: [
        IconButton(
          onPressed: cargando ? null : cargar,
          icon: const Icon(Icons.refresh),
          tooltip: 'Actualizar',
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(12),
      children: [
        if (cargando) const LinearProgressIndicator(),
        if (mensaje != null) Text(mensaje!),
        if (!cargando && mensaje == null && filas.isEmpty)
          const Text('No hay registros'),
        for (final fila in filas)
          ListTile(
            title: Text('Pedido #${fila.pedidoId}'),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${fila.cliente} | ${fila.direccion}'),
                if (ApiService.esAdmin)
                  Chip(label: Text(fila.estado))
                else
                  SeguimientoDespacho(estado: fila.estado),
              ],
            ),
            trailing: ApiService.esAdmin && siguienteEstado(fila.estado) != null
                ? IconButton(
                    onPressed: cargando
                        ? null
                        : () => avanzar(fila, siguienteEstado(fila.estado)!),
                    icon: const Icon(Icons.arrow_forward),
                    tooltip: 'Avanzar estado',
                  )
                : null,
            onTap: () => verDetalle(
              fila.id,
              'Pedido #${fila.pedidoId} - ${fila.estado}',
            ),
          ),
      ],
    ),
  );
}
