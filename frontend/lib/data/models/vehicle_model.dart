class Vehicle {
  final int id;
  final String brand;
  final String model;
  final int year;
  final String plate;
  final String fuelType;
  final String vehicleType;
  final DateTime? createdAt;

  Vehicle({
    required this.id,
    required this.brand,
    required this.model,
    required this.year,
    required this.plate,
    required this.fuelType,
    required this.vehicleType,
    this.createdAt,
  });

  factory Vehicle.fromJson(Map<String, dynamic> json) {
    return Vehicle(
      id: json['id'],
      brand: json['brand'],
      model: json['model'],
      year: json['year'],
      plate: json['plate'],
      fuelType: json['fuel_type'],
      vehicleType: json['vehicle_type'],
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'brand': brand,
      'model': model,
      'year': year,
      'plate': plate,
      'fuel_type': fuelType,
      'vehicle_type': vehicleType,
    };
  }

  String get displayName => '$brand $model ($year)';
}