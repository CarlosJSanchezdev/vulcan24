/// En nativo no hay banner de cookies web; la API se mantiene por compatibilidad.
class CookieConsent {
  CookieConsent._();

  static const String key = 'cookie_consent';

  static bool get isConfigured => false;

  static String? get value => null;

  static void reset() {}
}
