/// En Android/iOS los avisos del sistema los cubre FCM; este stub mantiene la
/// misma API para el código compartido.
class BrowserNotification {
  BrowserNotification._();

  static Future<bool> ensurePermission() async => false;

  static Future<void> show(String title, {String? body}) async {}
}
