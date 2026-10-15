import 'usuario.dart';

class TallerMember {
  final String id;
  final String tallerId;
  final String userId;
  final AppRole role;
  final DateTime createdAt;

  const TallerMember({
    required this.id,
    required this.tallerId,
    required this.userId,
    required this.role,
    required this.createdAt,
  });

  /// Creates a [TallerMember] from a Supabase JSON row.
  factory TallerMember.fromJson(Map<String, dynamic> json) {
    return TallerMember(
      id: json['id'] as String,
      tallerId: json['taller_id'] as String,
      userId: json['user_id'] as String,
      role: AppRole.fromString(json['role'] as String),
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}
