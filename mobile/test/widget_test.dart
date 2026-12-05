import 'package:ecomap/app/app.dart';
import 'package:ecomap/app/router.dart';
import 'package:ecomap/core/location/location_service.dart';
import 'package:ecomap/core/map/eco_map_view.dart';
import 'package:ecomap/core/providers.dart';
import 'package:ecomap/core/storage/token_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

Map<String, dynamic> _me({List<String> permissions = const []}) => {
  'data': {
    'uuid': 'u-admin',
    'name': '[EXEMPLO] Admin',
    'email': 'admin@example.com',
    'email_verified': true,
    'is_admin': true,
    'role': {
      'name': 'Moderação',
      'is_system': false,
      'permissions': permissions,
    },
    'two_factor_enabled': true,
    'must_change_password': false,
    'status': 'active',
  },
};

Map<String, dynamic> _point({String status = 'pending'}) => {
  'uuid': 'p1',
  'name': '[EXEMPLO] Ponto sugerido',
  'point_type': {'value': 'ecoponto', 'label': 'Ecoponto'},
  'status': {'value': status, 'label': 'Em avaliação'},
  'address': {
    'street': 'Rua Exemplo',
    'number': '1',
    'neighborhood': 'Bairro Exemplo',
    'city': 'Cidade Exemplo',
    'state': 'SP',
    'formatted': 'Rua Exemplo, 1',
  },
  'latitude': -23.5,
  'longitude': -46.6,
  'is_suggestion': true,
  'possible_duplicate': false,
  'categories': [
    {
      'uuid': 'c1',
      'name': 'Pilhas',
      'slug': 'pilhas',
      'color_hex': '#B71C1C',
      'icon_key': 'battery',
    },
  ],
  'schedules': [],
  'submitted_by': {
    'name': '[EXEMPLO] Cidadão',
    'email_masked': 'ci***@example.com',
  },
  'reviews': [],
  'created_at': '2026-12-01T10:00:00Z',
};

Future<(ProviderContainer, FakeHttpAdapter)> _boot(
  WidgetTester tester, {
  String? token,
  required FakeHandler handler,
}) async {
  tester.view.physicalSize = const Size(480, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final adapter = FakeHttpAdapter(handler);
  final store = MemoryTokenStore()..value = token;
  final container = ProviderContainer(
    overrides: [
      apiClientProvider.overrideWithValue(fakeApi(adapter)),
      tokenStoreProvider.overrideWithValue(store),
      mapEngineProvider.overrideWithValue(FakeMapEngine()),
      locationServiceProvider.overrideWithValue(FakeLocationService()),
    ],
    retry: (_, _) => null,
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const EcoMapApp()),
  );
  await tester.pumpAndSettle();
  return (container, adapter);
}

void main() {
  testWidgets('sem sessão, abre o login', (tester) async {
    await _boot(tester, handler: (_) => (200, {'data': []}));
    expect(find.text('Digite seu E-mail ou CPF:'), findsOneWidget);
    expect(find.text('ENTRAR'), findsOneWidget);
  });

  testWidgets('login valida os campos antes de chamar a API', (tester) async {
    final (_, adapter) = await _boot(tester, handler: (_) => (200, {}));
    await tester.tap(find.text('ENTRAR'));
    await tester.pumpAndSettle();
    expect(adapter.requests.where((r) => r.path == 'auth/login'), isEmpty);
  });

  testWidgets('administrador sem a permissão não vê Aprovações', (
    tester,
  ) async {
    final (container, _) = await _boot(
      tester,
      token: 'tok',
      handler: (r) => switch (r.path) {
        'me' => (200, _me(permissions: ['users.view'])),
        'admin/dashboard' => (200, {'data': {}}),
        _ => (200, {'data': []}),
      },
    );
    container.read(routerProvider).go('/admin');
    await tester.pumpAndSettle();
    expect(find.text('Usuários'), findsOneWidget);
    expect(find.text('Aprovações'), findsNothing);
  });

  testWidgets('aprova uma sugestão pendente e volta à lista', (tester) async {
    var pending = true;
    final (container, adapter) = await _boot(
      tester,
      token: 'tok',
      handler: (r) {
        switch ((r.method, r.path)) {
          case ('GET', 'me'):
            return (200, _me(permissions: ['collection_points.review']));
          case ('GET', 'admin/dashboard'):
            return (
              200,
              {
                'data': {'pending_suggestions': pending ? 1 : 0},
              },
            );
          case ('GET', 'admin/collection-points'):
            return (
              200,
              {
                'data': [if (pending) _point()],
                'meta': {
                  'current_page': 1,
                  'last_page': 1,
                  'total': pending ? 1 : 0,
                },
              },
            );
          case ('GET', 'admin/collection-points/p1'):
            return (200, {'data': _point()});
          case ('POST', 'admin/collection-points/p1/approve'):
            pending = false;
            return (200, {'message': 'Sugestão aprovada.', 'next': null});
          default:
            return (200, {'data': []});
        }
      },
    );

    container.read(routerProvider).go('/admin/approvals');
    await tester.pumpAndSettle();
    expect(find.text('[EXEMPLO] Ponto sugerido'), findsOneWidget);

    await tester.tap(find.text('[EXEMPLO] Ponto sugerido'));
    await tester.pumpAndSettle();
    expect(find.text('Avaliar sugestão'), findsOneWidget);
    expect(find.byKey(const ValueKey('fake-map')), findsOneWidget);
    expect(find.text('APROVAR'), findsOneWidget);

    await tester.tap(find.text('APROVAR'));
    await tester.pumpAndSettle();

    final approve = adapter.requests.singleWhere(
      (r) => r.path == 'admin/collection-points/p1/approve',
    );
    // Sem correções, o corpo vai vazio.
    expect(approve.body, isEmpty);
    expect(find.text('Nenhuma sugestão aguardando aprovação.'), findsOneWidget);
  });

  testWidgets('recusar exige motivo e envia a explicação', (tester) async {
    final (container, adapter) = await _boot(
      tester,
      token: 'tok',
      handler: (r) => switch ((r.method, r.path)) {
        ('GET', 'me') => (200, _me(permissions: ['collection_points.review'])),
        ('GET', 'admin/collection-points/p1') => (200, {'data': _point()}),
        ('POST', 'admin/collection-points/p1/reject') => (
          200,
          {'message': 'Sugestão recusada.', 'next': null},
        ),
        _ => (200, {'data': []}),
      },
    );
    container.read(routerProvider).go('/admin/approvals');
    await tester.pumpAndSettle();
    container.read(routerProvider).push('/admin/approvals/p1');
    await tester.pumpAndSettle();

    await tester.tap(find.text('RECUSAR'));
    await tester.pumpAndSettle();
    expect(find.text('Recusar sugestão'), findsOneWidget);
    // "Local não encontrado" vem marcado, com a explicação pré-preenchida.
    await tester.tap(find.text('RECUSAR').last);
    await tester.pumpAndSettle();

    final reject = adapter.requests.singleWhere(
      (r) => r.path == 'admin/collection-points/p1/reject',
    );
    expect((reject.body as Map)['reason_code'], 'not_found');
    expect(
      (reject.body as Map)['comment'],
      'Não encontramos este local no endereço informado.',
    );
  });
}
