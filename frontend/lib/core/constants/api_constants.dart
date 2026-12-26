import 'package:flutter/foundation.dart';

class ApiConstants {
  // Override por entorno: --dart-define=API_BASE_URL=https://api.ejemplo.co/api
  static const String _override = String.fromEnvironment('API_BASE_URL');

  static String get baseUrl {
    if (_override.isNotEmpty) return _override;

    if (kIsWeb) {
      // Se deriva del host desde el que se sirvió la página: si la app se abre
      // en http://192.168.1.8:8080 (p. ej. desde un móvil en la misma red), la
      // API vive en http://192.168.1.8:8001. Antes estaba fijo a `localhost`,
      // que en un teléfono apunta al propio teléfono y el login fallaba.
      final host = Uri.base.host.isEmpty ? 'localhost' : Uri.base.host;
      return 'http://$host:8001/api';
    }

    // Emulador Android: 10.0.2.2 es el host del PC.
    return 'http://10.0.2.2:8001/api';
  }

  static const Duration timeout = Duration(seconds: 30);
}

class StorageKeys {
  static const String token = 'auth_token';
  static const String user = 'user_data';
}
