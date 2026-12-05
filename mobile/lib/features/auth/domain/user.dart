import '../../../core/network/api_client.dart';
import '../../../core/utils/dates.dart';

/// Usuário logado (`GET me`).
class AppUser {
  const AppUser({
    required this.uuid,
    required this.name,
    required this.email,
    required this.emailVerified,
    this.phone,
    this.cpfMasked,
    required this.isAdmin,
    this.roleName,
    this.roleIsSystem = false,
    this.permissions = const {},
    required this.twoFactorEnabled,
    required this.mustChangePassword,
    required this.status,
    this.createdAt,
    this.suggestionsCount = 0,
  });

  final String uuid;
  final String name;
  final String email;
  final bool emailVerified;
  final String? phone;
  final String? cpfMasked;
  final bool isAdmin;
  final String? roleName;
  final bool roleIsSystem;
  final Set<String> permissions;
  final bool twoFactorEnabled;
  final bool mustChangePassword;
  final String status;
  final DateTime? createdAt;
  final int suggestionsCount;

  String get firstName => name.trim().split(RegExp(r'\s+')).first;

  bool can(String permission) => permissions.contains(permission);

  /// Primeiro acesso do administrador: troca de senha e depois 2FA.
  bool get needsAdminTwoFactorSetup => isAdmin && !twoFactorEnabled;

  factory AppUser.fromJson(Json json) {
    final role = json['role'] is Map
        ? Map<String, dynamic>.from(json['role'] as Map)
        : null;
    return AppUser(
      uuid: json['uuid'] as String,
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      emailVerified: json['email_verified'] == true,
      phone: json['phone'] as String?,
      cpfMasked: json['cpf_masked'] as String?,
      isAdmin: json['is_admin'] == true,
      roleName: role?['name'] as String?,
      roleIsSystem: role?['is_system'] == true,
      permissions: {
        for (final p in (role?['permissions'] as List? ?? const [])) '$p',
      },
      twoFactorEnabled: json['two_factor_enabled'] == true,
      mustChangePassword: json['must_change_password'] == true,
      status: json['status'] as String? ?? 'active',
      createdAt: Dates.parse(json['created_at']),
      suggestionsCount: (json['suggestions_count'] as num?)?.toInt() ?? 0,
    );
  }
}
