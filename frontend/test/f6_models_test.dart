import 'package:flutter_test/flutter_test.dart';
import 'package:roadassist/core/services/contact_service.dart';
import 'package:roadassist/data/models/emergency_contact_model.dart';
import 'package:roadassist/data/models/sos_alert_model.dart';
import 'package:roadassist/data/models/user_model.dart';
import 'package:roadassist/data/models/vehicle_model.dart';

/// Tests de modelos y utilidades del bloque F6 (perfil editable, cilindraje y
/// tipo de llanta, contactos de emergencia y Moto SOS).
void main() {
  group('F6 · Vehículo con cilindraje y tipo de llanta', () {
    test('fromJson lee engine_cc y tire_type', () {
      final v = Vehicle.fromJson({
        'id': 7,
        'brand': 'Honda',
        'model': 'XR 150',
        'year': 2026,
        'plate': 'ELQ-15E',
        'fuel_type': 'gasoline',
        'vehicle_type': 'motorcycle',
        'engine_cc': 149,
        'tire_type': 'sellomatic',
      });
      expect(v.engineCc, 149);
      expect(v.tireType, 'sellomatic');
      expect(v.tireTypeLabel, 'Sellomática');
      expect(v.fuelLabel, 'Gasolina');
      expect(v.typeLabel, 'Motocicleta');
    });

    test('fromJson tolera engine_cc/tire_type nulos (datos previos)', () {
      final v = Vehicle.fromJson({
        'id': 1,
        'brand': 'Toyota',
        'model': 'Corolla',
        'year': 2020,
        'plate': 'ABC123',
        'fuel_type': 'gasoline',
        'vehicle_type': 'car',
      });
      expect(v.engineCc, isNull);
      expect(v.tireTypeLabel, isNull);
      expect(v.typeLabel, 'Auto');
    });

    test('toJson envía engine_cc y tire_type', () {
      final v = Vehicle(
        id: 2,
        brand: 'Yamaha',
        model: 'MT-03',
        year: 2024,
        plate: 'KMT-426',
        fuelType: 'gasoline',
        vehicleType: 'motorcycle',
        engineCc: 321,
        tireType: 'neumatico',
      );
      final json = v.toJson();
      expect(json['engine_cc'], 321);
      expect(json['tire_type'], 'neumatico');
      expect(json['plate'], 'KMT-426');
    });

    test('primaryVehicleOf respeta primaryVehicleId y cae al primero', () {
      final a = Vehicle(
        id: 1,
        brand: 'Honda',
        model: 'XR 150',
        year: 2026,
        plate: 'A',
        fuelType: 'gasoline',
        vehicleType: 'motorcycle',
      );
      final b = Vehicle(
        id: 2,
        brand: 'Yamaha',
        model: 'MT-03',
        year: 2024,
        plate: 'B',
        fuelType: 'gasoline',
        vehicleType: 'motorcycle',
      );
      expect(primaryVehicleOf([a, b], 2)!.id, 2);
      expect(primaryVehicleOf([a, b], 99)!.id, 1); // id inexistente → primero
      expect(primaryVehicleOf([a, b], null)!.id, 1);
      expect(primaryVehicleOf([], 1), isNull);
    });
  });

  group('F6 · Perfil editable (primary_vehicle_id)', () {
    test('User.fromJson lee primary_vehicle_id', () {
      final u = User.fromJson({
        'id': 3,
        'name': 'Carlos Sánchez',
        'email': 'carlos@example.com',
        'phone': '+57 300 412 8890',
        'role': 'client',
        'primary_vehicle_id': 7,
      });
      expect(u.primaryVehicleId, 7);
      expect(u.phone, '+57 300 412 8890');
    });

    test('User.fromJson sin primary_vehicle_id queda null', () {
      final u = User.fromJson({
        'id': 3,
        'name': 'Carlos',
        'email': 'carlos@example.com',
        'role': 'client',
      });
      expect(u.primaryVehicleId, isNull);
    });
  });

  group('F6 · Contactos de emergencia y Moto SOS', () {
    test('EmergencyContact.fromJson/toJson', () {
      final c = EmergencyContact.fromJson({
        'id': 5,
        'name': 'Laura Sánchez',
        'phone': '+57 311 890 2234',
        'relationship': 'Hermana',
      });
      expect(c.id, 5);
      expect(c.name, 'Laura Sánchez');
      expect(c.toJson()['relationship'], 'Hermana');
    });

    test('SosAlert.fromJson activo y resuelto', () {
      final active = SosAlert.fromJson({
        'id': 9,
        'vehicle_id': 7,
        'latitude': 4.711,
        'longitude': -74.0721,
        'message': 'Pinchazo',
        'status': 'active',
        'created_at': '2026-12-21T12:00:00.000000Z',
        'resolved_at': null,
      });
      expect(active.isActive, isTrue);
      expect(active.vehicleId, 7);
      expect(active.createdAt, isNotNull);
      expect(active.resolvedAt, isNull);

      final resolved = SosAlert.fromJson({
        'id': 9,
        'latitude': 4.711,
        'longitude': -74.0721,
        'status': 'resolved',
        'resolved_at': '2026-12-21T12:05:00.000000Z',
      });
      expect(resolved.isActive, isFalse);
      expect(resolved.resolvedAt, isNotNull);
    });
  });

  group('F6 · ContactService con mensaje SOS', () {
    test('whatsappUri incluye el texto codificado', () {
      final uri = ContactService.whatsappUri('+57 311 890 2234',
          text: 'SOS https://maps.google.com/?q=4.7,-74.0');
      expect(uri.toString(), contains('wa.me/573118902234'));
      expect(uri.toString(), contains('text='));
      expect(uri.toString(), contains('maps.google.com'));
    });

    test('smsUri incluye el body', () {
      final uri = ContactService.smsUri('311 890 2234', body: 'SOS');
      expect(uri.toString(), contains('sms:+573118902234'));
      expect(uri.toString(), contains('body=SOS'));
    });

    test('callEmergency marca el 123 sin prefijo', () {
      final uri = ContactService.emergencyUri();
      expect(uri.toString(), 'tel:123');
    });
  });
}
