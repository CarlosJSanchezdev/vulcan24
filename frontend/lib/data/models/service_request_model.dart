import 'package:equatable/equatable.dart';
import 'vehicle_model.dart';
import 'service_model.dart';
import 'technician_model.dart';
import 'user_model.dart';
import 'payment_model.dart';
import 'evidence_model.dart';

class ServiceRequest extends Equatable {
  final int id;
  final int userId;
  final int vehicleId;
  final int serviceId;
  final int? technicianId;
  final double latitude;
  final double longitude;
  final String status;
  final String? notes;
  final double? totalPrice;
  final DateTime? scheduledAt;
  final DateTime? finishedAt;
  final DateTime? createdAt;
  final Vehicle? vehicle;
  final Service? service;
  final Technician? technician;
  final User? user;
  final Payment? payment;

  /// Evidencias antes/después. Solo vienen en el detalle (`GET /requests/{id}`),
  /// no en el listado, para no cargar base64 de imágenes en cada lista.
  final List<Evidence> evidences;

  const ServiceRequest({
    required this.id,
    required this.userId,
    required this.vehicleId,
    required this.serviceId,
    this.technicianId,
    required this.latitude,
    required this.longitude,
    required this.status,
    this.notes,
    this.totalPrice,
    this.scheduledAt,
    this.finishedAt,
    this.createdAt,
    this.vehicle,
    this.service,
    this.technician,
    this.user,
    this.payment,
    this.evidences = const [],
  });

  factory ServiceRequest.fromJson(Map<String, dynamic> json) {
    return ServiceRequest(
      id: json['id'],
      userId: json['user_id'],
      vehicleId: json['vehicle_id'],
      serviceId: json['service_id'],
      technicianId: json['technician_id'],
      latitude: double.parse(json['latitude'].toString()),
      longitude: double.parse(json['longitude'].toString()),
      status: json['status'],
      notes: json['notes'],
      totalPrice: json['total_price'] != null
          ? double.parse(json['total_price'].toString())
          : null,
      scheduledAt: json['scheduled_at'] != null
          ? DateTime.parse(json['scheduled_at'])
          : null,
      finishedAt: json['finished_at'] != null
          ? DateTime.parse(json['finished_at'])
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : null,
      vehicle: json['vehicle'] != null
          ? Vehicle.fromJson(json['vehicle'])
          : null,
      service: json['service'] != null
          ? Service.fromJson(json['service'])
          : null,
      technician: json['technician'] != null
          ? Technician.fromJson(json['technician'])
          : null,
      user: json['user'] != null ? User.fromJson(json['user']) : null,
      payment: json['payment'] != null ? Payment.fromJson(json['payment']) : null,
      evidences: (json['evidences'] as List<dynamic>? ?? const [])
          .map((e) => Evidence.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'vehicle_id': vehicleId,
      'service_id': serviceId,
      'latitude': latitude,
      'longitude': longitude,
      'notes': notes,
      'scheduled_at': scheduledAt?.toIso8601String(),
    };
  }

  static const String statusPending = 'pending';
  static const String statusAssigned = 'assigned';
  static const String statusOnWay = 'on_way';
  static const String statusOnSite = 'on_site';
  static const String statusInProgress = 'in_progress';
  static const String statusFinished = 'finished';
  static const String statusCancelled = 'cancelled';

  String get statusDisplayName {
    switch (status) {
      case statusPending:
        return 'Pendiente';
      case statusAssigned:
        return 'Asignado';
      case statusOnWay:
        return 'En camino';
      case statusOnSite:
        return 'En sitio';
      case statusInProgress:
        return 'En proceso';
      case statusFinished:
        return 'Finalizado';
      case statusCancelled:
        return 'Cancelado';
      default:
        return status;
    }
  }

  @override
  List<Object?> get props => [
        id,
        userId,
        vehicleId,
        serviceId,
        technicianId,
        latitude,
        longitude,
        status,
        notes,
        totalPrice,
        scheduledAt,
        finishedAt,
        createdAt,
        evidences.length,
      ];
}