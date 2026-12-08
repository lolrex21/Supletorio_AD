class Cliente {
  final int id;
  final String cedula;
  final String nombres;
  final String correo;
  final String? telefono;
  final bool estado;
  const Cliente({
    required this.id,
    required this.cedula,
    required this.nombres,
    required this.correo,
    this.telefono,
    required this.estado,
  });

  factory Cliente.fromJson(Map<String, dynamic> json) => Cliente(
    id: json['id'] as int,
    cedula: json['cedula'] as String,
    nombres: json['nombres'] as String,
    correo: json['correo'] as String,
    telefono: json['telefono'] as String?,
    estado: json['estado'] as bool,
  );
  Map<String, dynamic> toJson() => {
    'cedula': cedula,
    'nombres': nombres,
    'correo': correo,
    'telefono': telefono,
    'estado': estado,
  };
}
