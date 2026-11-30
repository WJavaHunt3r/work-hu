import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:localization/localization.dart';
import 'package:work_hu/app/framework/base_components/base_page_components/base_list_page.dart';
import 'package:work_hu/app/framework/base_components/paged_list/paged_list_page.dart';
import 'package:work_hu/app/widgets/base_filter_chip.dart';
import 'package:work_hu/app/widgets/base_list_item.dart';
import 'package:work_hu/features/camps/data/model/camp_model.dart';
import 'package:work_hu/features/camps/data/model/camp_filter.dart';
import 'package:work_hu/features/camps/provider/camps_provider.dart';
import 'package:work_hu/features/camps/widgets/camps_maintenance.dart';
import 'package:work_hu/features/utils.dart';

/// Admin → Camps (`CAMP_MANAGE`): the camps of a season (this year by default, next year's are set up from here).
class CampPage extends BaseListPage {
  const CampPage({super.key, super.title = "admin_camps"});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() {
    return CampPageState();
  }
}

class CampPageState extends PagedListPageState<CampPage, CampModel, CampFilter, CampDataNotifier> {
  @override
  Widget buildListTile(CampModel item, int index) {
    final u18 = (item.u18BrunstadFee ?? 0) + (item.u18LocalFee ?? 0);
    final o18 = (item.o18BrunstadFee ?? 0) + (item.o18LocalFee ?? 0);
    return BaseListTile(
      isLast: index == items.length - 1,
      index: index,
      onTap: () => _openMaintenance(item),
      title: Text(item.campName ?? ""),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (item.campDate != null) Text(Utils.dateTimeToDateOnlyString(item.campDate)),
          Text("camps_o18_fee".i18n([Utils.creditFormatting(o18)])),
          Text("camps_u18_fee".i18n([Utils.creditFormatting(u18)])),
        ],
      ),
    );
  }

  @override
  List<BaseFilterChip> buildFilterLayout(BuildContext context, WidgetRef ref) {
    final filter = state.query.filter;
    return [
      ModalBottomFilterChip<int>(
        label: "camps_filter_season",
        labelValue: (year) => year?.toString(),
        initialValue: filter.seasonYear,
        showDelete: false,
        children: seasonYearChoices(),
        title: (year) => Text("$year"),
        onItemSelected: (year) => notifier.setFilter(filter.copyWith(seasonYear: year)),
        onDeleted: () {},
      ),
    ];
  }

  /// The backend refuses camps with registrations (409) and says so.
  @override
  bool canDelete(CampModel item) => true;

  @override
  void onDelete(CampModel item) => notifier.deleteCamp(item.id!);

  @override
  get provider => campsDataProvider;

  @override
  buildFloatingActionButton(BuildContext context, WidgetRef ref) {
    return FloatingActionButton(onPressed: () => _openMaintenance(null), child: const Icon(Icons.add));
  }

  Future<void> _openMaintenance(CampModel? camp) async {
    final saved = await showDialog<bool>(
      barrierDismissible: false,
      context: context,
      builder: (context) => CampEditDialog(camp: camp, seasonYear: state.query.filter.seasonYear),
    );
    if (saved == true) notifier.reload();
  }
}
