import 'package:ecomap/app/router.dart';
import 'package:ecomap/app/routes.dart';
import 'package:ecomap/core/map/geo.dart';
import 'package:ecomap/core/network/paginated.dart';
import 'package:ecomap/core/utils/formatters.dart';
import 'package:ecomap/core/widgets/password_requirements.dart';
import 'package:ecomap/features/auth/domain/user.dart';
import 'package:ecomap/features/auth/presentation/session.dart';
import 'package:ecomap/features/suggestions/presentation/point_form.dart';
import 'package:flutter_test/flutter_test.dart';

AppUser _user({
  bool admin = false,
  bool twoFactor = false,
  bool mustChange = false,
  bool verified = true,
}) => AppUser(
  uuid: 'u1',
  name: 'Pessoa Exemplo',
  email: 'pessoa@example.com',
  emailVerified: verified,
  isAdmin: admin,
  twoFactorEnabled: twoFactor,
  mustChangePassword: mustChange,
  status: 'active',
);

SessionState _signedIn(AppUser u, {bool justRegistered = false}) =>
    SessionState(
      status: SessionStatus.signedIn,
      user: u,
      justRegistered: justRegistered,
    );

void main() {
  group('CPF', () {
    test('valida dígitos verificadores', () {
      expect(isValidCpf('529.982.247-25'), isTrue);
      expect(isValidCpf('52998224725'), isTrue);
      expect(isValidCpf('529.982.247-24'), isFalse);
      expect(isValidCpf('111.111.111-11'), isFalse);
      expect(isValidCpf('123'), isFalse);
    });

    test('formata e reconhece CPF', () {
      expect(formatCpf('52998224725'), '529.982.247-25');
      expect(looksLikeCpf('529.982.247-25'), isTrue);
      expect(looksLikeCpf('pessoa@example.com'), isFalse);
    });
  });

  test('política de senha: tamanho mínimo, letras e números', () {
    expect(PasswordPolicy.valid('abc12345', 8), isTrue);
    expect(PasswordPolicy.valid('abcdefgh', 8), isFalse);
    expect(PasswordPolicy.valid('12345678', 8), isFalse);
    expect(PasswordPolicy.valid('abc123', 8), isFalse);
    expect(PasswordPolicy.valid('abcdefghij12', 12), isTrue);
  });

  group('GeoBounds', () {
    const big = GeoBounds(south: -25, west: -50, north: -21, east: -46);

    test('limita a área a 1,5° mantendo o centro', () {
      final c = big.clampSpan(1.5);
      expect(c.latSpan, closeTo(1.5, 1e-9));
      expect(c.lngSpan, closeTo(1.5, 1e-9));
      expect((c.north + c.south) / 2, closeTo(-23, 1e-9));
      expect((c.east + c.west) / 2, closeTo(-48, 1e-9));
    });

    test('não altera áreas dentro do limite', () {
      const small = GeoBounds(
        south: -23.6,
        west: -46.7,
        north: -23.5,
        east: -46.6,
      );
      expect(small.clampSpan(1.5), small);
    });

    test('bbox no formato da API', () {
      const b = GeoBounds(south: -23.6, west: -46.7, north: -23.5, east: -46.6);
      expect(b.toQuery(), '-23.600000,-46.700000,-23.500000,-46.600000');
    });

    test('distância entre pontos (haversine)', () {
      const a = GeoPoint(-23.5505, -46.6333);
      const b = GeoPoint(-23.5605, -46.6333);
      expect(a.distanceTo(b), closeTo(1112, 5));
    });
  });

  test('Paginated lê data e meta do Laravel', () {
    final p = Paginated.fromJson({
      'data': [
        {'v': 1},
        {'v': 2},
      ],
      'meta': {'current_page': 1, 'last_page': 3, 'total': 30},
    }, (j) => j['v'] as int);
    expect(p.items, [1, 2]);
    expect(p.hasMore, isTrue);
    expect(p.total, 30);
  });

  group('PointDraft', () {
    test('rejeita horários sobrepostos e invertidos', () {
      final d = PointDraft();
      d.schedules[1] = [
        ScheduleSlot('08:00', '12:00'),
        ScheduleSlot('11:00', '17:00'),
      ];
      expect(d.scheduleError(), contains('sobrepor'));
      d.schedules[1] = [ScheduleSlot('12:00', '08:00')];
      expect(d.scheduleError(), contains('depois da abertura'));
      d.schedules[1] = [
        ScheduleSlot('08:00', '12:00'),
        ScheduleSlot('13:00', '17:00'),
      ];
      expect(d.scheduleError(), isNull);
      d.dispose();
    });

    test(
      'gera o corpo da API (site com https, sem horários se desconhecido)',
      () {
        final d = PointDraft()
          ..position = const GeoPoint(-23.5, -46.6)
          ..unknownSchedule = true;
        d.name.text = ' [EXEMPLO] Ponto ';
        d.street.text = 'Rua Exemplo';
        d.city.text = 'Cidade';
        d.state.text = 'sp';
        d.website.text = 'example.com';
        d.schedules[2] = [ScheduleSlot('08:00', '17:00')];
        final body = d.toPayload();
        expect(body['name'], '[EXEMPLO] Ponto');
        expect(body['state'], 'SP');
        expect(body['website'], 'https://example.com');
        expect(body['schedules'], isEmpty);
        expect(body['latitude'], -23.5);
        d.dispose();
      },
    );
  });

  group('redirecionamento por sessão', () {
    test('carregando vai para o splash', () {
      expect(
        redirectFor(
          const SessionState(status: SessionStatus.loading),
          Routes.home,
        ),
        Routes.splash,
      );
    });

    test('deslogado só acessa rotas públicas', () {
      const s = SessionState(status: SessionStatus.signedOut);
      expect(redirectFor(s, Routes.home), Routes.login);
      expect(redirectFor(s, Routes.admin), Routes.login);
      expect(redirectFor(s, Routes.register), isNull);
      expect(redirectFor(s, Routes.login), isNull);
    });

    test('troca de senha obrigatória bloqueia o resto', () {
      final s = _signedIn(_user(mustChange: true));
      expect(redirectFor(s, Routes.home), Routes.forcePassword);
      expect(redirectFor(s, Routes.forcePassword), isNull);
    });

    test('recém-cadastrado sem e-mail confirmado vai para a verificação', () {
      final s = _signedIn(_user(verified: false), justRegistered: true);
      expect(redirectFor(s, Routes.login), Routes.verifyEmail);
      expect(redirectFor(s, Routes.home), isNull);
    });

    test('logado não volta ao login', () {
      expect(redirectFor(_signedIn(_user()), Routes.login), Routes.home);
    });

    test('área administrativa exige perfil e 2FA', () {
      expect(redirectFor(_signedIn(_user()), Routes.admin), Routes.profile);
      expect(
        redirectFor(_signedIn(_user(admin: true)), '${Routes.admin}/users'),
        '${Routes.twoFactorSetup}?admin=1',
      );
      expect(
        redirectFor(
          _signedIn(_user(admin: true, twoFactor: true)),
          Routes.admin,
        ),
        isNull,
      );
    });
  });
}
