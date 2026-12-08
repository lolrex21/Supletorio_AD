class Perfil {
  final int id;
  final String nombre, correo, rol;
  final String? cedula, nombres, telefono;

  const Perfil(
    this.id,
    this.nombre,
    this.correo,
    this.rol,
    this.cedula,
    this.nombres,
    this.telefono,
  );

  factory Perfil.fromJson(Map<String, dynamic> json) {
    final cliente = json['cliente'] as Map<String, dynamic>?;
    return Perfil(
      json['id'] as int,
      json['nombre'] as String,
      json['correo'] as String,
      json['rol'] as String,
      cliente?['cedula'] as String?,
      cliente?['nombres'] as String?,
      cliente?['telefono'] as String?,
    );
  }
}
