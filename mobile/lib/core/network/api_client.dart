import 'package:dio/dio.dart';

import '../config/app_config.dart';
import 'api_exception.dart';

typedef Json = Map<String, dynamic>;

/// Cliente HTTP da API v1: envia o token, força JSON e converte erros em
/// [ApiException]. Quando um pedido autenticado volta 401, avisa a sessão.
class ApiClient {
  ApiClient({Dio? dio, String? baseUrl})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: _withSlash(baseUrl ?? AppConfig.apiBaseUrl),
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 30),
              sendTimeout: const Duration(seconds: 60),
              headers: {'Accept': 'application/json'},
              responseType: ResponseType.json,
            ),
          ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final token = this.token;
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) {
          final sentToken =
              error.requestOptions.headers['Authorization'] != null;
          if (sentToken && error.response?.statusCode == 401) {
            onUnauthorized?.call();
          }
          handler.next(error);
        },
      ),
    );
  }

  final Dio _dio;

  /// Token Bearer da sessão (null quando deslogado).
  String? token;

  /// Chamado quando o servidor recusa o token (sessão expirada ou revogada).
  void Function()? onUnauthorized;

  Dio get dio => _dio;

  static String _withSlash(String url) => url.endsWith('/') ? url : '$url/';

  Future<Json> get(String path, {Map<String, dynamic>? query}) =>
      _send(() => _dio.get(_path(path), queryParameters: _clean(query)));

  Future<Json> post(String path, {Object? data}) =>
      _send(() => _dio.post(_path(path), data: data));

  Future<Json> put(String path, {Object? data}) =>
      _send(() => _dio.put(_path(path), data: data));

  Future<Json> patch(String path, {Object? data}) =>
      _send(() => _dio.patch(_path(path), data: data));

  Future<Json> delete(String path, {Object? data}) =>
      _send(() => _dio.delete(_path(path), data: data));

  /// Caminhos relativos à base (`auth/login`), sem barra inicial.
  String _path(String path) => path.startsWith('/') ? path.substring(1) : path;

  Map<String, dynamic>? _clean(Map<String, dynamic>? query) {
    if (query == null) return null;
    final result = <String, dynamic>{};
    query.forEach((key, value) {
      if (value == null) return;
      if (value is String && value.isEmpty) return;
      result[key] = value is bool ? (value ? 1 : 0) : value;
    });
    return result;
  }

  Future<Json> _send(Future<Response<dynamic>> Function() request) async {
    try {
      final response = await request();
      final data = response.data;
      if (data is Map) return Map<String, dynamic>.from(data);
      return <String, dynamic>{};
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
