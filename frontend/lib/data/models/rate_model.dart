class Rate {
  final int id;
  final int serviceId;
  final String? serviceName;
  final double basePrice;
  final double perKmPrice;
  final double perHourPrice;
  final double nightSurchargePct;
  final double weekendSurchargePct;
  final bool active;
  final DateTime? effectiveFrom;

  Rate({
    required this.id,
    required this.serviceId,
    this.serviceName,
    required this.basePrice,
    required this.perKmPrice,
    required this.perHourPrice,
    required this.nightSurchargePct,
    required this.weekendSurchargePct,
    required this.active,
    this.effectiveFrom,
  });

  factory Rate.fromJson(Map<String, dynamic> json) {
    return Rate(
      id: json['id'],
      serviceId: json['service_id'],
      serviceName: json['service']?['name'],
      basePrice: double.parse(json['base_price'].toString()),
      perKmPrice: double.parse((json['per_km_price'] ?? 0).toString()),
      perHourPrice: double.parse((json['per_hour_price'] ?? 0).toString()),
      nightSurchargePct: double.parse((json['night_surcharge_pct'] ?? 0).toString()),
      weekendSurchargePct: double.parse((json['weekend_surcharge_pct'] ?? 0).toString()),
      active: json['active'] ?? true,
      effectiveFrom: json['effective_from'] != null
          ? DateTime.parse(json['effective_from'])
          : null,
    );
  }
}
