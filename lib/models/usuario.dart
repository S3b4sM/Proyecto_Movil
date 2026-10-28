enum AppRole {
  admin,
  receptionist,
  tailor,
  client;

  /// Creates an [AppRole] from its database string representation.
  static AppRole fromString(String value) {
    return AppRole.values.firstWhere(
      (role) => role.name == value,
      orElse: () => AppRole.client,
    );
  }

  /// Nombre para mostrar en la interfaz.
  String get etiqueta => switch (this) {
        AppRole.admin => 'Administrador',
        AppRole.receptionist => 'Recepción',
        AppRole.tailor => 'Sastre',
        AppRole.client => 'Cliente',
      };
}

class Usuario {
  final String id;
  final String email;
  final String fullName;
  final String? phone;
  final String? city;
  final String? avatarUrl;
  final String? portadaUrl;
  final DateTime createdAt;

  const Usuario({
    required this.id,
    required this.email,
    required this.fullName,
    this.phone,
    this.city,
    this.avatarUrl,
    this.portadaUrl,
    required this.createdAt,
  });

  /// Creates a [Usuario] from a Supabase JSON row.
  factory Usuario.fromJson(Map<String, dynamic> json) {
    return Usuario(
      id: json['id'] as String,
      email: json['email'] as String? ?? '',
      fullName: json['full_name'] as String? ?? '',
      phone: json['phone'] as String?,
      city: json['city'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      portadaUrl: json['portada_url'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  /// Iniciales para avatares: "Ana María López" -> "AM".
  String get iniciales {
    final partes =
        fullName.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    if (partes.isEmpty) return email.isEmpty ? '?' : email[0].toUpperCase();
    return partes.take(2).map((p) => p[0].toUpperCase()).join();
  }

  /// mapeo de usuarios
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      'full_name': fullName,
      'phone': phone,
      'city': city,
    };
  }

  /// devuelve metadatos del auth a supabase
  Map<String, dynamic> toSignUpMetadata() {
    return {
      'full_name': fullName,
      if (phone != null) 'phone': phone,
      if (city != null) 'city': city,
    };
  }
}
