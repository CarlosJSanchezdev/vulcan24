import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Almacenamiento cifrado del JWT en plataformas nativas (Android/iOS).
class TokenStore {
  TokenStore();

  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const String _key = 'auth_token';

  Future<String?> read() => _storage.read(key: _key);

  Future<void> write(String value) => _storage.write(key: _key, value: value);

  Future<void> delete() => _storage.delete(key: _key);
}
