import 'user_model.dart';

class Technician {
  final int id;
  final int userId;
  final String? specialty;
  final bool availability;
  final double? latitude;
  final double? longitude;
  final double rating;
  final User? user;
  final DateTime? createdAt;

  Technician({
    required this.id,
    required this.userId,
    this.specialty,
    required this.availability,
    this.latitude,
    this.longitude,
    required this.rating,
    this.user,
    this.createdAt,
  });

  factory Technician.fromJson(Map<String, dynamic> json) {
    return Technician(
      id: json['id'],
      userId: json['user_id'],
      specialty: json['specialty'],
      availability: json['availability'] ?? true,
      latitude: json['latitude'] != null
          ? double.parse(json['latitude'].toString())
          : null,
      longitude: json['longitude'] != null
          ? double.parse(json['longitude'].toString())
          : null,
      rating: double.parse((json['rating'] ?? 0).toString()),
      user: json['user'] != null ? User.fromJson(json['user']) : null,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : null,
    );
  }
}