import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:roadassist/core/utils/eta.dart';

void main() {
  group('Eta', () {
    test('distancia entre dos puntos separados ~1 km', () {
      final km = Eta.distanceKm(
        const LatLng(4.7000, -74.0000),
        const LatLng(4.7090, -74.0000),
      );
      expect(km, closeTo(1.0, 0.2));
    });

    test('minutos positivos y al menos 1 para distancias cortas', () {
      final mins = Eta.minutes(
        const LatLng(4.7000, -74.0000),
        const LatLng(4.7090, -74.0000),
      );
      expect(mins, isNotNull);
      expect(mins!, greaterThanOrEqualTo(1));
    });

    test('misma posición devuelve 0 minutos', () {
      final mins = Eta.minutes(
        const LatLng(4.7, -74.0),
        const LatLng(4.7, -74.0),
      );
      expect(mins, 0);
    });

    test('a mayor distancia, mayor ETA', () {
      final cerca = Eta.minutes(
        const LatLng(4.70, -74.00),
        const LatLng(4.71, -74.00),
      )!;
      final lejos = Eta.minutes(
        const LatLng(4.70, -74.00),
        const LatLng(4.80, -74.00),
      )!;
      expect(lejos, greaterThan(cerca));
    });
  });
}
