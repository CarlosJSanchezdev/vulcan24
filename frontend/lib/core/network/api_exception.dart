import 'package:dio/dio.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  ApiException(this.message, {this.statusCode});

  bool get isServerError =>
      statusCode != null && statusCode! >= 500 && statusCode! < 600;

  bool get isAuthError => statusCode == 401 || statusCode == 403;

  bool get isNetworkError =>
      message.contains('conexión') || message.contains('internet');

  factory ApiException.fromDioError(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return ApiException(
          'La conexión está tardando demasiado. Verifique su internet.',
        );
      case DioExceptionType.connectionError:
        return ApiException(
          'No pudimos conectar con el servidor. Verifique su conexión a internet.',
        );
      case DioExceptionType.badResponse:
        final status = e.response?.statusCode;
        final data = e.response?.data;

        if (status == 500) {
          return ApiException(
            'Error interno del servidor. Intente nuevamente más tarde.',
            statusCode: status,
          );
        }

        if (status == 401) {
          return ApiException(
            'Su sesión expiró. Inicie sesión nuevamente.',
            statusCode: status,
          );
        }

        if (status == 403) {
          return ApiException(
            'No tiene permisos para realizar esta acción.',
            statusCode: status,
          );
        }

        if (status == 404) {
          return ApiException(
            'El recurso solicitado no existe.',
            statusCode: status,
          );
        }

        if (status == 422) {
          if (data is Map && data.containsKey('errors')) {
            final errors = data['errors'];
            if (errors is Map && errors.isNotEmpty) {
              final firstError = errors.values.first;
              if (firstError is List && firstError.isNotEmpty) {
                return ApiException(firstError.first.toString(), statusCode: status);
              }
            }
          }
        }

        if (data is Map && data.containsKey('error')) {
          return ApiException(data['error'].toString(), statusCode: status);
        }
        if (data is Map && data.containsKey('message')) {
          return ApiException(data['message'].toString(), statusCode: status);
        }
        return ApiException(
          'Error del servidor ($status). Intente nuevamente.',
          statusCode: status,
        );
      case DioExceptionType.cancel:
        return ApiException('La solicitud fue cancelada.');
      case DioExceptionType.unknown:
        if (e.message != null && e.message!.contains('SocketException')) {
          return ApiException(
            'No hay conexión a internet. Verifique e intente nuevamente.',
          );
        }
        return ApiException(
          'Ocurrió un error inesperado. Intente nuevamente.',
        );
      default:
        return ApiException(
          'Error de conexión. Verifique su internet e intente nuevamente.',
        );
    }
  }

  @override
  String toString() => message;
}
