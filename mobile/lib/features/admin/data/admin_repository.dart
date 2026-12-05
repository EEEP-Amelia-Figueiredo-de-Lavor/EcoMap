import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/paginated.dart';
import '../../../core/providers.dart';
import '../../auth/presentation/session.dart';
import '../../content/data/content_repository.dart';
import '../../map/domain/models.dart';
import '../domain/admin_models.dart';

/// Chamadas da área administrativa (`admin/...`). A proteção real é a da API;
/// o app só esconde o que o perfil não permite.
class AdminRepository {
  AdminRepository(this._api);

  final ApiClient _api;

  // Início e estatísticas
  Future<AdminDashboard> dashboard() async =>
      AdminDashboard.fromJson(dataOf(await _api.get('admin/dashboard')));

  Future<AdminStatistics> statistics() async =>
      AdminStatistics.fromJson(dataOf(await _api.get('admin/statistics')));

  // Pontos de coleta e aprovações
  Future<Paginated<AdminPoint>> points({
    String? status,
    String? search,
    String? category,
    String? city,
    String? pointType,
    bool? possibleDuplicate,
    String? from,
    String? to,
    bool suggestionsOnly = false,
    int page = 1,
  }) async => Paginated.fromJson(
    await _api.get(
      'admin/collection-points',
      query: {
        'status': status,
        'search': search,
        'category': category,
        'city': city,
        'point_type': pointType,
        'possible_duplicate': possibleDuplicate == true ? true : null,
        'suggestions_only': suggestionsOnly ? true : null,
        'from': from,
        'to': to,
        'page': page,
      },
    ),
    AdminPoint.fromJson,
  );

  Future<AdminPoint> point(String uuid) async => AdminPoint.fromJson(
    dataOf(await _api.get('admin/collection-points/$uuid')),
  );

  Future<List<AdminPoint>> nearby(String uuid) async => parseList(
    await _api.get('admin/collection-points/$uuid/nearby'),
    AdminPoint.fromJson,
  );

  Future<ReviewOutcome> approve(String uuid, Json corrections) async =>
      ReviewOutcome.fromJson(
        await _api.post(
          'admin/collection-points/$uuid/approve',
          data: corrections,
        ),
      );

  Future<ReviewOutcome> reject(
    String uuid, {
    required String reasonCode,
    required String comment,
    String? duplicateOf,
  }) async => ReviewOutcome.fromJson(
    await _api.post(
      'admin/collection-points/$uuid/reject',
      data: {
        'reason_code': reasonCode,
        'comment': comment,
        'duplicate_of': ?duplicateOf,
      },
    ),
  );

  Future<AdminPoint> createPoint(Json data) async => AdminPoint.fromJson(
    dataOf(await _api.post('admin/collection-points', data: data)),
  );

  Future<AdminPoint> updatePoint(String uuid, Json data) async =>
      AdminPoint.fromJson(
        dataOf(await _api.patch('admin/collection-points/$uuid', data: data)),
      );

  Future<void> deletePoint(String uuid) =>
      _api.delete('admin/collection-points/$uuid');

  Future<AdminPoint> activatePoint(String uuid) async => AdminPoint.fromJson(
    dataOf(await _api.post('admin/collection-points/$uuid/activate')),
  );

  Future<AdminPoint> deactivatePoint(String uuid) async => AdminPoint.fromJson(
    dataOf(await _api.post('admin/collection-points/$uuid/deactivate')),
  );

  // Categorias de resíduos
  Future<List<WasteCategory>> wasteCategories() async => parseList(
    await _api.get('admin/waste-categories'),
    WasteCategory.fromJson,
  );

  Future<WasteCategory> saveWasteCategory(String? uuid, Json data) async =>
      WasteCategory.fromJson(
        dataOf(
          uuid == null
              ? await _api.post('admin/waste-categories', data: data)
              : await _api.patch('admin/waste-categories/$uuid', data: data),
        ),
      );

  Future<void> deleteWasteCategory(String uuid) =>
      _api.delete('admin/waste-categories/$uuid');

  Future<void> reorderWasteCategories(List<String> uuids) =>
      _api.put('admin/waste-categories/order', data: {'order': uuids});

  // Categorias de conteúdo
  Future<List<ContentCategory>> contentCategories() async => parseList(
    await _api.get('admin/content-categories'),
    ContentCategory.fromJson,
  );

  Future<ContentCategory> saveContentCategory(String? slug, Json data) async =>
      ContentCategory.fromJson(
        dataOf(
          slug == null
              ? await _api.post('admin/content-categories', data: data)
              : await _api.patch('admin/content-categories/$slug', data: data),
        ),
      );

  Future<void> deleteContentCategory(String slug) =>
      _api.delete('admin/content-categories/$slug');

  // Conteúdos educativos
  Future<Paginated<EducationalContent>> contents({
    String? status,
    String? search,
    String? category,
    int page = 1,
  }) async => Paginated.fromJson(
    await _api.get(
      'admin/educational-contents',
      query: {
        'status': status,
        'search': search,
        'category': category,
        'page': page,
      },
    ),
    EducationalContent.fromJson,
  );

  Future<EducationalContent> content(String uuid) async =>
      EducationalContent.fromJson(
        dataOf(await _api.get('admin/educational-contents/$uuid')),
      );

  Future<EducationalContent> saveContent(String? uuid, Json data) async =>
      EducationalContent.fromJson(
        dataOf(
          uuid == null
              ? await _api.post('admin/educational-contents', data: data)
              : await _api.patch(
                  'admin/educational-contents/$uuid',
                  data: data,
                ),
        ),
      );

  Future<EducationalContent> setContentStatus(
    String uuid,
    String status,
  ) async => EducationalContent.fromJson(
    dataOf(
      await _api.post(
        'admin/educational-contents/$uuid/status',
        data: {'status': status},
      ),
    ),
  );

  Future<EducationalContent> uploadCover(String uuid, Object formData) async =>
      EducationalContent.fromJson(
        dataOf(
          await _api.post(
            'admin/educational-contents/$uuid/cover',
            data: formData,
          ),
        ),
      );

  Future<EducationalContent> removeCover(String uuid) async =>
      EducationalContent.fromJson(
        dataOf(await _api.delete('admin/educational-contents/$uuid/cover')),
      );

  Future<void> deleteContent(String uuid) =>
      _api.delete('admin/educational-contents/$uuid');

  // Usuários e administradores
  Future<Paginated<AdminUser>> users({
    String? search,
    String? status,
    String? type,
    int? roleId,
    bool? verified,
    int page = 1,
  }) async => Paginated.fromJson(
    await _api.get(
      'admin/users',
      query: {
        'search': search,
        'status': status,
        'type': type,
        'role_id': roleId,
        'verified': verified,
        'page': page,
      },
    ),
    AdminUser.fromJson,
  );

  Future<AdminUserDetail> user(String uuid) async =>
      AdminUserDetail.fromJson(await _api.get('admin/users/$uuid'));

  Future<String> suspendUser(String uuid, String reason) async => _message(
    await _api.post('admin/users/$uuid/suspend', data: {'reason': reason}),
  );

  Future<String> reactivateUser(String uuid, String reason) async => _message(
    await _api.post('admin/users/$uuid/reactivate', data: {'reason': reason}),
  );

  Future<String> grantRole(String uuid, int roleId) async => _message(
    await _api.put('admin/users/$uuid/role', data: {'role_id': roleId}),
  );

  Future<String> revokeRole(String uuid) async =>
      _message(await _api.delete('admin/users/$uuid/role'));

  Future<String> disconnectDevices(String uuid) async =>
      _message(await _api.delete('admin/users/$uuid/devices'));

  // Perfis e permissões
  Future<List<AdminRole>> roles() async =>
      parseList(await _api.get('admin/roles'), AdminRole.fromJson);

  Future<List<PermissionInfo>> permissions() async =>
      parseList(await _api.get('admin/permissions'), PermissionInfo.fromJson);

  Future<AdminRole> saveRole(int? id, Json data) async => AdminRole.fromJson(
    dataOf(
      id == null
          ? await _api.post('admin/roles', data: data)
          : await _api.patch('admin/roles/$id', data: data),
    ),
  );

  Future<void> deleteRole(int id) => _api.delete('admin/roles/$id');

  // Histórico e configurações
  Future<Paginated<ActivityLog>> activityLogs({
    String? action,
    String? entityType,
    String? adminUuid,
    String? from,
    String? to,
    int page = 1,
  }) async => Paginated.fromJson(
    await _api.get(
      'admin/activity-logs',
      query: {
        'action': action,
        'entity_type': entityType,
        'admin': adminUuid,
        'from': from,
        'to': to,
        'page': page,
      },
    ),
    ActivityLog.fromJson,
  );

  Future<List<SettingItem>> settings() async =>
      parseList(await _api.get('admin/settings'), SettingItem.fromJson);

  Future<String> saveSettings(Json values) async =>
      _message(await _api.put('admin/settings', data: {'settings': values}));

  String _message(Json json) => json['message'] as String? ?? '';
}

final adminRepositoryProvider = Provider<AdminRepository>(
  (ref) => AdminRepository(ref.watch(apiClientProvider)),
);

/// Indicadores do início da área administrativa (e o aviso no Início).
final adminDashboardProvider = FutureProvider.autoDispose<AdminDashboard>((
  ref,
) {
  final user = ref.watch(sessionProvider.select((s) => s.user));
  if (user == null || !user.isAdmin || !user.twoFactorEnabled) {
    return const AdminDashboard();
  }
  return ref.watch(adminRepositoryProvider).dashboard();
});
