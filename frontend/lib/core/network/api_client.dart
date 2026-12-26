import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../constants/api_constants.dart';
import '../storage/token_store.dart';

class ApiClient {
  late final Dio _dio;
  final TokenStore _tokenStore = TokenStore();
  bool _isRefreshing = false;

  ApiClient() {
    _dio = Dio(BaseOptions(
      baseUrl: ApiConstants.baseUrl,
      // Web: la cookie HttpOnly del JWT (S10) solo viaja si withCredentials está
      // activo; el adaptador web de Dio lo lee de `extra`. En nativo se ignora.
      extra: kIsWeb ? {'withCredentials': true} : null,
      connectTimeout: ApiConstants.timeout,
      receiveTimeout: ApiConstants.timeout,
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Cache-Control': 'no-cache, no-store, must-revalidate',
      },
    ));

    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await _tokenStore.read();
        if (token != null) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        return handler.next(options);
      },
      onError: (error, handler) async {
        if (error.response?.statusCode == 401 &&
            !error.requestOptions.path.contains('/auth/login') &&
            !error.requestOptions.path.contains('/auth/refresh')) {
          final refreshed = await _tryRefreshToken();
          if (refreshed) {
            try {
              final newToken = await _tokenStore.read();
              error.requestOptions.headers['Authorization'] = 'Bearer $newToken';
              final response = await _dio.fetch(error.requestOptions);
              return handler.resolve(response);
            } catch (e) {
              debugPrint('Retry after refresh failed: $e');
            }
          }
          await _tokenStore.delete();
        }
        return handler.next(error);
      },
    ));
  }

  Future<bool> _tryRefreshToken() async {
    if (_isRefreshing) return false;
    _isRefreshing = true;
    try {
      final token = await _tokenStore.read();
      // En web la cookie HttpOnly puede autenticar el refresh aunque no haya
      // token en memoria (p. ej. tras recargar la página).
      if (token == null && !kIsWeb) return false;
      final response = await _dio.post(
        '/auth/refresh',
        options: Options(headers: {
          if (token != null) 'Authorization': 'Bearer $token',
        }),
      );
      final newToken = response.data['token'] as String?;
      if (newToken == null) return false;
      await _tokenStore.write(newToken);
      debugPrint('JWT token refreshed successfully');
      return true;
    } catch (e) {
      debugPrint('JWT refresh failed: $e');
      return false;
    } finally {
      _isRefreshing = false;
    }
  }

  Future<void> setToken(String token) async {
    await _tokenStore.write(token);
  }

  Future<void> clearToken() async {
    await _tokenStore.delete();
  }

  Future<String?> getToken() async {
    return await _tokenStore.read();
  }

  Future<Response> get(String path, {Map<String, dynamic>? queryParameters}) {
    return _dio.get(path, queryParameters: queryParameters);
  }

  Future<Response> post(String path, {dynamic data}) {
    return _dio.post(path, data: data);
  }

  Future<Response> put(String path, {dynamic data}) {
    return _dio.put(path, data: data);
  }

  Future<Response> patch(String path, {dynamic data}) {
    return _dio.patch(path, data: data);
  }

  Future<Response> delete(String path) {
    return _dio.delete(path);
  }
}
