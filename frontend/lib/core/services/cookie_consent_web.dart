// Este fichero solo se compila en web (ver cookie_consent.dart).
// ignore_for_file: avoid_web_libraries_in_flutter
import 'dart:html' as html;

/// Consentimiento de cookies en web (la clave la escribe `cookie-consent.js`).
class CookieConsent {
  CookieConsent._();

  static const String key = 'cookie_consent';

  static bool get isConfigured => html.window.localStorage.containsKey(key);

  static String? get value => html.window.localStorage[key];

  /// Borra la elección guardada y recarga para que el aviso vuelva a aparecer.
  static void reset() {
    html.window.localStorage.remove(key);
    html.window.location.reload();
  }
}
