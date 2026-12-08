import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../network/api_client.dart';
import '../network/api_exception.dart';
import '../providers.dart';
import '../theme/eco_icons.dart';
import 'geo.dart';

/// Como a pessoa vai até o ponto.
enum TravelMode {
  foot('foot', 'A pé', PhosphorIconsRegular.personSimpleWalk),
  bike('bike', 'Bicicleta', PhosphorIconsRegular.bicycle),
  car('car', 'Carro', PhosphorIconsRegular.car);

  const TravelMode(this.key, this.label, this.icon);

  /// Valor de `{mode}` na URL de rotas.
  final String key;
  final String label;
  final IconData icon;
}

/// Caminho calculado: linha para desenhar, distância e tempo estimado.
@immutable
class RouteResult {
  const RouteResult({
    required this.path,
    required this.meters,
    required this.seconds,
  });

  final List<GeoPoint> path;
  final double meters;
  final double seconds;

  /// "850 m" ou "2,4 km".
  String get distanceLabel {
    if (meters < 1000) return '${(meters / 10).round() * 10} m';
    final km = (meters / 1000).toStringAsFixed(1).replaceAll('.', ',');
    return '$km km';
  }

  /// "4 min" ou "1 h 05 min".
  String get durationLabel {
    final min = (seconds / 60).round().clamp(1, 100000);
    if (min < 60) return '$min min';
    final h = min ~/ 60;
    final m = (min % 60).toString().padLeft(2, '0');
    return '$h h $m min';
  }
}

class RoutingException implements Exception {
  const RoutingException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Rotas pela API do OSRM (sem chave). Não passa pelo backend do EcoMap:
/// só as duas coordenadas vão para o servidor de rotas configurado.
class RoutingService {
  RoutingService(this._dio, {String? urlTemplate})
    : _template = urlTemplate ?? AppConfig.routingUrl;

  final Dio _dio;
  final String _template;

  Future<RouteResult> route(GeoPoint from, GeoPoint to, TravelMode mode) async {
    String c(GeoPoint p) =>
        '${p.lng.toStringAsFixed(6)},${p.lat.toStringAsFixed(6)}';
    final url = _template
        .replaceAll('{mode}', mode.key)
        .replaceAll('{coords}', '${c(from)};${c(to)}');
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        url,
        queryParameters: const {'overview': 'full', 'geometries': 'geojson'},
      );
      final data = res.data;
      final routes = data?['routes'];
      if (data?['code'] != 'Ok' || routes is! List || routes.isEmpty) {
        throw const RoutingException(
          'Não encontramos um caminho até este ponto.',
        );
      }
      final r = routes.first as Map<String, dynamic>;
      final coords = (r['geometry'] as Map<String, dynamic>)['coordinates'];
      return RouteResult(
        path: [
          for (final p in coords as List)
            GeoPoint(
              ((p as List)[1] as num).toDouble(),
              (p[0] as num).toDouble(),
            ),
        ],
        meters: (r['distance'] as num).toDouble(),
        seconds: (r['duration'] as num).toDouble(),
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 400) {
        throw const RoutingException(
          'Não encontramos um caminho até este ponto.',
        );
      }
      throw const RoutingException(
        'Não foi possível calcular a rota agora. Confira sua internet.',
      );
    } on RoutingException {
      rethrow;
    } catch (_) {
      throw const RoutingException('Não foi possível calcular a rota agora.');
    }
  }
}

/// Rotas do Google, calculadas pelo backend (a chave fica no servidor).
class GoogleRoutingService extends RoutingService {
  GoogleRoutingService(this._api) : super(Dio());

  final ApiClient _api;

  @override
  Future<RouteResult> route(GeoPoint from, GeoPoint to, TravelMode mode) async {
    try {
      final body = await _api.post(
        'routes',
        data: {
          'from': {'lat': from.lat, 'lng': from.lng},
          'to': {'lat': to.lat, 'lng': to.lng},
          'mode': mode.key,
        },
      );
      final data = body['data'] as Map<String, dynamic>;
      return RouteResult(
        path: [
          for (final p in data['path'] as List)
            GeoPoint(
              ((p as List)[0] as num).toDouble(),
              (p[1] as num).toDouble(),
            ),
        ],
        meters: (data['meters'] as num).toDouble(),
        seconds: (data['seconds'] as num).toDouble(),
      );
    } on ApiException catch (e) {
      throw RoutingException(e.userMessage);
    } catch (_) {
      throw const RoutingException('Não foi possível calcular a rota agora.');
    }
  }
}

final routingServiceProvider = Provider<RoutingService>((ref) {
  if (AppConfig.useGoogleMaps) {
    return GoogleRoutingService(ref.watch(apiClientProvider));
  }
  return RoutingService(
    Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 20),
        headers: const {'User-Agent': 'EcoMap (br.com.ecomap.ecomap)'},
      ),
    ),
  );
});
