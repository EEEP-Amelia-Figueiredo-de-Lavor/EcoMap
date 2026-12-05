import 'package:flutter/widgets.dart';

import '../../../core/map/geo.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';

/// Categoria de resíduo (`waste_categories`).
class WasteCategory {
  const WasteCategory({
    required this.uuid,
    required this.name,
    required this.slug,
    required this.colorHex,
    required this.iconKey,
    this.description,
    this.disposalGuidance,
    this.healthRiskNotes,
    this.hazardLevel = 'low',
    this.sortOrder = 0,
    this.isActive = true,
    this.pointsCount,
  });

  final String uuid;
  final String name;
  final String slug;
  final String colorHex;
  final String iconKey;
  final String? description;
  final String? disposalGuidance;
  final String? healthRiskNotes;
  final String hazardLevel;
  final int sortOrder;
  final bool isActive;
  final int? pointsCount;

  Color get color => AppColors.fromHex(colorHex);

  factory WasteCategory.fromJson(Json json) => WasteCategory(
    uuid: json['uuid'] as String,
    name: json['name'] as String? ?? '',
    slug: json['slug'] as String? ?? '',
    colorHex: json['color_hex'] as String? ?? '#005909',
    iconKey: json['icon_key'] as String? ?? 'other',
    description: json['description'] as String?,
    disposalGuidance: json['disposal_guidance'] as String?,
    healthRiskNotes: json['health_risk_notes'] as String?,
    hazardLevel: json['hazard_level'] as String? ?? 'low',
    sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
    isActive: json['is_active'] != false,
    pointsCount: (json['points_count'] as num?)?.toInt(),
  );
}

/// Categoria aceita por um ponto, com a condição opcional do vínculo.
class PointCategory {
  const PointCategory({
    required this.uuid,
    required this.name,
    required this.slug,
    required this.colorHex,
    required this.iconKey,
    this.conditions,
  });

  final String uuid;
  final String name;
  final String slug;
  final String colorHex;
  final String iconKey;
  final String? conditions;

  Color get color => AppColors.fromHex(colorHex);

  factory PointCategory.fromJson(Json json) => PointCategory(
    uuid: json['uuid'] as String,
    name: json['name'] as String? ?? '',
    slug: json['slug'] as String? ?? '',
    colorHex: json['color_hex'] as String? ?? '#005909',
    iconKey: json['icon_key'] as String? ?? 'other',
    conditions: json['conditions'] as String?,
  );

  Json toPayload() => {
    'uuid': uuid,
    if (conditions != null && conditions!.trim().isNotEmpty)
      'conditions': conditions!.trim(),
  };
}

class Address {
  const Address({
    this.street,
    this.number,
    this.complement,
    this.neighborhood,
    this.city,
    this.state,
    this.postalCode,
    this.formatted = '',
  });

  final String? street;
  final String? number;
  final String? complement;
  final String? neighborhood;
  final String? city;
  final String? state;
  final String? postalCode;
  final String formatted;

  /// "Bairro, Cidade" para listas.
  String get short =>
      [neighborhood, city].where((e) => e != null && e.isNotEmpty).join(', ');

  factory Address.fromJson(Json? json) {
    if (json == null) return const Address();
    return Address(
      street: json['street'] as String?,
      number: json['number'] as String?,
      complement: json['complement'] as String?,
      neighborhood: json['neighborhood'] as String?,
      city: json['city'] as String?,
      state: json['state'] as String?,
      postalCode: json['postal_code'] as String?,
      formatted: json['formatted'] as String? ?? '',
    );
  }
}

class Schedule {
  const Schedule({
    required this.weekday,
    required this.opensAt,
    required this.closesAt,
  });

  /// 0 = domingo … 6 = sábado.
  final int weekday;
  final String opensAt;
  final String closesAt;

  factory Schedule.fromJson(Json json) => Schedule(
    weekday: (json['weekday'] as num).toInt(),
    opensAt: json['opens_at'] as String,
    closesAt: json['closes_at'] as String,
  );

  Json toPayload() => {
    'weekday': weekday,
    'opens_at': opensAt,
    'closes_at': closesAt,
  };

  @override
  bool operator ==(Object other) =>
      other is Schedule &&
      other.weekday == weekday &&
      other.opensAt == opensAt &&
      other.closesAt == closesAt;

  @override
  int get hashCode => Object.hash(weekday, opensAt, closesAt);
}

/// Situação de funcionamento calculada pelo backend (fuso de São Paulo).
class OpeningStatus {
  const OpeningStatus({required this.state, required this.label});

  /// `open`, `closed` ou `unknown` (sem horário).
  final String state;
  final String label;

  bool get isOpen => state == 'open';

  factory OpeningStatus.fromJson(Json? json) => OpeningStatus(
    state: json?['state'] as String? ?? 'unknown',
    label: json?['label'] as String? ?? 'Horário não informado',
  );
}

/// Tipos de local (enum `PointType` do backend).
class PointTypes {
  const PointTypes._();

  static const labels = <String, String>{
    'ecoponto': 'Ecoponto',
    'cooperative': 'Cooperativa de reciclagem',
    'retail': 'Comércio',
    'pharmacy': 'Farmácia',
    'health_facility': 'Unidade de saúde',
    'company': 'Empresa',
    'public_agency': 'Órgão público',
    'other': 'Outro',
  };
}

/// Ponto de coleta ativo (mapa público).
class CollectionPoint {
  const CollectionPoint({
    required this.uuid,
    required this.name,
    required this.pointType,
    required this.pointTypeLabel,
    required this.address,
    required this.position,
    this.description,
    this.phone,
    this.email,
    this.website,
    this.distanceM,
    this.categories = const [],
    this.schedules = const [],
    this.openingStatus,
  });

  final String uuid;
  final String name;
  final String pointType;
  final String pointTypeLabel;
  final Address address;
  final GeoPoint position;
  final String? description;
  final String? phone;
  final String? email;
  final String? website;
  final int? distanceM;
  final List<PointCategory> categories;
  final List<Schedule> schedules;
  final OpeningStatus? openingStatus;

  factory CollectionPoint.fromJson(Json json) {
    final type = json['point_type'] is Map
        ? Map<String, dynamic>.from(json['point_type'] as Map)
        : const <String, dynamic>{};
    return CollectionPoint(
      uuid: json['uuid'] as String,
      name: json['name'] as String? ?? '',
      pointType: type['value'] as String? ?? 'other',
      pointTypeLabel: type['label'] as String? ?? '',
      address: Address.fromJson(
        json['address'] is Map
            ? Map<String, dynamic>.from(json['address'] as Map)
            : null,
      ),
      position: GeoPoint(
        (json['latitude'] as num).toDouble(),
        (json['longitude'] as num).toDouble(),
      ),
      description: json['description'] as String?,
      phone: json['phone'] as String?,
      email: json['email'] as String?,
      website: json['website'] as String?,
      distanceM: (json['distance_m'] as num?)?.toInt(),
      categories: [
        for (final c in (json['categories'] as List? ?? const []))
          PointCategory.fromJson(Map<String, dynamic>.from(c as Map)),
      ],
      schedules: [
        for (final s in (json['schedules'] as List? ?? const []))
          Schedule.fromJson(Map<String, dynamic>.from(s as Map)),
      ],
      openingStatus: json['opening_status'] is Map
          ? OpeningStatus.fromJson(
              Map<String, dynamic>.from(json['opening_status'] as Map),
            )
          : null,
    );
  }
}

/// Sugestão do próprio usuário ("Minhas sugestões").
class Suggestion {
  const Suggestion({
    required this.uuid,
    required this.name,
    required this.statusValue,
    required this.statusLabel,
    required this.isOnMap,
    required this.address,
    required this.position,
    this.description,
    this.pointTypeLabel = '',
    this.phone,
    this.website,
    this.categories = const [],
    this.schedules = const [],
    this.rejectionReason,
    this.rejectionComment,
    this.createdAt,
    this.reviewedAt,
  });

  final String uuid;
  final String name;
  final String statusValue;
  final String statusLabel;
  final bool isOnMap;
  final Address address;
  final GeoPoint position;
  final String? description;
  final String pointTypeLabel;
  final String? phone;
  final String? website;
  final List<PointCategory> categories;
  final List<Schedule> schedules;
  final String? rejectionReason;
  final String? rejectionComment;
  final DateTime? createdAt;
  final DateTime? reviewedAt;

  bool get isPending => statusValue == 'pending';
  bool get isRejected => statusValue == 'rejected';

  factory Suggestion.fromJson(Json json) {
    final status = Map<String, dynamic>.from(json['status'] as Map);
    final type = json['point_type'] is Map
        ? Map<String, dynamic>.from(json['point_type'] as Map)
        : const <String, dynamic>{};
    final rejection = json['rejection'] is Map
        ? Map<String, dynamic>.from(json['rejection'] as Map)
        : null;
    return Suggestion(
      uuid: json['uuid'] as String,
      name: json['name'] as String? ?? '',
      statusValue: status['value'] as String? ?? 'pending',
      statusLabel: status['label'] as String? ?? '',
      isOnMap: json['is_on_map'] == true,
      address: Address.fromJson(
        json['address'] is Map
            ? Map<String, dynamic>.from(json['address'] as Map)
            : null,
      ),
      position: GeoPoint(
        (json['latitude'] as num).toDouble(),
        (json['longitude'] as num).toDouble(),
      ),
      description: json['description'] as String?,
      pointTypeLabel: type['label'] as String? ?? '',
      phone: json['phone'] as String?,
      website: json['website'] as String?,
      categories: [
        for (final c in (json['categories'] as List? ?? const []))
          PointCategory.fromJson(Map<String, dynamic>.from(c as Map)),
      ],
      schedules: [
        for (final s in (json['schedules'] as List? ?? const []))
          Schedule.fromJson(Map<String, dynamic>.from(s as Map)),
      ],
      rejectionReason: rejection?['reason'] as String?,
      rejectionComment: rejection?['comment'] as String?,
      createdAt: Dates.parse(json['created_at']),
      reviewedAt: Dates.parse(json['reviewed_at']),
    );
  }
}
