import 'package:latlong2/latlong.dart';

/// Distancia y ETA para el seguimiento del técnico.
///
/// El ETA es una estimación de producto (distancia Haversine / velocidad media
/// urbana), no una ruta real. Sirve para dar una referencia ("~12 min") en vez
/// de solo un punto en el mapa.
class Eta {
  Eta._();

  /// Velocidad media urbana asumida (km/h). Configurable por si se quiere ajustar.
  static const double averageSpeedKmh = 25;

  static const Distance _distance = Distance();

  /// Distancia en km entre dos coordenadas.
  static double distanceKm(LatLng from, LatLng to) =>
      _distance.as(LengthUnit.Kilometer, from, to);

  /// Minutos estimados de llegada.
  ///
  /// - `0` si ya está prácticamente en el punto (< 50 m).
  /// - Mínimo `1` para cualquier distancia mayor.
  /// - `null` si los datos no son válidos.
  static int? minutes(
    LatLng from,
    LatLng to, {
    double speedKmh = averageSpeedKmh,
  }) {
    final km = distanceKm(from, to);
    if (km.isNaN || km.isInfinite || km < 0) return null;
    if (km < 0.05) return 0;

    final mins = (km / speedKmh * 60).round();
    return mins < 1 ? 1 : mins;
  }
}
