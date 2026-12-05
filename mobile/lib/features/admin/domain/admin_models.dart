import 'package:flutter/widgets.dart';

import '../../../core/map/geo.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../map/domain/models.dart';
import '../../profile/data/account_repository.dart';

Json _map(dynamic v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

int _int(dynamic v) => v is num ? v.toInt() : 0;

class AdminDashboard {
  const AdminDashboard({
    this.pendingSuggestions = 0,
    this.users = 0,
    this.activePoints = 0,
    this.publishedContents = 0,
  });

  final int pendingSuggestions;
  final int users;
  final int activePoints;
  final int publishedContents;

  factory AdminDashboard.fromJson(Json json) => AdminDashboard(
    pendingSuggestions: _int(json['pending_suggestions']),
    users: _int(json['users']),
    activePoints: _int(json['active_points']),
    publishedContents: _int(json['published_contents']),
  );
}

class CategoryStat {
  const CategoryStat(this.name, this.color, this.iconKey, this.activePoints);

  final String name;
  final Color color;
  final String iconKey;
  final int activePoints;
}

class AdminStatistics {
  const AdminStatistics({
    required this.byCategory,
    required this.byCity,
    required this.received,
    required this.approved,
    required this.rejected,
    required this.reasons,
    required this.contentsPublished,
    required this.contentsDraft,
  });

  final List<CategoryStat> byCategory;
  final List<(String, int)> byCity;
  final int received;
  final int approved;
  final int rejected;
  final List<(String, int)> reasons;
  final int contentsPublished;
  final int contentsDraft;

  factory AdminStatistics.fromJson(Json json) {
    final last = _map(json['suggestions_last_30_days']);
    final contents = _map(json['contents']);
    return AdminStatistics(
      byCategory: [
        for (final c in (json['points_by_category'] as List? ?? []))
          CategoryStat(
            _map(c)['name'] as String? ?? '',
            AppColors.fromHex(_map(c)['color_hex'] as String?),
            _map(c)['icon_key'] as String? ?? 'other',
            _int(_map(c)['active_points']),
          ),
      ],
      byCity: [
        for (final c in (json['points_by_city'] as List? ?? []))
          (
            '${_map(c)['city']} - ${_map(c)['state']}',
            _int(_map(c)['active_points']),
          ),
      ],
      received: _int(last['received']),
      approved: _int(last['approved']),
      rejected: _int(last['rejected']),
      reasons: [
        for (final r in (json['rejection_reasons'] as List? ?? []))
          (_map(r)['label'] as String? ?? '', _int(_map(r)['total'])),
      ],
      contentsPublished: _int(contents['published']),
      contentsDraft: _int(contents['draft']),
    );
  }
}

class ReviewEntry {
  const ReviewEntry({
    this.previousStatus,
    required this.newStatus,
    this.reason,
    this.comment,
    this.duplicateName,
    this.reviewer,
    this.createdAt,
  });

  final String? previousStatus;
  final String newStatus;
  final String? reason;
  final String? comment;
  final String? duplicateName;
  final String? reviewer;
  final DateTime? createdAt;

  factory ReviewEntry.fromJson(Json json) => ReviewEntry(
    previousStatus: json['previous_status'] as String?,
    newStatus: json['new_status'] as String? ?? '',
    reason: json['reason'] as String?,
    comment: json['comment'] as String?,
    duplicateName: _map(json['duplicate_of'])['name'] as String?,
    reviewer: json['reviewer'] as String?,
    createdAt: Dates.parse(json['created_at']),
  );
}

class Submitter {
  const Submitter({
    required this.name,
    required this.emailMasked,
    this.memberSince,
    this.total,
    this.approved,
    this.rejected,
  });

  final String name;
  final String emailMasked;
  final DateTime? memberSince;
  final int? total;
  final int? approved;
  final int? rejected;

  factory Submitter.fromJson(Json json) {
    final stats = json['suggestions'] is Map ? _map(json['suggestions']) : null;
    return Submitter(
      name: json['name'] as String? ?? '',
      emailMasked: json['email_masked'] as String? ?? '',
      memberSince: Dates.parse(json['member_since']),
      total: stats == null ? null : _int(stats['total']),
      approved: stats == null ? null : _int(stats['approved']),
      rejected: stats == null ? null : _int(stats['rejected']),
    );
  }
}

/// Ponto na visão administrativa (qualquer situação).
class AdminPoint {
  const AdminPoint({
    required this.uuid,
    required this.name,
    required this.pointType,
    required this.pointTypeLabel,
    required this.status,
    required this.statusLabel,
    required this.address,
    required this.position,
    this.description,
    this.phone,
    this.email,
    this.website,
    this.isSuggestion = false,
    this.possibleDuplicate = false,
    this.distanceM,
    this.categories = const [],
    this.schedules = const [],
    this.submitter,
    this.reviews = const [],
    this.createdAt,
    this.reviewedAt,
    this.updatedAt,
  });

  final String uuid;
  final String name;
  final String pointType;
  final String pointTypeLabel;
  final String status;
  final String statusLabel;
  final Address address;
  final GeoPoint position;
  final String? description;
  final String? phone;
  final String? email;
  final String? website;
  final bool isSuggestion;
  final bool possibleDuplicate;
  final int? distanceM;
  final List<PointCategory> categories;
  final List<Schedule> schedules;
  final Submitter? submitter;
  final List<ReviewEntry> reviews;
  final DateTime? createdAt;
  final DateTime? reviewedAt;
  final DateTime? updatedAt;

  bool get isPending => status == 'pending';

  factory AdminPoint.fromJson(Json json) => AdminPoint(
    uuid: json['uuid'] as String,
    name: json['name'] as String? ?? '',
    pointType: _map(json['point_type'])['value'] as String? ?? 'other',
    pointTypeLabel: _map(json['point_type'])['label'] as String? ?? '',
    status: _map(json['status'])['value'] as String? ?? '',
    statusLabel: _map(json['status'])['label'] as String? ?? '',
    address: Address.fromJson(_map(json['address'])),
    position: GeoPoint(
      (json['latitude'] as num).toDouble(),
      (json['longitude'] as num).toDouble(),
    ),
    description: json['description'] as String?,
    phone: json['phone'] as String?,
    email: json['email'] as String?,
    website: json['website'] as String?,
    isSuggestion: json['is_suggestion'] == true,
    possibleDuplicate: json['possible_duplicate'] == true,
    distanceM: (json['distance_m'] as num?)?.toInt(),
    categories: [
      for (final c in (json['categories'] as List? ?? []))
        PointCategory.fromJson(_map(c)),
    ],
    schedules: [
      for (final s in (json['schedules'] as List? ?? []))
        Schedule.fromJson(_map(s)),
    ],
    submitter: json['submitted_by'] is Map
        ? Submitter.fromJson(_map(json['submitted_by']))
        : null,
    reviews: [
      for (final r in (json['reviews'] as List? ?? []))
        ReviewEntry.fromJson(_map(r)),
    ],
    createdAt: Dates.parse(json['created_at']),
    reviewedAt: Dates.parse(json['reviewed_at']),
    updatedAt: Dates.parse(json['updated_at']),
  );
}

/// Resposta de aprovar/recusar: mensagem + próxima pendente.
class ReviewOutcome {
  const ReviewOutcome({
    required this.message,
    this.nextUuid,
    this.nextName,
    this.nextCreatedAt,
  });

  final String message;
  final String? nextUuid;
  final String? nextName;
  final DateTime? nextCreatedAt;

  factory ReviewOutcome.fromJson(Json json) {
    final next = json['next'] is Map ? _map(json['next']) : null;
    return ReviewOutcome(
      message: json['message'] as String? ?? '',
      nextUuid: next?['uuid'] as String?,
      nextName: next?['name'] as String?,
      nextCreatedAt: Dates.parse(next?['created_at']),
    );
  }
}

class AdminUser {
  const AdminUser({
    required this.uuid,
    required this.name,
    required this.email,
    required this.emailVerified,
    this.cpfMasked,
    this.phone,
    required this.status,
    required this.statusLabel,
    this.roleId,
    this.roleName,
    this.roleIsSystem = false,
    required this.twoFactorEnabled,
    this.lastLoginAt,
    this.createdAt,
    this.devicesCount,
  });

  final String uuid;
  final String name;
  final String email;
  final bool emailVerified;
  final String? cpfMasked;
  final String? phone;
  final String status;
  final String statusLabel;
  final int? roleId;
  final String? roleName;
  final bool roleIsSystem;
  final bool twoFactorEnabled;
  final DateTime? lastLoginAt;
  final DateTime? createdAt;
  final int? devicesCount;

  bool get isAdmin => roleId != null;
  bool get suspended => status == 'suspended';

  factory AdminUser.fromJson(Json json) {
    final role = json['role'] is Map ? _map(json['role']) : null;
    return AdminUser(
      uuid: json['uuid'] as String,
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      emailVerified: json['email_verified'] == true,
      cpfMasked: json['cpf_masked'] as String?,
      phone: json['phone'] as String?,
      status: _map(json['status'])['value'] as String? ?? 'active',
      statusLabel: _map(json['status'])['label'] as String? ?? '',
      roleId: (role?['id'] as num?)?.toInt(),
      roleName: role?['name'] as String?,
      roleIsSystem: role?['is_system'] == true,
      twoFactorEnabled: json['two_factor_enabled'] == true,
      lastLoginAt: Dates.parse(json['last_login_at']),
      createdAt: Dates.parse(json['created_at']),
      devicesCount: (json['devices_count'] as num?)?.toInt(),
    );
  }
}

class AdminUserDetail {
  const AdminUserDetail({
    required this.user,
    required this.consents,
    required this.suggestions,
    required this.isLastSystemAdmin,
  });

  final AdminUser user;
  final List<Consent> consents;
  final List<Suggestion> suggestions;
  final bool isLastSystemAdmin;

  factory AdminUserDetail.fromJson(Json json) => AdminUserDetail(
    user: AdminUser.fromJson(_map(json['data'])),
    consents: [
      for (final c in (json['consents'] as List? ?? []))
        Consent.fromJson(_map(c)),
    ],
    suggestions: [
      for (final s in (json['suggestions'] as List? ?? []))
        Suggestion.fromJson(_map(s)),
    ],
    isLastSystemAdmin: json['is_last_system_admin'] == true,
  );
}

class AdminRole {
  const AdminRole({
    required this.id,
    required this.name,
    this.description,
    required this.isSystem,
    required this.permissions,
    required this.usersCount,
  });

  final int id;
  final String name;
  final String? description;
  final bool isSystem;
  final Set<String> permissions;
  final int usersCount;

  factory AdminRole.fromJson(Json json) => AdminRole(
    id: _int(json['id']),
    name: json['name'] as String? ?? '',
    description: json['description'] as String?,
    isSystem: json['is_system'] == true,
    permissions: {for (final p in (json['permissions'] as List? ?? [])) '$p'},
    usersCount: _int(json['users_count']),
  );
}

class PermissionInfo {
  const PermissionInfo({
    required this.slug,
    required this.group,
    required this.description,
  });

  final String slug;
  final String group;
  final String description;

  factory PermissionInfo.fromJson(Json json) => PermissionInfo(
    slug: json['slug'] as String,
    group: json['group'] as String? ?? '',
    description: json['description'] as String? ?? '',
  );
}

class ActivityLog {
  const ActivityLog({
    required this.id,
    this.actorName,
    this.actorEmail,
    required this.action,
    this.entityType,
    this.changes,
    this.ipAddress,
    this.userAgent,
    this.createdAt,
  });

  final int id;
  final String? actorName;
  final String? actorEmail;
  final String action;
  final String? entityType;
  final Object? changes;
  final String? ipAddress;
  final String? userAgent;
  final DateTime? createdAt;

  factory ActivityLog.fromJson(Json json) {
    final actor = json['actor'] is Map ? _map(json['actor']) : null;
    return ActivityLog(
      id: _int(json['id']),
      actorName: actor?['name'] as String?,
      actorEmail: actor?['email_masked'] as String?,
      action: json['action'] as String? ?? '',
      entityType: json['entity_type'] as String?,
      changes: json['changes'],
      ipAddress: json['ip_address'] as String?,
      userAgent: json['user_agent'] as String?,
      createdAt: Dates.parse(json['created_at']),
    );
  }
}

class SettingItem {
  const SettingItem({
    required this.key,
    required this.group,
    required this.label,
    required this.type,
    this.min,
    this.max,
    required this.value,
  });

  final String key;
  final String group;
  final String label;
  final String type;
  final int? min;
  final int? max;
  final Object? value;

  factory SettingItem.fromJson(Json json) => SettingItem(
    key: json['key'] as String,
    group: json['group'] as String? ?? '',
    label: json['label'] as String? ?? '',
    type: json['type'] as String? ?? 'int',
    min: (json['min'] as num?)?.toInt(),
    max: (json['max'] as num?)?.toInt(),
    value: json['value'],
  );
}

/// Rótulos dos enums do backend usados nas telas administrativas.
class AdminLabels {
  const AdminLabels._();

  static const pointStatus = {
    'pending': 'Em avaliação',
    'active': 'Ativo',
    'inactive': 'Inativo',
    'rejected': 'Recusado',
  };

  static const rejectionReasons = {
    'duplicate': 'Local duplicado',
    'not_found': 'Local não encontrado',
    'wrong_categories': 'Não aceita os resíduos informados',
    'insufficient_info': 'Informações insuficientes',
    'other': 'Outro',
  };

  /// Explicação pré-preenchida conforme o motivo (igual ao backend).
  static const rejectionDefaults = {
    'duplicate': 'Este local já está no mapa.',
    'not_found': 'Não encontramos este local no endereço informado.',
    'wrong_categories': 'Este local não aceita os resíduos informados.',
    'insufficient_info':
        'As informações enviadas não foram suficientes para confirmar o local.',
    'other': '',
  };

  static const hazardLevels = {
    'none': 'Nenhum',
    'low': 'Baixo',
    'medium': 'Médio',
    'high': 'Alto',
  };

  static const contentStatus = {
    'draft': 'Rascunho',
    'published': 'Publicado',
    'archived': 'Arquivado',
  };

  static const userStatus = {'active': 'Ativo', 'suspended': 'Suspenso'};

  static const settingGroups = {
    'points': 'Sugestões de pontos',
    'map': 'Mapa',
    'retention': 'Prazos de retenção',
    'legal': 'Textos legais',
  };
}
