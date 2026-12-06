import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:ecomap/core/map/geo.dart';
import 'package:ecomap/core/map/routing.dart';
import 'package:flutter_test/flutter_test.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.status, this.body);

  final int status;
  final Object body;
  Uri? lastUri;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastUri = options.uri;
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

RoutingService _service(_Adapter a) => RoutingService(
  Dio()..httpClientAdapter = a,
  urlTemplate: 'https://r.test/routed-{mode}/route/v1/driving/{coords}',
);

void main() {
  const from = GeoPoint(-3.7319, -38.5267);
  const to = GeoPoint(-3.7400, -38.5300);

  test('monta a URL e lê caminho, distância e tempo', () async {
    final a = _Adapter(200, {
      'code': 'Ok',
      'routes': [
        {
          'distance': 1521.4,
          'duration': 1217.0,
          'geometry': {
            'coordinates': [
              [-38.5267, -3.7319],
              [-38.5300, -3.7400],
            ],
          },
        },
      ],
    });
    final r = await _service(a).route(from, to, TravelMode.foot);
    expect(
      a.lastUri!.path,
      '/routed-foot/route/v1/driving/-38.526700,-3.731900;-38.530000,-3.740000',
    );
    expect(a.lastUri!.queryParameters['geometries'], 'geojson');
    expect(r.path, const [from, to]);
    expect(r.distanceLabel, '1,5 km');
    expect(r.durationLabel, '20 min');
  });

  test('sem caminho vira mensagem amigável', () async {
    final a = _Adapter(200, {'code': 'NoRoute', 'routes': []});
    expect(
      () => _service(a).route(from, to, TravelMode.car),
      throwsA(
        isA<RoutingException>().having(
          (e) => e.message,
          'message',
          contains('Não encontramos'),
        ),
      ),
    );
  });

  test('falha do servidor vira mensagem amigável', () async {
    final a = _Adapter(503, {'message': 'down'});
    expect(
      () => _service(a).route(from, to, TravelMode.bike),
      throwsA(isA<RoutingException>()),
    );
  });

  test('rótulos curtos', () {
    const short = RouteResult(path: [], meters: 847, seconds: 3900);
    expect(short.distanceLabel, '850 m');
    expect(short.durationLabel, '1 h 05 min');
  });
}
