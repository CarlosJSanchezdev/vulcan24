/// Contacto de emergencia para Moto SOS (F6).
class EmergencyContact {
  final int id;
  final String name;
  final String phone;
  final String? relationship;

  EmergencyContact({
    required this.id,
    required this.name,
    required this.phone,
    this.relationship,
  });

  factory EmergencyContact.fromJson(Map<String, dynamic> json) {
    return EmergencyContact(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      phone: json['phone'] ?? '',
      relationship: json['relationship'],
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'phone': phone,
        'relationship': relationship,
      };
}
