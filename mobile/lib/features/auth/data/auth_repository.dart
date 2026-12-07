import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/providers.dart';
import '../domain/user.dart';

/// Resultado do login: token + usuário, ou desafio do 2FA (administradores
/// e cidadãos que ativaram a verificação em duas etapas).
class LoginResult {
  const LoginResult.success(this.token, this.user)
    : twoFactorRequired = false,
      challenge = null;

  const LoginResult.twoFactor(this.challenge)
    : twoFactorRequired = true,
      token = null,
      user = null;

  final bool twoFactorRequired;
  final String? challenge;
  final String? token;
  final AppUser? user;
}

/// Tentativa de login com senha errada (aparelho, IP e hora).
class FailedAttempt {
  const FailedAttempt({required this.device, required this.ip, this.at});

  factory FailedAttempt.fromJson(Map<String, dynamic> json) => FailedAttempt(
    device: (json['device_name'] as String?)?.trim().isNotEmpty == true
        ? json['device_name'] as String
        : 'Aparelho sem nome',
    ip: json['ip'] as String? ?? '—',
    at: DateTime.tryParse(json['at'] as String? ?? '')?.toLocal(),
  );

  final String device;
  final String ip;
  final DateTime? at;
}

class UnlockResult {
  const UnlockResult({required this.message, required this.attempts});

  final String message;
  final List<FailedAttempt> attempts;
}

class AuthRepository {
  AuthRepository(this._api, this._deviceName);

  final ApiClient _api;
  final String _deviceName;

  LoginResult _parseLogin(Json json) {
    if (json['two_factor_required'] == true) {
      return LoginResult.twoFactor(json['challenge'] as String);
    }
    return LoginResult.success(
      json['token'] as String,
      AppUser.fromJson(Map<String, dynamic>.from(json['user'] as Map)),
    );
  }

  Future<LoginResult> login(String identifier, String password) async =>
      _parseLogin(
        await _api.post(
          'auth/login',
          data: {
            'identifier': identifier.trim(),
            'password': password,
            'device_name': _deviceName,
          },
        ),
      );

  Future<LoginResult> twoFactorChallenge(
    String challenge, {
    String? code,
    String? recoveryCode,
  }) async => _parseLogin(
    await _api.post(
      'auth/two-factor-challenge',
      data: {
        'challenge': challenge,
        'code': ?code,
        if (recoveryCode != null) 'recovery_code': recoveryCode.trim(),
      },
    ),
  );

  Future<LoginResult> register({
    required String name,
    required String email,
    String? cpf,
    required String password,
    required String passwordConfirmation,
    required bool acceptTerms,
    required bool acceptPrivacy,
    required bool communications,
  }) async {
    final json = await _api.post(
      'auth/register',
      data: {
        'name': name.trim(),
        'email': email.trim(),
        if (cpf != null && cpf.trim().isNotEmpty) 'cpf': cpf.trim(),
        'password': password,
        'password_confirmation': passwordConfirmation,
        'accept_terms': acceptTerms,
        'accept_privacy': acceptPrivacy,
        'communications': communications,
        'device_name': _deviceName,
      },
    );
    return LoginResult.success(
      json['token'] as String,
      AppUser.fromJson(Map<String, dynamic>.from(json['user'] as Map)),
    );
  }

  Future<AppUser> me() async => AppUser.fromJson(
    Map<String, dynamic>.from((await _api.get('me'))['data'] as Map),
  );

  Future<void> logout() => _api.post('auth/logout');

  Future<AppUser> verifyEmail(String code) async {
    final json = await _api.post('auth/email/verify', data: {'code': code});
    return AppUser.fromJson(Map<String, dynamic>.from(json['user'] as Map));
  }

  Future<String> resendEmail() async =>
      (await _api.post('auth/email/resend'))['message'] as String? ?? '';

  Future<String> forgotPassword(String identifier) async =>
      (await _api.post(
            'auth/password/forgot',
            data: {'identifier': identifier.trim()},
          ))['message']
          as String? ??
      '';

  /// Pede o código de desbloqueio (a resposta é sempre a mesma).
  Future<String> requestUnlock(String identifier) async =>
      (await _api.post(
            'auth/unlock/request',
            data: {'identifier': identifier.trim()},
          ))['message']
          as String? ??
      '';

  /// Desbloqueia a conta e devolve as tentativas que causaram o bloqueio.
  Future<UnlockResult> unlock(String identifier, String code) async {
    final json = await _api.post(
      'auth/unlock',
      data: {'identifier': identifier.trim(), 'code': code},
    );
    return UnlockResult(
      message: json['message'] as String? ?? 'Conta desbloqueada.',
      attempts: [
        for (final a in (json['attempts'] as List? ?? const []))
          if (a is Map) FailedAttempt.fromJson(Map<String, dynamic>.from(a)),
      ],
    );
  }

  Future<String> resetPassword({
    required String identifier,
    required String code,
    required String password,
    required String confirmation,
  }) async =>
      (await _api.post(
            'auth/password/reset',
            data: {
              'identifier': identifier.trim(),
              'code': code,
              'password': password,
              'password_confirmation': confirmation,
            },
          ))['message']
          as String? ??
      '';
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(
    ref.watch(apiClientProvider),
    ref.watch(deviceNameProvider),
  ),
);
