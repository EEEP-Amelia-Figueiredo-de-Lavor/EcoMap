// Navegação da versão B no celular (390) e no PC (1440): barra/trilho,
// botão voltar com histórico e sem histórico.
import 'package:ecomap/app/app.dart';
import 'package:ecomap/app/router.dart';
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

Future<ProviderContainer> _boot(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(
    overrides: [
      apiClientProvider.overrideWithValue(
        fakeApi(FakeHttpAdapter(handlerFor(admin: true, signedIn: true))),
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
  return container;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

String _path(ProviderContainer c) =>
    c.read(routerProvider).routerDelegate.currentConfiguration.uri.path;

void main() {
  for (final (label, size) in [
    ('celular', const Size(390, 844)),
    ('PC', const Size(1440, 900)),
  ]) {
    testWidgets('$label: Perfil pela barra, sem botão voltar', (tester) async {
      final c = await _boot(tester, size);
      expect(_path(c), '/');
      await tester.tap(find.text('PERFIL'));
      await _settle(tester);
      expect(_path(c), '/profile');
      expect(find.text('Meu perfil'), findsOneWidget);
      expect(find.byTooltip('Voltar'), findsNothing);
    });

    testWidgets('$label: voltar com histórico retorna à tela anterior', (
      tester,
    ) async {
      await _boot(tester, size);
      await tester.tap(find.text('PERFIL'));
      await _settle(tester);
      await tester.tap(find.text('Editar meus dados'));
      await _settle(tester);
      expect(find.text('Meus dados'), findsOneWidget);
      await tester.tap(find.byTooltip('Voltar'));
      await _settle(tester);
      expect(find.text('Meu perfil'), findsOneWidget);
      expect(find.text('Meus dados'), findsNothing);
    });

    testWidgets('$label: tela filha aberta direto sobe para a tela-mãe', (
      tester,
    ) async {
      final c = await _boot(tester, size);
      c.read(routerProvider).go('/profile/security');
      await _settle(tester);
      expect(find.text('Segurança'), findsOneWidget);
      await tester.tap(find.byTooltip('Voltar'));
      await _settle(tester);
      expect(find.text('Meu perfil'), findsOneWidget);
    });

    testWidgets('$label: voltar sem histórico leva ao Início', (tester) async {
      final c = await _boot(tester, size);
      c.read(routerProvider).go('/suggestions');
      await _settle(tester);
      expect(find.text('Minhas sugestões'), findsOneWidget);
      await tester.tap(find.byTooltip('Voltar'));
      await _settle(tester);
      expect(_path(c), '/');
      expect(find.text('O que você vai descartar?'), findsOneWidget);
    });
  }
}
