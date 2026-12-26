import 'package:flutter_test/flutter_test.dart';
import 'package:dio/dio.dart';
import 'package:roadassist/core/network/api_exception.dart';

void main() {
  group('ApiException', () {
    test('fromDioError connectionTimeout returns timeout message', () {
      final e = DioException(
        type: DioExceptionType.connectionTimeout,
        requestOptions: RequestOptions(path: '/test'),
      );
      final apiError = ApiException.fromDioError(e);

      expect(
        apiError.message,
        'La conexión está tardando demasiado. Verifique su internet.',
      );
    });

    test('fromDioError connectionError returns no-connection message', () {
      final e = DioException(
        type: DioExceptionType.connectionError,
        requestOptions: RequestOptions(path: '/test'),
      );
      final apiError = ApiException.fromDioError(e);

      expect(apiError.message.toLowerCase(), contains('conexión'));
    });

    test('fromDioError badResponse with error field extracts message', () {
      final e = DioException(
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: RequestOptions(path: '/test'),
          statusCode: 422,
          data: {'error': 'Request is not available'},
        ),
        requestOptions: RequestOptions(path: '/test'),
      );
      final apiError = ApiException.fromDioError(e);

      expect(apiError.message, 'Request is not available');
      expect(apiError.statusCode, 422);
    });

    test('fromDioError badResponse with Laravel validation errors extracts first', () {
      final e = DioException(
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: RequestOptions(path: '/test'),
          statusCode: 422,
          data: {
            'message': 'The given data was invalid',
            'errors': {
              'email': ['El correo ya está en uso'],
            },
          },
        ),
        requestOptions: RequestOptions(path: '/test'),
      );
      final apiError = ApiException.fromDioError(e);

      expect(apiError.message, 'El correo ya está en uso');
      expect(apiError.statusCode, 422);
    });

    test('fromDioError badResponse with unknown format returns generic', () {
      // 503 no tiene caso específico en ApiException: ejercita la rama genérica
      // que incluye el status code. (500 tiene mensaje propio, ver test siguiente.)
      final e = DioException(
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: RequestOptions(path: '/test'),
          statusCode: 503,
          data: 'Service Unavailable',
        ),
        requestOptions: RequestOptions(path: '/test'),
      );
      final apiError = ApiException.fromDioError(e);

      expect(apiError.statusCode, 503);
      expect(apiError.message, contains('503'));
    });

    test('fromDioError badResponse 500 returns internal server message', () {
      final e = DioException(
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: RequestOptions(path: '/test'),
          statusCode: 500,
          data: 'Internal Server Error',
        ),
        requestOptions: RequestOptions(path: '/test'),
      );
      final apiError = ApiException.fromDioError(e);

      expect(apiError.statusCode, 500);
      expect(apiError.message, contains('Error interno del servidor'));
      expect(apiError.isServerError, isTrue);
    });

    test('fromDioError cancel returns cancelled message', () {
      final e = DioException(
        type: DioExceptionType.cancel,
        requestOptions: RequestOptions(path: '/test'),
      );
      final apiError = ApiException.fromDioError(e);

      expect(apiError.message, contains('cancelada'));
    });

    test('toString returns message', () {
      final exc = ApiException('Test error', statusCode: 400);
      expect(exc.toString(), 'Test error');
    });
  });
}
