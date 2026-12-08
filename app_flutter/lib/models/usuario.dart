class Usuario {
  final int id;
  final String nombre, correo, rol;
  final bool estado;
  final int? clienteId;
  final String? cliente;

  const Usuario(
    this.id,
    this.nombre,
    this.correo,
    this.rol,
    this.estado,
    this.clienteId,
    this.cliente,
  );

  factory Usuario.fromJson(Map<String, dynamic> json) => Usuario(
    json['id'] as int,
    json['nombre'] as String,
    json['correo'] as String,
    json['rol'] as String,
    json['estado'] as bool,
    json['cliente_id'] as int?,
    json['cliente'] as String?,
  );
}
