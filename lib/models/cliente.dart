/// Cliente de un taller (tabla clientes).
class Cliente {
  final String id;
  final String tallerId;

  /// Cuenta de la app enlazada (mismo correo confirmado), si existe.
  final String? perfilId;
  final String nombreCompleto;
  final String? email;
  final String? telefono;

  /// Nombre del taller, cuando la consulta lo incluye (vista del cliente).
  final String? tallerNombre;

  const Cliente({
    required this.id,
    required this.tallerId,
    this.perfilId,
    required this.nombreCompleto,
    this.email,
    this.telefono,
    this.tallerNombre,
  });

  /// Creates a [Cliente] from a Supabase JSON row (con `talleres`
  /// embebido opcionalmente).
  factory Cliente.fromJson(Map<String, dynamic> json) {
    final taller = json['talleres'] as Map<String, dynamic>?;
    return Cliente(
      id: json['id'] as String,
      tallerId: json['taller_id'] as String,
      perfilId: json['perfil_id'] as String?,
      nombreCompleto: json['nombre_completo'] as String,
      email: json['email'] as String?,
      telefono: json['telefono'] as String?,
      tallerNombre: taller?['name'] as String?,
    );
  }

  bool get tieneCuenta => perfilId != null;

  /// Iniciales para avatares: "Carla Mendoza" -> "CM".
  String get iniciales {
    final partes = nombreCompleto.trim().split(RegExp(r'\s+'));
    return partes.take(2).map((p) => p[0].toUpperCase()).join();
  }
}
