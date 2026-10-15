class Taller {
  final String id;
  final String? ownerId;
  final String name;
  final String? specialty;
  final String? address;
  final String? phone;
  final int? yearsExperience;
  final DateTime createdAt;

  const Taller({
    required this.id,
    this.ownerId,
    required this.name,
    this.specialty,
    this.address,
    this.phone,
    this.yearsExperience,
    required this.createdAt,
  });

  /// Creates a [Taller] from a Supabase JSON row.
  factory Taller.fromJson(Map<String, dynamic> json) {
    return Taller(
      id: json['id'] as String,
      ownerId: json['owner_id'] as String?,
      name: json['name'] as String,
      specialty: json['specialty'] as String?,
      address: json['address'] as String?,
      phone: json['phone'] as String?,
      yearsExperience: json['years_experience'] as int?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  // mapeo del json
  Map<String, dynamic> toInsertJson() {
    return {
      'owner_id': ownerId,
      'name': name,
      'specialty': specialty,
      'address': address,
      'phone': phone,
      'years_experience': yearsExperience,
    };
  }
}
