class Taller {
  final String id;
  final String ownerId;
  final String name;
  final String? specialty;
  final String? description;
  final String? address;
  final String? phone;
  final int yearsExperience;
  final double? latitude;
  final double? longitude;
  final String? bannerUrl;
  final List<String> galeria;
  final DateTime createdAt;

  const Taller({
    required this.id,
    required this.ownerId,
    required this.name,
    this.specialty,
    this.description,
    this.address,
    this.phone,
    this.yearsExperience = 0,
    this.latitude,
    this.longitude,
    this.bannerUrl,
    this.galeria = const [],
    required this.createdAt,
  });

  /// Creates a [Taller] from a Supabase JSON row.
  factory Taller.fromJson(Map<String, dynamic> json) {
    return Taller(
      id: json['id'] as String,
      ownerId: json['owner_id'] as String,
      name: json['name'] as String,
      specialty: json['specialty'] as String?,
      description: json['description'] as String?,
      address: json['address'] as String?,
      phone: json['phone'] as String?,
      yearsExperience: json['years_experience'] as int? ?? 0,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      bannerUrl: json['banner_url'] as String?,
      galeria: List<String>.from(json['galeria'] as List? ?? const []),
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Taller copyWith({List<String>? galeria, String? bannerUrl}) {
    return Taller(
      id: id,
      ownerId: ownerId,
      name: name,
      specialty: specialty,
      description: description,
      address: address,
      phone: phone,
      yearsExperience: yearsExperience,
      latitude: latitude,
      longitude: longitude,
      bannerUrl: bannerUrl ?? this.bannerUrl,
      galeria: galeria ?? this.galeria,
      createdAt: createdAt,
    );
  }
}
