/// Almacenamiento del JWT en web: **solo memoria**.
///
/// S10 del informe de seguridad: en web el JWT viaja en una cookie **HttpOnly**
/// (que JavaScript no puede leer), así que no se persiste en localStorage
/// (robable con XSS). La sesión se recupera al recargar llamando a `/auth/me`
/// con `withCredentials: true`; el token en memoria solo se usa mientras dure
/// la pestaña (p. ej. tras un refresh).
///
/// No usa `flutter_secure_storage` porque su implementación web depende de
/// WebCrypto (`crypto.subtle`), ausente en contextos no seguros como
/// `http://192.168.1.8:8080`.
class TokenStore {
  TokenStore();

  String? _memoryToken;

  Future<String?> read() async => _memoryToken;

  Future<void> write(String value) async {
    _memoryToken = value;
  }

  Future<void> delete() async {
    _memoryToken = null;
  }
}
