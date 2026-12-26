class User {
  final int id;
  final String name;
  final String email;
  final String? phone;
  final String role;
  final String? photo;
  final String? address;
  final String? document;
  final int? technicianId;
  final bool? technicianAvailability;
  final int? primaryVehicleId;
  final DateTime? createdAt;

  User({
    required this.id,
    required this.name,
    required this.email,
    this.phone,
    required this.role,
    this.photo,
    this.address,
    this.document,
    this.technicianId,
    this.technicianAvailability,
    this.primaryVehicleId,
    this.createdAt,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'],
      name: json['name'],
      email: json['email'],
      phone: json['phone'],
      role: json['role'],
      photo: json['photo'],
      address: json['address'],
      document: json['document'],
      technicianId: json['technician'] != null ? json['technician']['id'] : null,
      technicianAvailability: json['technician'] != null
          ? json['technician']['availability'] ?? false
          : null,
      primaryVehicleId: json['primary_vehicle_id'],
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'phone': phone,
      'role': role,
      'photo': photo,
      'address': address,
      'document': document,
    };
  }

  bool get isClient => role == 'client';
  bool get isTechnician => role == 'technician';
  bool get isServiceCenter => role == 'service_center';
  bool get isAdmin => role == 'admin';
}