import 'package:flutter/material.dart';

/// Icono de un servicio por su nombre (D5: tiles oscuros con icono, sin fotos).
IconData serviceIcon(String? name) {
  final n = (name ?? '').toLowerCase();
  if (n.contains('pinch') || n.contains('llanta') || n.contains('neumá')) {
    return Icons.tire_repair_rounded;
  }
  if (n.contains('bater') || n.contains('corriente') || n.contains('eléct')) {
    return Icons.battery_charging_full_rounded;
  }
  if (n.contains('grúa') || n.contains('grua') || n.contains('traslado') || n.contains('plataforma')) {
    return Icons.local_shipping_rounded;
  }
  if (n.contains('cadena') || n.contains('freno') || n.contains('guaya') || n.contains('arrastre')) {
    return Icons.settings_rounded;
  }
  if (n.contains('diagnóstico') || n.contains('diagnostico')) {
    return Icons.manage_search_rounded;
  }
  if (n.contains('mantenimiento') ||
      n.contains('mecánica') ||
      n.contains('mecanica') ||
      n.contains('ligera')) {
    return Icons.handyman_rounded;
  }
  return Icons.build_rounded;
}

/// Categoría corta de un servicio (para chips de filtro del técnico, como en el
/// diseño: "Pinchazos", "Batería", "Grúa moto").
String serviceShortName(String? name) {
  final n = (name ?? '').toLowerCase();
  if (n.contains('pinch')) return 'Pinchazos';
  if (n.contains('llanta') || n.contains('neumá')) return 'Llantas';
  if (n.contains('bater') || n.contains('corriente') || n.contains('carga')) {
    return 'Batería';
  }
  if (n.contains('grúa') || n.contains('grua') || n.contains('traslado')) {
    return 'Grúa moto';
  }
  if (n.contains('diagnóstico') || n.contains('diagnostico')) {
    return 'Diagnóstico';
  }
  if (n.contains('mecánica') || n.contains('mecanica') || n.contains('mantenimiento')) {
    return 'Mecánica';
  }
  return 'Otros';
}
