class ResumenVentas {
  final double totalVentas;
  final int pedidos;
  final int pendientes;
  final List<VentasSucursal> sucursales;
  final List<VentasProducto> productos;

  ResumenVentas.fromJson(Map<String, dynamic> json)
    : totalVentas = (json['total_ventas'] as num).toDouble(),
      pedidos = json['pedidos'] as int,
      pendientes = json['pedidos_pendientes'] as int,
      sucursales = (json['por_sucursal'] as List)
          .cast<Map<String, dynamic>>()
          .map(VentasSucursal.fromJson)
          .toList(),
      productos = (json['top_productos'] as List)
          .cast<Map<String, dynamic>>()
          .map(VentasProducto.fromJson)
          .toList();
}

class VentasSucursal {
  final String sucursal;
  final int pedidos;
  final double total;

  VentasSucursal.fromJson(Map<String, dynamic> json)
    : sucursal = json['sucursal'] as String,
      pedidos = json['pedidos'] as int,
      total = (json['total'] as num).toDouble();
}

class VentasProducto {
  final String producto;
  final int unidades;
  final double total;

  VentasProducto.fromJson(Map<String, dynamic> json)
    : producto = json['producto'] as String,
      unidades = json['unidades'] as int,
      total = (json['total'] as num).toDouble();
}
