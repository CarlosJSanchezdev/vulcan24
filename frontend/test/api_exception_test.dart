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

      expect(apiError.message.toLowerCase(), contains('tiempo'));
      expect(apiError.message.toLowerCase(), contains('conexión'));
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
      expect(apiError.message, contains('500'));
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
