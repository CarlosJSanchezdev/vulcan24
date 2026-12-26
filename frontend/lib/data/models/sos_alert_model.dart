/// Alerta Moto SOS (F6). Solo puede haber una activa por usuario.
class SosAlert {
  final int id;
  final int? vehicleId;
  final double latitude;
  final double longitude;
  final String? message;
  final String status;
  final DateTime? createdAt;
  final DateTime? resolvedAt;

  SosAlert({
    required this.id,
    this.vehicleId,
    required this.latitude,
    required this.longitude,
    this.message,
    required this.status,
    this.createdAt,
    this.resolvedAt,
  });

  bool get isActive => status == 'active';

  factory SosAlert.fromJson(Map<String, dynamic> json) {
    return SosAlert(
      id: json['id'] ?? 0,
      vehicleId: json['vehicle_id'],
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      message: json['message'],
      status: json['status'] ?? 'active',
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'])
          : null,
      resolvedAt: json['resolved_at'] != null
          ? DateTime.tryParse(json['resolved_at'])
          : null,
    );
  }
}
