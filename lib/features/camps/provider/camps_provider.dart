import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:work_hu/app/framework/api_exception.dart';
import 'package:work_hu/app/framework/base_components/paged_list/list_query.dart';
import 'package:work_hu/app/framework/base_components/paged_list/paged_list_notifier.dart';
import 'package:work_hu/app/framework/base_components/paged_list/paged_state.dart';
import 'package:work_hu/app/framework/base_components/paginated_response.dart';
import 'package:work_hu/features/camps/data/api/camps_api.dart';
import 'package:work_hu/features/camps/data/model/camp_filter.dart';
import 'package:work_hu/features/camps/data/model/camp_model.dart';
import 'package:work_hu/features/camps/data/repository/camp_repository.dart';

final campsApiProvider = Provider<CampApi>((ref) => CampApi());

final campsRepoProvider = Provider<CampRepository>((ref) => CampRepository(ref.read(campsApiProvider)));

final campsDataProvider = StateNotifierProvider.autoDispose<CampDataNotifier, PagedState<CampModel, CampFilter>>(
  (ref) => CampDataNotifier(ref.read(campsRepoProvider)),
);

/// The camps of one season, for the registration form's camp picker.
final seasonCampsProvider = FutureProvider.autoDispose.family<List<CampModel>, int>((ref, seasonYear) async {
  final page = await ref.read(campsRepoProvider).getCamps(ListQuery(filter: CampFilter(seasonYear: seasonYear), size: 200));
  return page.content;
});

/// The years offered by the season filters: last year, this year and next year (next year's camps and goals are
/// set up before it starts).
List<int> seasonYearChoices() {
  final year = DateTime.now().year;
  return [year + 1, year, year - 1];
}

class CampDataNotifier extends PagedListNotifier<CampModel, CampFilter> {
  // No explicit sort: camps have no user to sort by, so the server's default order applies.
  CampDataNotifier(this.campsRepository) : super(ListQuery(filter: CampFilter(seasonYear: DateTime.now().year)));

  final CampRepository campsRepository;

  @override
  Future<PaginatedResponse<CampModel>> fetch(ListQuery<CampFilter> query, int page) =>
      campsRepository.getCamps(query, page: page);

  /// Refused (409) while the camp has registrations; the backend's reason is shown.
  Future<void> deleteCamp(num campId) async {
    await executeApiCall(
      () => campsRepository.deleteCamp(campId),
      onSuccess: (_) async => removeItems((camp) => camp.id == campId),
      onError: (message) async => showApiError(message),
    );
  }
}
