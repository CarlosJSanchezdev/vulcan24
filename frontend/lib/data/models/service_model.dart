class Service {
  final int id;
  final String name;
  final String? description;
  final double basePrice;
  final int durationMinutes;
  final bool isActive;
  final DateTime? createdAt;

  Service({
    required this.id,
    required this.name,
    this.description,
    required this.basePrice,
    required this.durationMinutes,
    required this.isActive,
    this.createdAt,
  });

  factory Service.fromJson(Map<String, dynamic> json) {
    return Service(
      id: json['id'],
      name: json['name'],
      description: json['description'],
      basePrice: double.parse(json['base_price'].toString()),
      durationMinutes: json['duration_minutes'] ?? 30,
      isActive: json['is_active'] ?? true,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'description': description,
      'base_price': basePrice,
      'duration_minutes': durationMinutes,
      'is_active': isActive,
    };
  }
}