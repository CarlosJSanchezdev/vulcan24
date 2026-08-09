import 'package:flutter_test/flutter_test.dart';
import 'package:roadassist/data/models/service_request_model.dart';

void main() {
  group('ServiceRequest Model', () {
    final baseJson = {
      'id': 1,
      'user_id': 2,
      'vehicle_id': 3,
      'service_id': 4,
      'technician_id': null,
      'latitude': '4.71100000',
      'longitude': '-74.07210000',
      'status': 'pending',
      'notes': 'Test note',
      'total_price': null,
      'scheduled_at': null,
      'finished_at': null,
      'created_at': '2026-06-30T11:22:35.000000Z',
    };

    test('fromJson parses all fields correctly', () {
      final request = ServiceRequest.fromJson(baseJson);

      expect(request.id, 1);
      expect(request.userId, 2);
      expect(request.vehicleId, 3);
      expect(request.serviceId, 4);
      expect(request.technicianId, isNull);
      expect(request.latitude, 4.711);
      expect(request.longitude, -74.0721);
      expect(request.status, 'pending');
      expect(request.notes, 'Test note');
      expect(request.totalPrice, isNull);
      expect(request.createdAt, isNotNull);
    });

    test('fromJson parses nested relations when present', () {
      final json = Map<String, dynamic>.from(baseJson);
      json['vehicle'] = {
        'id': 3,
        'brand': 'Toyota',
        'model': 'Corolla',
        'year': 2022,
        'plate': 'ABC123',
        'fuel_type': 'gasoline',
        'vehicle_type': 'car',
        'created_at': '2026-06-30T11:15:36.000000Z',
      };
      json['service'] = {
        'id': 4,
        'name': 'Pinchazos',
        'description': 'Desc',
        'base_price': '25000.00',
        'duration_minutes': 30,
        'is_active': true,
        'created_at': '2026-06-30T11:15:36.000000Z',
      };
      json['user'] = {
        'id': 2,
        'name': 'Carlos',
        'email': 'carlos@example.com',
        'phone': '+57300',
        'role': 'client',
        'photo': null,
        'address': null,
        'document': null,
        'created_at': '2026-06-30T11:15:36.000000Z',
      };

      final request = ServiceRequest.fromJson(json);

      expect(request.vehicle, isNotNull);
      expect(request.vehicle!.brand, 'Toyota');
      expect(request.service, isNotNull);
      expect(request.service!.name, 'Pinchazos');
      expect(request.user, isNotNull);
      expect(request.user!.name, 'Carlos');
    });

    test('statusDisplayName returns Spanish labels', () {
      final pending = ServiceRequest.fromJson(baseJson);
      expect(pending.statusDisplayName, 'Pendiente');

      final assigned = ServiceRequest.fromJson({...baseJson, 'status': 'assigned'});
      expect(assigned.statusDisplayName, 'Asignado');

      final onWay = ServiceRequest.fromJson({...baseJson, 'status': 'on_way'});
      expect(onWay.statusDisplayName, 'En camino');

      final finished = ServiceRequest.fromJson({...baseJson, 'status': 'finished'});
      expect(finished.statusDisplayName, 'Finalizado');

      final cancelled = ServiceRequest.fromJson({...baseJson, 'status': 'cancelled'});
      expect(cancelled.statusDisplayName, 'Cancelado');
    });

    test('Equatable props detect status changes', () {
      final req1 = ServiceRequest.fromJson(baseJson);
      final req2 = ServiceRequest.fromJson({...baseJson, 'status': 'assigned'});

      expect(req1 == req2, isFalse);
      expect(req1.props.contains('pending'), isTrue);
      expect(req2.props.contains('assigned'), isTrue);
    });
  });
}
