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
  final String? logoUrl;
  final List<String> galeria;

  /// Horario de atención por día (ver [HorarioTaller]).
  final HorarioTaller horario;

  /// Días mínimos de anticipación para pedir una prenda (0 = desde hoy).
  final int diasAnticipacion;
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
    this.logoUrl,
    this.galeria = const [],
    this.horario = const HorarioTaller(),
    this.diasAnticipacion = 0,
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
      logoUrl: json['logo_url'] as String?,
      galeria: List<String>.from(json['galeria'] as List? ?? const []),
      horario: HorarioTaller.fromJson(json['horario']),
      diasAnticipacion: (json['dias_anticipacion'] as num?)?.toInt() ?? 0,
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
      logoUrl: logoUrl,
      galeria: galeria ?? this.galeria,
      horario: horario,
      diasAnticipacion: diasAnticipacion,
      createdAt: createdAt,
    );
  }
}

/// Franja de atención de un día ("08:00" a "18:00").
class FranjaHorario {
  final String abre;
  final String cierra;

  const FranjaHorario(this.abre, this.cierra);

  Map<String, String> toJson() => {'abre': abre, 'cierra': cierra};

  static int _minutos(String hora) {
    final partes = hora.split(':');
    return int.parse(partes[0]) * 60 + int.parse(partes[1]);
  }

  bool contiene(DateTime momento) {
    final ahora = momento.hour * 60 + momento.minute;
    return ahora >= _minutos(abre) && ahora < _minutos(cierra);
  }
}

/// Horario semanal del taller (columna talleres.horario).
/// Un día sin franja está cerrado.
class HorarioTaller {
  /// Claves en orden de lunes a domingo.
  static const dias = ['lun', 'mar', 'mie', 'jue', 'vie', 'sab', 'dom'];
  static const nombres = [
    'Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo',
  ];

  final Map<String, FranjaHorario> franjas;

  const HorarioTaller([this.franjas = const {}]);

  factory HorarioTaller.fromJson(Object? json) {
    if (json is! Map) return const HorarioTaller();
    final franjas = <String, FranjaHorario>{};
    for (final dia in dias) {
      final valor = json[dia];
      if (valor is Map && valor['abre'] is String && valor['cierra'] is String) {
        franjas[dia] = FranjaHorario(valor['abre'] as String, valor['cierra'] as String);
      }
    }
    return HorarioTaller(franjas);
  }

  Map<String, dynamic> toJson() => {
        for (final dia in dias) dia: franjas[dia]?.toJson(),
      };

  bool get configurado => franjas.isNotEmpty;

  /// Franja del día de [fecha] (lunes = 1), o null si cierra ese día.
  FranjaHorario? delDia(DateTime fecha) => franjas[dias[fecha.weekday - 1]];

  bool abiertoEn(DateTime momento) => delDia(momento)?.contiene(momento) ?? false;
}
