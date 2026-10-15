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
}

class Usuario {
  final String id;
  final String email;
  final String fullName;
  final String? phone;
  final String? city;
  final DateTime createdAt;

  const Usuario({
    required this.id,
    required this.email,
    required this.fullName,
    this.phone,
    this.city,
    required this.createdAt,
  });

  /// Creates a [Usuario] from a Supabase JSON row.
  factory Usuario.fromJson(Map<String, dynamic> json) {
    return Usuario(
      id: json['id'] as String,
      email: json['email'] as String,
      fullName: json['full_name'] as String? ?? '',
      phone: json['phone'] as String?,
      city: json['city'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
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
