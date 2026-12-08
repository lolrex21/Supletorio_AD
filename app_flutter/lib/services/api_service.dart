import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/categoria.dart';
import '../models/producto.dart';
import '../models/resumen_ventas.dart';
import '../models/sucursal.dart';
import '../models/cliente.dart';
import '../models/inventario.dart';
import '../models/asignacion.dart';
import '../models/despacho.dart';
import '../models/distancia_sucursal.dart';
import '../models/existencia_sucursal.dart';
import '../models/factura.dart';
import '../models/historial_pedido.dart';
import '../models/linea_pedido.dart';
import '../models/pedido.dart';
import '../models/pedido_confirmado.dart';
import '../models/resultado_facturacion.dart';
import '../models/salud.dart';
import '../models/perfil.dart';
import '../models/usuario.dart';

class ErrorApi implements Exception {
  final int codigo;
  final String mensaje;
  final List<DistanciaSucursal> sucursales;
  const ErrorApi(this.codigo, this.mensaje, {this.sucursales = const []});

  @override
  String toString() => mensaje;
}

class ApiService {
  static String? token, rol, nombre;
  static int? clienteId;
  static final instancia = ValueNotifier<String>('Sin respuesta');
  static VoidCallback? alExpirar;
  static bool get esAdmin => rol == 'admin';

  static void cerrarSesion() {
    token = null;
    rol = null;
    nombre = null;
    clienteId = null;
    instancia.value = 'Sin respuesta';
  }

  static Map<String, String> get _cabeceras => {
    'Content-Type': 'application/json',
    if (token != null) 'Authorization': 'Bearer $token',
  };

  static Future<Object?> _get(String ruta) =>
      _respuesta(http.get(Uri.parse('$baseUrl$ruta'), headers: _cabeceras));

  static Future<Object?> _post(String ruta, Map<String, dynamic> datos) =>
      _respuesta(
        http.post(
          Uri.parse('$baseUrl$ruta'),
          headers: _cabeceras,
          body: jsonEncode(datos),
        ),
        esLogin: ruta == '/api/auth/login',
      );

  static Future<Object?> _put(String ruta, Map<String, dynamic> datos) =>
      _respuesta(
        http.put(
          Uri.parse('$baseUrl$ruta'),
          headers: _cabeceras,
          body: jsonEncode(datos),
        ),
      );

  static Future<Object?> _delete(String ruta) =>
      _respuesta(http.delete(Uri.parse('$baseUrl$ruta'), headers: _cabeceras));

  static List<T> _lista<T>(
    Object? datos,
    T Function(Map<String, dynamic>) convertir,
  ) => (datos as List<dynamic>)
      .map((fila) => convertir(fila as Map<String, dynamic>))
      .toList();

  static Future<Object?> _respuesta(
    Future<http.Response> solicitud, {
    bool esLogin = false,
  }) async {
    final tokenEnviado = token;
    final http.Response respuesta;
    try {
      respuesta = await solicitud.timeout(const Duration(seconds: 10));
    } on TimeoutException {
      throw const ErrorApi(0, 'El servidor no respondio a tiempo');
    } on http.ClientException {
      throw const ErrorApi(0, 'No se pudo conectar con el servidor');
    }

    Object? datos;
    try {
      datos = jsonDecode(utf8.decode(respuesta.bodyBytes));
    } on FormatException {
      datos = null;
    }
    final codigo = respuesta.statusCode;
    final cabecera = respuesta.headers['x-instancia'];
    if (tokenEnviado == token) {
      if (cabecera != null) {
        instancia.value = cabecera;
      } else if (datos is Map<String, dynamic> &&
          datos['instancia'] is String) {
        instancia.value = datos['instancia'] as String;
      } else if (datos is List && datos.isNotEmpty) {
        final fila = datos.first;
        if (fila is Map<String, dynamic> && fila['instancia'] is String) {
          instancia.value = fila['instancia'] as String;
        }
      }
    }
    if (codigo >= 200 && codigo < 300) return datos;
    if (codigo == 401 && !esLogin) {
      if (tokenEnviado != null && tokenEnviado == token) {
        cerrarSesion();
        alExpirar?.call();
      }
      throw const ErrorApi(401, 'Sesion expirada');
    }
    var mensaje = 'Error del servidor ($codigo)';
    var sucursales = <DistanciaSucursal>[];
    if (datos is Map<String, dynamic>) {
      mensaje = datos['mensaje'] as String? ?? mensaje;
      if (codigo == 409 && datos['sucursales'] is List) {
        sucursales = _lista(datos['sucursales'], DistanciaSucursal.fromJson);
      }
    }
    if (codigo == 503) mensaje = '$mensaje Puede consultar Historial.';
    throw ErrorApi(codigo, mensaje, sucursales: sucursales);
  }

  static Future<void> iniciarSesion(String correo, String clave) async {
    final datos = await _post('/api/auth/login', {
      'correo': correo,
      'password': clave,
    }) as Map<String, dynamic>;
    _guardarSesion(datos);
  }

  static void _guardarSesion(Map<String, dynamic> datos) {
    token = datos['token'] as String;
    nombre = datos['nombre'] as String;
    rol = datos['rol'] as String;
    clienteId = datos['cliente_id'] as int?;
  }

  static Future<void> registrar(
    String cedula,
    String nombres,
    String correo,
    String telefono,
    String clave,
  ) async {
    final datos = await _post('/api/auth/registro', {
      'cedula': cedula,
      'nombres': nombres,
      'correo': correo,
      'telefono': telefono,
      'password': clave,
    }) as Map<String, dynamic>;
    _guardarSesion(datos);
  }

  static Future<Perfil> obtenerPerfil() async =>
      Perfil.fromJson(await _get('/api/auth/perfil') as Map<String, dynamic>);

  static Future<void> editarPerfil(
    String nuevoNombre, {
    String? telefono,
  }) async {
    final tokenActual = token;
    await _put('/api/auth/perfil', {
      if (esAdmin) 'nombre': nuevoNombre else 'nombres': nuevoNombre,
      if (!esAdmin) 'telefono': telefono,
    });
    if (token == tokenActual) nombre = nuevoNombre;
  }

  static Future<void> cambiarPassword(String actual, String nueva) async {
    await _put('/api/auth/password', {'actual': actual, 'nueva': nueva});
  }

  static Future<List<Usuario>> obtenerUsuarios() async =>
      _lista(await _get('/api/usuarios'), Usuario.fromJson);

  static Future<void> crearUsuario(
    String nombre,
    String correo,
    String clave,
    String rol,
    int? cliente,
  ) async {
    await _post('/api/usuarios', {
      'nombre': nombre,
      'correo': correo,
      'password': clave,
      'rol': rol,
      'cliente_id': cliente,
    });
  }

  static Future<void> editarUsuario(
    int id,
    String nombre,
    String rol,
    bool estado,
    int? cliente,
  ) async {
    await _put('/api/usuarios/$id', {
      'nombre': nombre,
      'rol': rol,
      'estado': estado,
      'cliente_id': cliente,
    });
  }

  static Future<void> resetearPassword(int id, String nueva) async {
    await _put('/api/usuarios/$id/password', {'nueva': nueva});
  }

  static Future<void> desactivarUsuario(int id) async {
    await _delete('/api/usuarios/$id');
  }

  static Future<Salud> obtenerSalud() async =>
      Salud.fromJson(await _get('/api/health') as Map<String, dynamic>);

  static Future<List<Categoria>> obtenerCategorias() async =>
      _lista(await _get('/api/categorias'), Categoria.fromJson);

  static Future<Categoria> crearCategoria(Categoria datos) async =>
      Categoria.fromJson(
        await _post('/api/categorias', datos.toJson()) as Map<String, dynamic>,
      );

  static Future<Categoria> editarCategoria(int id, Categoria datos) async =>
      Categoria.fromJson(
        await _put('/api/categorias/$id', datos.toJson())
            as Map<String, dynamic>,
      );

  static Future<void> desactivarCategoria(int id) async {
    await _delete('/api/categorias/$id');
  }

  static Future<List<Producto>> obtenerProductos() async =>
      _lista(await _get('/api/productos'), Producto.fromJson);

  static Future<Producto> crearProducto(Producto datos) async =>
      Producto.fromJson(
        await _post('/api/productos', datos.toJson()) as Map<String, dynamic>,
      );

  static Future<Producto> editarProducto(int id, Producto datos) async =>
      Producto.fromJson(
        await _put('/api/productos/$id', datos.toJson())
            as Map<String, dynamic>,
      );

  static Future<void> desactivarProducto(int id) async {
    await _delete('/api/productos/$id');
  }

  static Future<List<Sucursal>> obtenerSucursales() async =>
      _lista(await _get('/api/sucursales'), Sucursal.fromJson);

  static Future<Sucursal> crearSucursal(Sucursal datos) async =>
      Sucursal.fromJson(
        await _post('/api/sucursales', datos.toJson()) as Map<String, dynamic>,
      );

  static Future<Sucursal> editarSucursal(int id, Sucursal datos) async =>
      Sucursal.fromJson(
        await _put('/api/sucursales/$id', datos.toJson())
            as Map<String, dynamic>,
      );

  static Future<void> desactivarSucursal(int id) async {
    await _delete('/api/sucursales/$id');
  }

  static Future<List<Cliente>> obtenerClientes() async =>
      _lista(await _get('/api/clientes'), Cliente.fromJson);

  static Future<Cliente> crearCliente(Cliente datos) async => Cliente.fromJson(
    await _post('/api/clientes', datos.toJson()) as Map<String, dynamic>,
  );

  static Future<Cliente> editarCliente(int id, Cliente datos) async =>
      Cliente.fromJson(
        await _put('/api/clientes/$id', datos.toJson()) as Map<String, dynamic>,
      );

  static Future<void> desactivarCliente(int id) async {
    await _delete('/api/clientes/$id');
  }

  static Future<List<Inventario>> obtenerInventarios() async =>
      _lista(await _get('/api/inventarios'), Inventario.fromJson);

  static Future<Inventario> crearInventario(Inventario datos) async =>
      Inventario.fromJson(
        await _post('/api/inventarios', datos.toJson()) as Map<String, dynamic>,
      );

  static Future<Inventario> editarInventario(int id, int stock) async =>
      Inventario.fromJson(
        await _put('/api/inventarios/$id', {'stock': stock})
            as Map<String, dynamic>,
      );

  static Future<void> eliminarInventario(int id) async {
    await _delete('/api/inventarios/$id');
  }

  static Future<List<ExistenciaSucursal>> obtenerInventarioSucursal(
    int id,
  ) async => _lista(
    await _get('/api/sucursales/$id/inventario'),
    ExistenciaSucursal.fromJson,
  );

  static Future<Asignacion> asignarSucursal(
    double latitud,
    double longitud,
    List<LineaPedido> productos,
  ) async => Asignacion.fromJson(
    await _post('/api/logistica/asignar', {
      'latitud': latitud,
      'longitud': longitud,
      'productos': productos.map((producto) => producto.toJson()).toList(),
    }) as Map<String, dynamic>,
  );

  static Future<PedidoConfirmado> confirmarPedido(
    int clienteId,
    String direccion,
    double latitud,
    double longitud,
    List<LineaPedido> productos,
  ) async => PedidoConfirmado.fromJson(
    await _post('/api/pedidos', {
      'cliente_id': clienteId,
      'direccion': direccion,
      'latitud': latitud,
      'longitud': longitud,
      'productos': productos.map((producto) => producto.toJson()).toList(),
    }) as Map<String, dynamic>,
  );

  static Future<ResultadoFacturacion> facturarPedido(int id) async =>
      ResultadoFacturacion.fromJson(
        await _post('/api/pedidos/$id/facturar', {}) as Map<String, dynamic>,
      );

  static Future<List<Pedido>> obtenerPedidos() async =>
      _lista(await _get('/api/pedidos'), Pedido.fromJson);

  static Future<Pedido> obtenerPedido(int id) async =>
      Pedido.fromJson(await _get('/api/pedidos/$id') as Map<String, dynamic>);

  static Future<List<Factura>> obtenerFacturas() async =>
      _lista(await _get('/api/facturas'), Factura.fromJson);

  static Future<Factura> obtenerFactura(int id) async =>
      Factura.fromJson(await _get('/api/facturas/$id') as Map<String, dynamic>);

  static Future<List<Inventario>> obtenerStockBajo(int umbral) async => _lista(
    await _get('/api/inventarios/stock-bajo?umbral=$umbral'),
    Inventario.fromJson,
  );

  static Future<ResumenVentas> obtenerResumenVentas() async =>
      ResumenVentas.fromJson(
        await _get('/api/reportes/resumen') as Map<String, dynamic>,
      );

  static Future<Despacho> avanzarEstadoDespacho(int id, String estado) async =>
      Despacho.fromJson(
        await _put('/api/despachos/$id/estado', {'estado': estado})
            as Map<String, dynamic>,
      );

  static Future<List<Despacho>> obtenerDespachos() async =>
      _lista(await _get('/api/despachos'), Despacho.fromJson);

  static Future<Despacho> obtenerDespacho(int id) async => Despacho.fromJson(
    await _get('/api/despachos/$id') as Map<String, dynamic>,
  );

  static Future<List<HistorialPedido>> obtenerHistorial() async =>
      _lista(await _get('/api/historial'), HistorialPedido.fromJson);
}
