class Salud {
  final String estado;
  final String host;
  final String baseDatos;
  final String instancia;
  const Salud({
    required this.estado,
    required this.host,
    required this.baseDatos,
    required this.instancia,
  });

  factory Salud.fromJson(Map<String, dynamic> json) => Salud(
    estado: json['estado'] as String,
    host: json['host'] as String,
    baseDatos: json['base_datos'] as String,
    instancia: json['instancia'] as String,
  );
}
