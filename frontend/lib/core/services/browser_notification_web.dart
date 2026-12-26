// Este fichero solo se compila en web (ver browser_notification.dart).
// ignore_for_file: avoid_web_libraries_in_flutter
import 'dart:html' as html;

/// Avisos nativos del navegador (fase 1 de P4, sin Firebase).
class BrowserNotification {
  BrowserNotification._();

  /// Pide permiso una vez. Devuelve `true` si quedó concedido.
  static Future<bool> ensurePermission() async {
    try {
      if (html.Notification.permission == 'granted') return true;
      if (html.Notification.permission == 'denied') return false;
      final result = await html.Notification.requestPermission();
      return result == 'granted';
    } catch (_) {
      return false;
    }
  }

  /// Muestra una notificación del sistema si hay permiso.
  static Future<void> show(String title, {String? body}) async {
    try {
      if (html.Notification.permission != 'granted') return;
      html.Notification(title, body: body);
    } catch (_) {
      // Navegador sin soporte o permiso revocado: no romper la app.
    }
  }
}
