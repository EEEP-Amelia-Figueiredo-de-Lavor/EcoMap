import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/paginated.dart';
import '../../../core/providers.dart';
import '../../map/domain/models.dart';

class SuggestionRepository {
  SuggestionRepository(this._api);

  final ApiClient _api;

  Future<Paginated<Suggestion>> mine({int page = 1}) async =>
      Paginated.fromJson(
        await _api.get(
          'me/collection-point-suggestions',
          query: {'page': page},
        ),
        Suggestion.fromJson,
      );

  Future<Suggestion> show(String uuid) async => Suggestion.fromJson(
    dataOf(await _api.get('me/collection-point-suggestions/$uuid')),
  );

  Future<Suggestion> create(Map<String, dynamic> payload) async =>
      Suggestion.fromJson(
        dataOf(
          await _api.post('me/collection-point-suggestions', data: payload),
        ),
      );
}

final suggestionRepositoryProvider = Provider<SuggestionRepository>(
  (ref) => SuggestionRepository(ref.watch(apiClientProvider)),
);

final suggestionDetailProvider = FutureProvider.autoDispose
    .family<Suggestion, String>(
      (ref, uuid) => ref.watch(suggestionRepositoryProvider).show(uuid),
    );
