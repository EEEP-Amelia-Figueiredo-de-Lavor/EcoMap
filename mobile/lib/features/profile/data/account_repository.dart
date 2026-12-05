import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/paginated.dart';
import '../../../core/providers.dart';
import '../../../core/utils/dates.dart';
import '../../auth/domain/user.dart';

class Device {
  const Device({
    required this.uuid,
    required this.name,
    this.lastUsedAt,
    this.createdAt,
    required this.isCurrent,
  });

  final String uuid;
  final String name;
  final DateTime? lastUsedAt;
  final DateTime? createdAt;
  final bool isCurrent;

  factory Device.fromJson(Json json) => Device(
    uuid: json['uuid'] as String,
    name: json['name'] as String? ?? '',
    lastUsedAt: Dates.parse(json['last_used_at']),
    createdAt: Dates.parse(json['created_at']),
    isCurrent: json['is_current'] == true,
  );
}

class Consent {
  const Consent({
    required this.type,
    required this.label,
    required this.optional,
    required this.granted,
    this.documentVersion,
    this.grantedAt,
  });

  final String type;
  final String label;
  final bool optional;
  final bool granted;
  final String? documentVersion;
  final DateTime? grantedAt;

  factory Consent.fromJson(Json json) => Consent(
    type: json['type'] as String,
    label: json['label'] as String? ?? '',
    optional: json['optional'] == true,
    granted: json['granted'] == true,
    documentVersion: json['document_version'] as String?,
    grantedAt: Dates.parse(json['granted_at']),
  );
}

class TwoFactorSetup {
  const TwoFactorSetup({required this.secret, required this.otpauthUrl});

  final String secret;
  final String otpauthUrl;
}

/// Resultado de uma ação: mensagem do servidor + usuário atualizado.
class AccountResult {
  const AccountResult(this.message, [this.user]);

  final String message;
  final AppUser? user;
}

class AccountRepository {
  AccountRepository(this._api);

  final ApiClient _api;

  AccountResult _result(Json json) => AccountResult(
    json['message'] as String? ?? '',
    json['user'] is Map
        ? AppUser.fromJson(Map<String, dynamic>.from(json['user'] as Map))
        : null,
  );

  Future<AccountResult> updateProfile(Map<String, dynamic> data) async =>
      _result(await _api.patch('me', data: data));

  Future<AccountResult> changePassword({
    required String current,
    required String password,
    required String confirmation,
  }) async => _result(
    await _api.put(
      'me/password',
      data: {
        'current_password': current,
        'password': password,
        'password_confirmation': confirmation,
      },
    ),
  );

  Future<String> deleteAccount(String password) async =>
      (await _api.delete('me', data: {'password': password}))['message']
          as String? ??
      '';

  Future<void> confirmPassword(String password) =>
      _api.post('me/confirm-password', data: {'password': password});

  Future<List<Consent>> consents() async =>
      parseList(await _api.get('me/consents'), Consent.fromJson);

  Future<List<Consent>> setConsent(String type, bool granted) async =>
      parseList(
        await _api.patch('me/consents/$type', data: {'granted': granted}),
        Consent.fromJson,
      );

  Future<List<Device>> devices() async =>
      parseList(await _api.get('me/devices'), Device.fromJson);

  Future<void> disconnectDevice(String uuid) => _api.delete('me/devices/$uuid');

  Future<String> disconnectOthers() async =>
      (await _api.delete('me/devices'))['message'] as String? ?? '';

  Future<TwoFactorSetup> startTwoFactor() async {
    final json = await _api.post('me/two-factor');
    return TwoFactorSetup(
      secret: json['secret'] as String,
      otpauthUrl: json['otpauth_url'] as String,
    );
  }

  Future<List<String>> confirmTwoFactor(String code) async {
    final json = await _api.post('me/two-factor/confirm', data: {'code': code});
    return [for (final c in (json['recovery_codes'] as List? ?? [])) '$c'];
  }

  Future<void> disableTwoFactor(String password) =>
      _api.delete('me/two-factor', data: {'password': password});

  Future<List<String>> regenerateRecoveryCodes() async {
    final json = await _api.post('me/two-factor/recovery-codes');
    return [for (final c in (json['recovery_codes'] as List? ?? [])) '$c'];
  }
}

final accountRepositoryProvider = Provider<AccountRepository>(
  (ref) => AccountRepository(ref.watch(apiClientProvider)),
);

final devicesProvider = FutureProvider.autoDispose<List<Device>>(
  (ref) => ref.watch(accountRepositoryProvider).devices(),
);

final consentsProvider = FutureProvider.autoDispose<List<Consent>>(
  (ref) => ref.watch(accountRepositoryProvider).consents(),
);
