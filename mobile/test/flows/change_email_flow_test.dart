// Meus dados → trocar o e-mail pede a senha atual.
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

void main() {
  testWidgets('trocar o e-mail pede a senha atual e envia junto', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Map<dynamic, dynamic>? sent;
    final base = handlerFor(signedIn: true);
    (int, Object?) handler(FakeRequest r) {
      if (r.method == 'PATCH' && r.path == 'me') {
        sent = r.body as Map;
        return (
          422,
          {
            'message': 'Senha incorreta.',
            'errors': {
              'current_password': ['Senha incorreta.'],
            },
          },
        );
      }
      return base(r);
    }

    final container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWithValue(fakeApi(FakeHttpAdapter(handler))),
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
    container.read(routerProvider).go(Routes.editProfile);
    await _settle(tester);

    expect(find.text('Meus dados'), findsWidgets);
    // Sem trocar o e-mail, não aparece o campo de senha.
    expect(find.textContaining('Sua senha atual'), findsNothing);

    await tester.enterText(
      find.byType(TextField).at(1),
      'maria.nova@example.com',
    );
    await _settle(tester);
    expect(find.textContaining('Sua senha atual'), findsOneWidget);

    // Sem senha: avisa e não chama a API.
    await tester.tap(find.text('SALVAR'));
    await _settle(tester);
    expect(
      find.text('Digite sua senha atual para trocar o e-mail.'),
      findsOneWidget,
    );
    expect(sent, isNull);

    // Com senha: envia junto e mostra o erro do servidor no campo.
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(2), 'minhaSenha123');
    await tester.tap(find.text('SALVAR'));
    await _settle(tester);
    expect(sent?['email'], 'maria.nova@example.com');
    expect(sent?['current_password'], 'minhaSenha123');
    expect(find.text('Senha incorreta.'), findsOneWidget);
  });
}
