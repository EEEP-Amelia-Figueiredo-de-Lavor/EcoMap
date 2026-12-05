import 'package:dio/dio.dart';

/// Erro da API no formato unificado do backend:
/// `{ message, code, errors, correlation_id }`.
///
/// [userMessage] já vem pronto para a tela, sem códigos técnicos.
class ApiException implements Exception {
  ApiException({
    required this.statusCode,
    required this.userMessage,
    this.code,
    this.fieldErrors = const {},
    this.data = const {},
    this.isNetwork = false,
  });

  static const networkMessage =
      'Sem conexão com a internet. Confira sua rede e tente de novo.';
  static const serverMessage =
      'Algo deu errado do nosso lado. Tente de novo em instantes.';
  static const sessionExpiredMessage = 'Sua sessão expirou. Entre de novo.';
  static const forbiddenMessage = 'Você não tem permissão para esta ação.';

  final int statusCode;
  final String userMessage;
  final String? code;
  final Map<String, List<String>> fieldErrors;

  /// Corpo completo da resposta (para campos extras, como `retry_after`).
  final Map<String, dynamic> data;
  final bool isNetwork;

  bool get isValidation => statusCode == 422 && fieldErrors.isNotEmpty;
  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isConflict => statusCode == 409;
  bool get needsPasswordConfirmation =>
      statusCode == 423 || code == 'password_confirmation_required';
  bool get isServerError => statusCode >= 500 && statusCode != 503;

  /// Primeira mensagem de um campo (ex.: `email`, `categories.0.uuid`).
  String? fieldError(String field) {
    final direct = fieldErrors[field];
    if (direct != null && direct.isNotEmpty) return direct.first;
    for (final entry in fieldErrors.entries) {
      if (entry.key.startsWith('$field.') && entry.value.isNotEmpty) {
        return entry.value.first;
      }
    }
    return null;
  }

  factory ApiException.fromDio(DioException e) {
    final response = e.response;
    if (response == null) {
      return ApiException(
        statusCode: 0,
        userMessage: networkMessage,
        isNetwork: true,
      );
    }
    final status = response.statusCode ?? 0;
    final body = response.data is Map
        ? Map<String, dynamic>.from(response.data as Map)
        : <String, dynamic>{};
    final errors = <String, List<String>>{};
    final rawErrors = body['errors'];
    if (rawErrors is Map) {
      rawErrors.forEach((key, value) {
        if (value is List) {
          errors['$key'] = value.map((v) => '$v').toList();
        } else if (value != null) {
          errors['$key'] = ['$value'];
        }
      });
    }
    final serverMessage = body['message'] is String
        ? body['message'] as String
        : null;
    String message;
    if (status >= 500 && status != 503) {
      message = ApiException.serverMessage;
    } else if (status == 401) {
      message = serverMessage ?? sessionExpiredMessage;
    } else if (status == 403) {
      message = serverMessage ?? forbiddenMessage;
    } else {
      message = serverMessage ?? ApiException.serverMessage;
    }
    return ApiException(
      statusCode: status,
      userMessage: message,
      code: body['code'] is String ? body['code'] as String : null,
      fieldErrors: errors,
      data: body,
    );
  }

  @override
  String toString() => 'ApiException($statusCode, $code): $userMessage';
}

/// Converte qualquer erro em texto para a tela.
String friendlyError(Object error) {
  if (error is ApiException) return error.userMessage;
  return ApiException.serverMessage;
}
