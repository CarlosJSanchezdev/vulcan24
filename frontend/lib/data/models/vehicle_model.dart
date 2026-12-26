class Vehicle {
  final int id;
  final String brand;
  final String model;
  final int year;
  final String plate;
  final String fuelType;
  final String vehicleType;
  final int? engineCc;
  final String? tireType;
  final DateTime? createdAt;

  Vehicle({
    required this.id,
    required this.brand,
    required this.model,
    required this.year,
    required this.plate,
    required this.fuelType,
    required this.vehicleType,
    this.engineCc,
    this.tireType,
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
      engineCc: json['engine_cc'],
      tireType: json['tire_type'],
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
      'engine_cc': engineCc,
      'tire_type': tireType,
    };
  }

  String get displayName => '$brand $model ($year)';

  /// Etiqueta legible del tipo de llanta (los valores de la API son códigos).
  String? get tireTypeLabel => tireTypeLabels[tireType];

  static const tireTypeLabels = <String, String>{
    'neumatico': 'Con neumático',
    'sellomatic': 'Sellomática',
    'tubeless': 'Tubeless',
    'camara': 'Con cámara',
  };

  static const fuelLabels = <String, String>{
    'gasoline': 'Gasolina',
    'electric': 'Eléctrico',
    'hybrid': 'Híbrido',
  };

  String get fuelLabel => fuelLabels[fuelType] ?? fuelType;

  String get typeLabel => vehicleType == 'car' ? 'Auto' : 'Motocicleta';
}
/// Devuelve la moto principal del usuario: la marcada con `primaryVehicleId` si
/// sigue existiendo; si no, la primera registrada; `null` si no tiene ninguna.
Vehicle? primaryVehicleOf(List<Vehicle> vehicles, int? primaryVehicleId) {
  if (vehicles.isEmpty) return null;
  if (primaryVehicleId != null) {
    for (final v in vehicles) {
      if (v.id == primaryVehicleId) return v;
    }
  }
  return vehicles.first;
}
