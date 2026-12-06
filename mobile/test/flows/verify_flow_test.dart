// Cadastro → código do e-mail → mapa, no celular e no PC.
import 'package:ecomap/app/app.dart';
import 'package:ecomap/app/router.dart';
import 'package:ecomap/core/location/location_service.dart';
import 'package:ecomap/core/map/eco_map_view.dart';
import 'package:ecomap/core/map/geo.dart';
import 'package:ecomap/core/providers.dart';
import 'package:ecomap/core/storage/token_store.dart';
import 'package:ecomap/features/auth/domain/user.dart';
import 'package:ecomap/features/auth/presentation/session.dart';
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

void main() {
  for (final (label, size) in [
    ('celular', const Size(390, 844)),
    ('PC', const Size(1440, 900)),
  ]) {
    testWidgets('$label: confirmar o código leva ao mapa', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      var verified = false;
      final base = handlerFor(signedIn: true);
      Map<String, dynamic> user() => {...me(), 'email_verified': verified};
      (int, Object?) handler(FakeRequest r) {
        if (r.path == 'auth/email/verify') {
          verified = true;
          return (200, {'message': 'E-mail confirmado.', 'user': user()});
        }
        if (r.path == 'me') return (200, {'data': user()});
        return base(r);
      }

      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(
            fakeApi(FakeHttpAdapter(handler)),
          ),
          tokenStoreProvider.overrideWithValue(MemoryTokenStore()),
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
        UncontrolledProviderScope(
          container: container,
          child: const EcoMapApp(),
        ),
      );
      await _settle(tester);

      // Login → "Crie sua conta" (push), como no app.
      expect(find.text('Crie sua conta'), findsOneWidget);
      await tester.tap(find.text('Crie sua conta'));
      await _settle(tester);

      // O cadastro deu certo: a tela de cadastro faz signIn(justRegistered).
      await container
          .read(sessionProvider.notifier)
          .signIn('tok', AppUser.fromJson(user()), justRegistered: true);
      await _settle(tester);
      expect(find.text('Confira seu e-mail'), findsOneWidget);

      await tester.enterText(find.byType(EditableText).first, '123456');
      await _settle(tester);
      final path = container
          .read(routerProvider)
          .routerDelegate
          .currentConfiguration
          .uri
          .path;
      debugPrint('caminho depois do código: $path');
      if (find.text('Continuar').evaluate().isNotEmpty) {
        await tester.tap(find.text('Continuar'));
        await _settle(tester);
      }
      expect(find.text('O que você vai descartar?'), findsOneWidget);
    });
  }
}
