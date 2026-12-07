// Conta bloqueada → "Desbloquear agora pelo e-mail" → código → aparelhos.
import 'package:ecomap/app/app.dart';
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

void main() {
  testWidgets('conta bloqueada: desbloqueia pelo código e mostra aparelhos', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    String? sentIdentifier;
    final base = handlerFor(signedIn: false);
    (int, Object?) handler(FakeRequest r) {
      if (r.path == 'auth/login') {
        return (
          429,
          {
            'message':
                'Conta bloqueada por 5 minutos por excesso de tentativas.',
            'code': 'account_locked',
            'unlock_available': true,
          },
        );
      }
      if (r.path == 'auth/unlock/request') {
        sentIdentifier = (r.body as Map)['identifier'] as String?;
        return (200, {'message': 'Se a conta existir, enviamos um código.'});
      }
      if (r.path == 'auth/unlock') {
        return (
          200,
          {
            'message': 'Conta desbloqueada. Você já pode entrar.',
            'attempts': [
              {
                'device_name': 'Celular do invasor',
                'ip': '177.1.2.3',
                'at': '2026-12-06T21:10:00Z',
              },
            ],
          },
        );
      }
      return base(r);
    }

    final container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWithValue(fakeApi(FakeHttpAdapter(handler))),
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
      UncontrolledProviderScope(container: container, child: const EcoMapApp()),
    );
    await _settle(tester);

    await tester.enterText(find.byType(TextField).at(0), 'maria@afl.com');
    await tester.enterText(find.byType(TextField).at(1), 'senhaErrada1');
    await tester.tap(find.text('ENTRAR'));
    await _settle(tester);

    expect(find.textContaining('Conta bloqueada'), findsOneWidget);
    await tester.tap(find.text('Desbloquear agora pelo e-mail'));
    await _settle(tester);

    // O e-mail digitado no login já vem preenchido.
    expect(find.text('maria@afl.com'), findsOneWidget);
    await tester.tap(find.text('ENVIAR CÓDIGO'));
    await _settle(tester);
    expect(sentIdentifier, 'maria@afl.com');

    await tester.enterText(find.byType(TextField).first, '123456');
    await _settle(tester);
    expect(find.textContaining('Conta desbloqueada'), findsOneWidget);
    expect(find.text('Celular do invasor'), findsOneWidget);
    expect(find.textContaining('177.1.2.3'), findsOneWidget);
  });
}
