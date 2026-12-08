import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart';

import '../models/asignacion.dart';
import '../models/cliente.dart';
import '../models/distancia_sucursal.dart';
import '../models/linea_pedido.dart';
import '../models/pedido.dart';
import '../models/pedido_confirmado.dart';
import '../models/producto.dart';
import '../models/resultado_facturacion.dart';
import '../models/sucursal.dart';
import '../services/api_service.dart';
import 'instancia_pedidos.dart';
import 'detalle_factura.dart';
import 'mapa_sucursales.dart';

class NuevoPedidoPage extends StatefulWidget {
  const NuevoPedidoPage({super.key});

  @override
  State<NuevoPedidoPage> createState() => _NuevoPedidoPageState();
}

class _NuevoPedidoPageState extends State<NuevoPedidoPage> {
  final direccion = TextEditingController();
  final cantidades = <int, String>{};
  final lineas = <LineaPedido>[];
  List<Cliente> clientes = [];
  List<Producto> productos = [];
  String busqueda = '';
  String? categoriaElegida;
  List<Sucursal> sucursales = [];
  List<DistanciaSucursal> distancias = [];
  int? clienteId;
  bool esError = false;
  LatLng? destino;
  Asignacion? asignacion;
  PedidoConfirmado? pedido;
  ResultadoFacturacion? resultado;
  String? mensaje;
  bool ocupado = false;
  bool reintentar = false;

  @override
  void initState() {
    super.initState();
    cargar();
  }

  @override
  void dispose() {
    direccion.dispose();
    super.dispose();
  }

  Future<void> cargar() async {
    setState(() {
      ocupado = true;
      mensaje = null;
    });
    try {
      final listaClientes = ApiService.esAdmin
          ? await ApiService.obtenerClientes()
          : <Cliente>[];
      final listaProductos = await ApiService.obtenerProductos();
      final listaSucursales = await ApiService.obtenerSucursales();
      if (mounted) {
        setState(() {
          clientes = listaClientes.where((fila) => fila.estado).toList();
          if (!clientes.any((cliente) => cliente.id == clienteId)) {
            clienteId = null;
          }

          productos = listaProductos.where((fila) => fila.estado).toList();
          sucursales = listaSucursales.where((fila) => fila.estado).toList();
        });
      }
    } catch (error) {
      mostrarError(error.toString());
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

  void mostrarError(String texto) {
    if (!mounted) return;
    setState(() {
      esError = true;
      mensaje = texto;
    });
  }

  Producto productoDe(LineaPedido linea) =>
      productos.firstWhere((producto) => producto.id == linea.productoId);

  void agregarProducto(int id) {
    final unidades = int.tryParse((cantidades[id] ?? '1').trim());
    if (unidades == null || unidades <= 0) {
      mostrarError('La cantidad debe ser mayor a cero');
      return;
    }
    setState(() {
      final indice = lineas.indexWhere((linea) => linea.productoId == id);
      if (indice == -1) {
        lineas.add(LineaPedido(productoId: id, cantidad: unidades));
      } else {
        lineas[indice] = LineaPedido(
          productoId: id,
          cantidad: lineas[indice].cantidad + unidades,
        );
      }
      limpiarAsignacion();
    });
  }

  void limpiarAsignacion() {
    asignacion = null;
    distancias = [];
    mensaje = null;
  }

  Future<void> previsualizar() async {
    if (ocupado || pedido != null) return;
    if (ApiService.esAdmin && clienteId == null) {
      mostrarError('Selecciona el cliente');
      return;
    }
    final punto = destino;
    if (punto == null || lineas.isEmpty) {
      mostrarError('Agrega productos y toca el mapa para elegir el destino');
      return;
    }
    setState(() {
      limpiarAsignacion();
      ocupado = true;
    });
    Asignacion? propuesta;
    try {
      final respuesta = await ApiService.asignarSucursal(
        punto.latitude,
        punto.longitude,
        lineas,
      );
      if (mounted) {
        setState(() {
          propuesta = respuesta;
          asignacion = respuesta;
          distancias = respuesta.sucursales;
        });
      }
    } on ErrorApi catch (error) {
      if (mounted) {
        setState(() {
          esError = true;
          mensaje = error.mensaje;
          distancias = error.sucursales;
        });
      }
    } catch (error) {
      mostrarError(error.toString());
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
    final respuesta = propuesta;
    if (mounted && respuesta != null) await mostrarAsignacion(respuesta, punto);
  }

  Future<void> mostrarAsignacion(Asignacion propuesta, LatLng punto) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogo) => AlertDialog(
        title: const Text('Sucursal asignada'),
        scrollable: true,
        content: SizedBox(
          width: 420,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                propuesta.sucursal,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Text('Distancia: ${propuesta.distanciaKm.toStringAsFixed(2)} km'),
              Text(
                'Destino: ${direccion.text.trim().isEmpty ? textoCoordenadas(punto) : direccion.text.trim()}',
              ),
              const Divider(),
              for (final fila in propuesta.sucursales)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  selected: fila.id == propuesta.sucursalId,
                  leading: Icon(
                    fila.tieneStock ? Icons.check_circle : Icons.cancel,
                    color: fila.tieneStock
                        ? Colors.green.shade700
                        : Colors.red.shade700,
                  ),
                  title: Text('${fila.nombre} - ${fila.ciudad}'),
                  subtitle: Text(
                    '${fila.distanciaKm.toStringAsFixed(2)} km · ${fila.tieneStock ? 'Con stock' : 'Sin stock suficiente'}',
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogo, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogo, true),
            child: const Text('Confirmar pedido'),
          ),
        ],
      ),
    );
    if (mounted && confirmar == true) await confirmarPedido();
  }

  String textoCoordenadas(LatLng punto) {
    return 'Ubicacion ${punto.latitude.toStringAsFixed(5)}, '
        '${punto.longitude.toStringAsFixed(5)}';
  }

  Future<void> confirmarPedido() async {
    if (ocupado || pedido != null) return;
    final id = ApiService.esAdmin ? clienteId : ApiService.clienteId;
    if (!ApiService.esAdmin && id == null) {
      mostrarError('Usuario cliente sin cliente asociado');
      return;
    }
    if (id == null) {
      mostrarError('Selecciona el cliente');
      return;
    }
    final punto = destino;
    if (punto == null) {
      mostrarError('Toca el mapa para elegir el destino');
      return;
    }
    if (asignacion == null) {
      mostrarError('Primero calcula la sucursal');
      return;
    }
    var textoDireccion = direccion.text.trim();
    if (textoDireccion.isEmpty) {
      textoDireccion = textoCoordenadas(punto);
      direccion.text = textoDireccion;
    }
    setState(() {
      ocupado = true;
      mensaje = null;
    });
    try {
      final respuesta = await ApiService.confirmarPedido(
        id,
        textoDireccion,
        punto.latitude,
        punto.longitude,
        lineas,
      );
      if (mounted) {
        setState(() {
          pedido = respuesta;
          esError = false;
          mensaje = respuesta.mensaje;
        });
      }
    } on ErrorApi catch (error) {
      if (mounted) {
        setState(() {
          if (error.codigo == 409) limpiarAsignacion();

          esError = true;
          mensaje = error.mensaje;
        });
      }
    } catch (error) {
      mostrarError(error.toString());
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
    final confirmado = pedido;
    final categorias = <String>{};
    final filtrados = <Producto>[];
    for (final producto in productos) {
      final categoria = producto.categoria;
      if (categoria != null) categorias.add(categoria);
      if (producto.nombre.toLowerCase().contains(busqueda) &&
          (categoriaElegida == null || categoria == categoriaElegida)) {
        filtrados.add(producto);
      }
    }
    if (mounted && confirmado != null) await mostrarPedido(confirmado);
  }

  Future<void> mostrarPedido(PedidoConfirmado confirmado) async {
    final emitir = await showDialog<bool>(
      context: context,
      builder: (dialogo) => AlertDialog(
        title: const Text('Pedido confirmado'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Pedido #${confirmado.pedidoId}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Text('Sucursal: ${confirmado.sucursal}'),
            Text('Distancia: ${confirmado.distanciaKm.toStringAsFixed(2)} km'),
            Text('Total: \$ ${confirmado.total.toStringAsFixed(2)}'),
            Text('Instancia: ${confirmado.instancia}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogo, false),
            child: const Text('Cerrar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogo, true),
            child: const Text('Facturar'),
          ),
        ],
      ),
    );
    if (mounted && emitir == true) await facturar();
  }

  Future<void> mostrarFactura(int id, String aviso) async {
    final consulta = ApiService.obtenerPedido(id);
    await showDialog<void>(
      context: context,
      builder: (dialogo) => AlertDialog(
        title: const Text('Factura generada'),
        content: SizedBox(
          width: 560,
          child: FutureBuilder<Pedido>(
            future: consulta,
            builder: (_, respuesta) {
              if (respuesta.hasError) return Text(respuesta.error.toString());
              final detalle = respuesta.data;
              if (detalle == null) return const LinearProgressIndicator();
              return SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(aviso),
                    DetalleFactura(pedido: detalle),
                  ],
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogo),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  Future<void> facturar() async {
    final id = pedido?.pedidoId;
    if (ocupado || id == null) return;
    String? errorFacturacion;
    ResultadoFacturacion? emitida;
    setState(() {
      ocupado = true;
      mensaje = null;
    });
    try {
      final respuesta = await ApiService.facturarPedido(id);
      emitida = respuesta;
      if (mounted) {
        setState(() {
          resultado = respuesta;
          reintentar = respuesta.despacho == null;
          esError = false;
          mensaje = respuesta.mensaje;
        });
      }
    } on ErrorApi catch (error) {
      if (mounted) {
        setState(() {
          if (error.codigo == 502) {
            reintentar = true;
            errorFacturacion = error.mensaje;
          }
          esError = true;
          mensaje = error.mensaje;
        });
      }
    } catch (error) {
      mostrarError(error.toString());
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
    if (!mounted) return;
    final facturaEmitida = emitida;
    if (facturaEmitida != null) {
      await mostrarFactura(id, facturaEmitida.mensaje);
    } else if (errorFacturacion != null) {
      final repetir = await showDialog<bool>(
        context: context,
        builder: (dialogo) => AlertDialog(
          title: const Text('No se pudo facturar'),
          content: Text(errorFacturacion!),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogo, false),
              child: const Text('Cerrar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogo, true),
              child: const Text('Reintentar facturacion'),
            ),
          ],
        ),
      );
      if (mounted && repetir == true) await facturar();
    }
  }

  @override
  Widget build(BuildContext context) {
    final editable = !ocupado && pedido == null;
    final punto = destino;
    final previo = asignacion;
    final confirmado = pedido;
    final categorias = <String>{};
    final filtrados = <Producto>[];
    for (final producto in productos) {
      final categoria = producto.categoria;
      if (categoria != null) categorias.add(categoria);
      if (producto.nombre.toLowerCase().contains(busqueda) &&
          (categoriaElegida == null || categoria == categoriaElegida)) {
        filtrados.add(producto);
      }
    }
    final facturacion = resultado;
    final totalCarrito = lineas.fold<double>(
      0,
      (total, linea) => total + productoDe(linea).precio * linea.cantidad,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(ApiService.esAdmin ? 'Nuevo pedido' : 'Comprar'),
        actions: [
          if (productos.isEmpty && confirmado == null)
            IconButton(
              onPressed: ocupado ? null : cargar,
              icon: const Icon(Icons.refresh),
              tooltip: 'Recargar catalogos',
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const InstanciaPedidos(),
          if (ocupado) const LinearProgressIndicator(),
          if (confirmado == null) ...[
            if (ApiService.esAdmin)
              DropdownButton<int>(
                isExpanded: true,
                value: clienteId,
                hint: const Text('Seleccionar cliente'),
                items: [
                  for (final cliente in clientes)
                    DropdownMenuItem(
                      value: cliente.id,
                      child: Text(
                        cliente.nombres,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: editable
                    ? (valor) => setState(() => clienteId = valor)
                    : null,
              ),
            Text('Productos', style: Theme.of(context).textTheme.titleLarge),
            TextField(
              decoration: const InputDecoration(
                labelText: 'Buscar producto',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (texto) =>
                  setState(() => busqueda = texto.trim().toLowerCase()),
            ),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Todas'),
                  selected: categoriaElegida == null,
                  onSelected: (_) => setState(() => categoriaElegida = null),
                ),
                for (final categoria in categorias)
                  ChoiceChip(
                    label: Text(categoria),
                    selected: categoriaElegida == categoria,
                    onSelected: (elegida) => setState(() {
                      categoriaElegida = elegida ? categoria : null;
                    }),
                  ),
              ],
            ),
            if (productos.isNotEmpty && filtrados.isEmpty)
              const Text('No se encontraron productos'),
            for (final producto in filtrados)
              ListTile(
                title: Text(producto.nombre),
                subtitle: Text(
                  'Precio: \$ ${producto.precio.toStringAsFixed(2)}',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 80,
                      child: TextFormField(
                        key: ValueKey(producto.id),
                        initialValue: cantidades[producto.id] ?? '1',
                        enabled: editable,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Cantidad',
                        ),
                        onChanged: (texto) => cantidades[producto.id] = texto,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Agregar al carrito',
                      onPressed: editable
                          ? () => agregarProducto(producto.id)
                          : null,
                      icon: const Icon(Icons.add_shopping_cart),
                    ),
                  ],
                ),
              ),
          ],
          const Divider(),
          Text('Carrito', style: Theme.of(context).textTheme.titleLarge),
          if (lineas.isEmpty) const Text('El carrito está vacío'),
          for (final linea in lineas)
            ListTile(
              title: Text(productoDe(linea).nombre),
              subtitle: Text(
                'Cantidad: ${linea.cantidad} | Subtotal: \$ ${(productoDe(linea).precio * linea.cantidad).toStringAsFixed(2)}',
              ),
              trailing: IconButton(
                icon: const Icon(Icons.remove_circle_outline),
                tooltip: 'Quitar producto',
                onPressed: editable
                    ? () => setState(() {
                        lineas.remove(linea);
                        limpiarAsignacion();
                      })
                    : null,
              ),
            ),
          Text('Total estimado: \$ ${totalCarrito.toStringAsFixed(2)}'),
          const Divider(),
          TextField(
            controller: direccion,
            enabled: editable,
            maxLength: 200,
            decoration: const InputDecoration(
              labelText: 'Direccion de destino',
            ),
          ),
          if (editable) const Text('Toca el mapa para elegir el destino'),
          SizedBox(
            height: 380,
            child: MapaSucursales(
              sucursales: sucursales,
              destino: punto,
              sucursalId: confirmado?.sucursalId ?? previo?.sucursalId,
              alElegirDestino: editable
                  ? (valor) => setState(() {
                      destino = valor;
                      if (direccion.text.trim().isEmpty ||
                          direccion.text.startsWith('Ubicacion ')) {
                        direccion.text = textoCoordenadas(valor);
                      }
                      limpiarAsignacion();
                    })
                  : null,
            ),
          ),
          if (punto != null)
            Text(
              'Destino: ${punto.latitude.toStringAsFixed(6)}, ${punto.longitude.toStringAsFixed(6)}',
            ),
          if (confirmado == null) ...[
            OutlinedButton(
              onPressed: editable ? previsualizar : null,
              child: const Text('Calcular sucursal'),
            ),
            if (previo == null)
              for (final fila in distancias)
                ListTile(
                  selected: fila.id == previo?.sucursalId,
                  title: Text('${fila.nombre} - ${fila.ciudad}'),
                  subtitle: Text(
                    '${fila.distanciaKm.toStringAsFixed(2)} km | ${fila.tieneStock ? "Con stock" : "Sin stock suficiente"}',
                  ),
                ),
          ] else ...[
            OutlinedButton(
              onPressed: ocupado || facturacion != null
                  ? null
                  : () => mostrarPedido(confirmado),
              child: Text('Pedido #${confirmado.pedidoId}'),
            ),
            if (facturacion != null) ...[
              OutlinedButton(
                onPressed: ocupado
                    ? null
                    : () => mostrarFactura(
                        confirmado.pedidoId,
                        facturacion.mensaje,
                      ),
                child: Text('Ver factura ${facturacion.factura.numero}'),
              ),
            ],
            if (facturacion == null || reintentar)
              FilledButton(
                onPressed: ocupado ? null : facturar,
                child: Text(reintentar ? 'Reintentar facturacion' : 'Facturar'),
              ),
          ],
          if (mensaje != null)
            Text(
              mensaje!,
              style: TextStyle(color: esError ? Colors.red.shade800 : null),
            ),
        ],
      ),
    );
  }
}
