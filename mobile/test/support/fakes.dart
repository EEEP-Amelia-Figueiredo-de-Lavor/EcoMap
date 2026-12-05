import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:ecomap/core/location/location_service.dart';
import 'package:ecomap/core/map/eco_map_view.dart';
import 'package:ecomap/core/network/api_client.dart';
import 'package:flutter/widgets.dart';

/// Requisição recebida pela API falsa.
class FakeRequest {
  FakeRequest(this.method, this.path, this.query, this.body);

  final String method;
  final String path;
  final Map<String, dynamic> query;
  final Object? body;
}

typedef FakeHandler = (int, Object?) Function(FakeRequest request);

/// Adaptador HTTP do Dio que responde em memória (sem rede).
class FakeHttpAdapter implements HttpClientAdapter {
  FakeHttpAdapter(this.handler);

  final FakeHandler handler;
  final List<FakeRequest> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path.replaceFirst(RegExp(r'^.*/api/v1/'), '');
    final request = FakeRequest(
      options.method,
      path,
      options.uri.queryParameters,
      options.data,
    );
    requests.add(request);
    final (status, body) = handler(request);
    return ResponseBody.fromString(
      jsonEncode(body ?? {}),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// Cliente da API ligado ao adaptador falso.
ApiClient fakeApi(FakeHttpAdapter adapter) {
  final api = ApiClient();
  api.dio.httpClientAdapter = adapter;
  return api;
}

/// Localização falsa (sem o plugin nativo).
class FakeLocationService implements LocationService {
  FakeLocationService([
    this.result = const LocationResult(LocationStatus.denied),
  ]);

  final LocationResult result;

  @override
  Future<LocationResult> current() async => result;

  @override
  Future<void> openSettings() async {}
}

/// Mapa falso: só registra as props recebidas.
class FakeMapEngine implements MapEngine {
  EcoMapProps? last;

  @override
  Widget build(EcoMapProps props) {
    last = props;
    return const SizedBox.expand(key: ValueKey('fake-map'));
  }
}
