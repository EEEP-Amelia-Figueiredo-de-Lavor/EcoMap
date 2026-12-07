// Aprenda: administrador com "contents.manage" cria conteúdo dali mesmo.
import 'package:ecomap/app/app.dart';
import 'package:ecomap/app/router.dart';
import 'package:ecomap/app/routes.dart';
import 'package:ecomap/core/location/location_service.dart';
import 'package:ecomap/core/map/eco_map_view.dart';
import 'package:ecomap/core/map/geo.dart';
import 'package:ecomap/core/providers.dart';
import 'package:ecomap/core/storage/token_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';
import 'fixtures.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _openLearn(WidgetTester tester, {required bool admin}) async {
  final container = ProviderContainer(
    overrides: [
      apiClientProvider.overrideWithValue(
        fakeApi(FakeHttpAdapter(handlerFor(admin: admin))),
      ),
      tokenStoreProvider.overrideWithValue(MemoryTokenStore()..value = 'tok'),
      mapEngineProvider.overrideWithValue(FakeMapEngine()),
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
  container.read(routerProvider).go(Routes.learn);
  await _settle(tester);
}

void main() {
  for (final (label, size) in [
    ('celular', const Size(390, 844)),
    ('PC', const Size(1440, 900)),
  ]) {
    testWidgets('$label: administrador vê "Novo conteúdo" e abre o editor', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await _openLearn(tester, admin: true);
      expect(find.text('Novo conteúdo'), findsOneWidget);

      await tester.tap(find.text('Novo conteúdo'));
      await _settle(tester);
      // Abriu o editor da área administrativa.
      expect(find.text('Título:'), findsOneWidget);
      expect(find.text('Resumo (opcional):'), findsOneWidget);
    });
  }

  testWidgets('cidadão não vê o botão de novo conteúdo', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await _openLearn(tester, admin: false);
    expect(find.text('Aprenda'), findsWidgets);
    expect(find.text('Novo conteúdo'), findsNothing);
  });
}
