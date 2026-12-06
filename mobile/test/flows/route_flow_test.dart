// Versão B: "Novo ponto" na tela inicial e "Como chegar" com a rota
// desenhada no mapa, no celular (390) e no PC (1440).
import 'package:dio/dio.dart';
import 'package:ecomap/app/app.dart';
import 'package:ecomap/app/router.dart';
import 'package:ecomap/core/location/location_service.dart';
import 'package:ecomap/core/map/eco_map_view.dart';
import 'package:ecomap/core/map/geo.dart';
import 'package:ecomap/core/map/routing.dart';
import 'package:ecomap/core/providers.dart';
import 'package:ecomap/core/storage/token_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';
import 'fixtures.dart';

class _FakeRouting extends RoutingService {
  _FakeRouting() : super(Dio(), urlTemplate: '');

  final calls = <TravelMode>[];

  @override
  Future<RouteResult> route(GeoPoint from, GeoPoint to, TravelMode mode) async {
    calls.add(mode);
    return RouteResult(
      path: [from, to],
      meters: mode == TravelMode.foot ? 1521 : 1861,
      seconds: mode == TravelMode.foot ? 1217 : 229,
    );
  }
}

Future<(ProviderContainer, FakeMapEngine, _FakeRouting)> _boot(
  WidgetTester tester,
  Size size,
) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final engine = FakeMapEngine();
  final routing = _FakeRouting();
  final container = ProviderContainer(
    overrides: [
      apiClientProvider.overrideWithValue(
        fakeApi(FakeHttpAdapter(handlerFor(admin: false, signedIn: true))),
      ),
      tokenStoreProvider.overrideWithValue(MemoryTokenStore()..value = 'tok'),
      mapEngineProvider.overrideWithValue(engine),
      routingServiceProvider.overrideWithValue(routing),
      locationServiceProvider.overrideWithValue(
        FakeLocationService(
          const LocationResult(
            LocationStatus.granted,
            GeoPoint(centerLat, centerLng),
          ),
        ),
      ),
    ],
    retry: (_, _) => null,
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const EcoMapApp()),
  );
  await _settle(tester);
  return (container, engine, routing);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  for (final (label, size) in [
    ('celular', const Size(390, 844)),
    ('PC', const Size(1440, 900)),
  ]) {
    testWidgets('$label: Novo ponto abre o cadastro', (tester) async {
      await _boot(tester, size);
      await tester.tap(find.text('Novo ponto'));
      await _settle(tester);
      expect(find.text('Novo ponto de coleta'), findsOneWidget);
      expect(find.text('Onde fica'), findsOneWidget);
    });

    testWidgets('$label: Como chegar desenha a rota e troca o modo', (
      tester,
    ) async {
      final (c, engine, routing) = await _boot(tester, size);
      c.read(routerProvider).go('/points/papel');
      await _settle(tester);
      // Câmera parada → carrega os pontos; toque no primeiro marcador.
      final cam = const MapCamera(
        center: GeoPoint(centerLat, centerLng),
        zoom: 14,
        bounds: GeoBounds(
          south: centerLat - 0.02,
          west: centerLng - 0.02,
          north: centerLat + 0.02,
          east: centerLng + 0.02,
        ),
      );
      engine.last!.onCameraIdle!(cam);
      await _settle(tester);
      final id = engine.last!.markers.first.id;
      engine.last!.onMarkerTap!(id);
      await _settle(tester);

      await tester.tap(find.text('Como chegar'));
      await _settle(tester);
      expect(routing.calls, [TravelMode.foot]);
      expect(find.text('20 min'), findsOneWidget);
      expect(find.text('1,5 km'), findsOneWidget);
      expect(engine.last!.route, hasLength(2));
      expect(engine.last!.markers, hasLength(1));

      await tester.tap(find.text('Carro'));
      await _settle(tester);
      expect(routing.calls.last, TravelMode.car);
      expect(find.text('4 min'), findsOneWidget);

      await tester.tap(find.byTooltip('Fechar rota'));
      await _settle(tester);
      expect(engine.last!.route, isEmpty);
      expect(find.text('Como chegar'), findsOneWidget);
    });
  }
}
