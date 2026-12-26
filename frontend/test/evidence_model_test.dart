import 'package:flutter_test/flutter_test.dart';
import 'package:roadassist/data/models/evidence_model.dart';
import 'package:roadassist/data/models/service_request_model.dart';

Map<String, dynamic> _requestJson({List<dynamic>? evidences}) => {
      'id': 1,
      'user_id': 1,
      'vehicle_id': 1,
      'service_id': 1,
      'latitude': 4.7,
      'longitude': -74.0,
      'status': 'assigned',
      if (evidences != null) 'evidences': evidences,
    };

void main() {
  group('Evidence', () {
    test('fromJson parsea y extrae el base64 del data URL', () {
      final e = Evidence.fromJson({
        'id': 1,
        'type': 'before',
        'file_path': 'data:image/jpeg;base64,AAAA',
        'notes': 'foto previa',
        'created_at': '2026-01-01T00:00:00Z',
      });

      expect(e.isBefore, isTrue);
      expect(e.isAfter, isFalse);
      expect(e.base64Payload, 'AAAA');
      expect(e.notes, 'foto previa');
    });

    test('base64Payload funciona también sin prefijo data:', () {
      final e = Evidence.fromJson({
        'id': 2,
        'type': 'after',
        'file_path': 'BBBB',
      });
      expect(e.base64Payload, 'BBBB');
    });
  });

  group('ServiceRequest.evidences', () {
    test('parsea la lista de evidencias del detalle', () {
      final r = ServiceRequest.fromJson(_requestJson(evidences: [
        {'id': 1, 'type': 'before', 'file_path': 'data:image/jpeg;base64,AAAA'},
        {'id': 2, 'type': 'after', 'file_path': 'data:image/jpeg;base64,BBBB'},
      ]));

      expect(r.evidences.length, 2);
      expect(r.evidences.first.isBefore, isTrue);
      expect(r.evidences.last.isAfter, isTrue);
    });

    test('sin evidencias queda como lista vacía', () {
      final r = ServiceRequest.fromJson(_requestJson());
      expect(r.evidences, isEmpty);
    });
  });
}
