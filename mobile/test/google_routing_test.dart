import 'package:dio/dio.dart';
import 'package:ecomap/core/map/geo.dart';
import 'package:ecomap/core/map/routing.dart';
import 'package:ecomap/core/network/api_client.dart';
import 'package:ecomap/core/network/api_exception.dart';
import 'package:flutter_test/flutter_test.dart';

class _Api extends ApiClient {
  _Api(this.answer);

  final Json Function() answer;
  Object? sent;

  @override
  Future<Json> post(String path, {Object? data}) async {
    sent = data;
    return answer();
  }
}

void main() {
  const from = GeoPoint(-6.36, -39.30);
  const to = GeoPoint(-6.37, -39.29);

  test('lê o caminho devolvido pelo servidor', () async {
    final api = _Api(
      () => {
        'data': {
          'path': [
            [-6.36, -39.30],
            [-6.37, -39.29],
          ],
          'meters': 1500,
          'seconds': 1100,
        },
      },
    );

    final r = await GoogleRoutingService(api).route(from, to, TravelMode.bike);

    expect(r.path.last.lat, -6.37);
    expect(r.distanceLabel, '1,5 km');
    expect((api.sent! as Map)['mode'], 'bike');
  });

  test('erro do servidor vira mensagem de rota', () async {
    final api = _Api(
      () => throw ApiException.fromDio(
        DioException(requestOptions: RequestOptions()),
      ),
    );

    expect(
      () => GoogleRoutingService(api).route(from, to, TravelMode.foot),
      throwsA(isA<RoutingException>()),
    );
  });
}
