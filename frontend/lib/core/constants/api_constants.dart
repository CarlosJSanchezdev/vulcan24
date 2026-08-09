import 'package:flutter/foundation.dart';

class ApiConstants {
  static String get baseUrl {
    if (kIsWeb) {
      return 'http://localhost:8000/api';
    }
    return 'http://10.0.2.2:8000/api';
  }
  static const Duration timeout = Duration(seconds: 30);
}

class StorageKeys {
  static const String token = 'auth_token';
  static const String user = 'user_data';
}