import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:localization/localization.dart';
import 'package:work_hu/app/framework/base_components/base_page_components/base_list_page.dart';
import 'package:work_hu/app/framework/base_components/paged_list/paged_list_page.dart';
import 'package:work_hu/app/widgets/base_filter_chip.dart';
import 'package:work_hu/app/widgets/base_list_item.dart';
import 'package:work_hu/features/camps/provider/camps_provider.dart';
import 'package:work_hu/features/user_camps/data/model/user_camp_model.dart';
import 'package:work_hu/features/user_camps/widgets/camp_import_dialog.dart';
import 'package:work_hu/features/user_camps/widgets/user_camp_dialog.dart';
import 'package:work_hu/features/utils.dart';

import '../providers/users_camps_provider.dart';

/// Admin → Camp registrations (`CAMP_MANAGE`): who goes to which camp of a season and at what price; add, edit,
/// delete, and import a CSV of `myShareId, campId` rows.
class UserCampsPage extends BaseListPage {
  const UserCampsPage({super.key, super.title = "admin_camp_registrations"});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() {
    return UserCampPageState();
  }
}

class UserCampPageState extends PagedListPageState<UserCampsPage, UserCampModel, int, UserCampDataNotifier> {
  @override
  get provider => userCampDataProvider;

  @override
  Widget buildListTile(UserCampModel item, int index) {
    return BaseListTile(
      isLast: index == items.length - 1,
      index: index,
      onTap: () => _open(item),
      title: Text(item.userModel.getFullName()),
      subtitle: Text(
        "${item.campModel.campName ?? ""}${item.participates ? "" : " · ${"user_camp_not_participating".i18n()}"}",
      ),
      trailing: Text(Utils.creditFormatting(item.price)),
    );
  }

  @override
  List<BaseFilterChip> buildFilterLayout(BuildContext context, WidgetRef ref) {
    final year = state.query.filter;
    return [
      ModalBottomFilterChip<int>(
        label: "camps_filter_season",
        labelValue: (y) => y?.toString(),
        initialValue: year,
        showDelete: false,
        children: seasonYearChoices(),
        title: (y) => Text("$y"),
        onItemSelected: (y) => notifier.setFilter(y),
        onDeleted: () {},
      ),
    ];
  }

  @override
  List<Widget> buildHeaderLayout(BuildContext context, WidgetRef ref) => [
    ActionChip(
      avatar: const Icon(Icons.upload_file),
      label: Text("camp_import_button".i18n()),
      onPressed: () async {
        if (await importCampRegistrations(context)) notifier.reload();
      },
    ),
  ];

  @override
  bool canDelete(UserCampModel item) => true;

  @override
  void onDelete(UserCampModel item) => notifier.deleteUserCamp(item.id!);

  @override
  buildFloatingActionButton(BuildContext context, WidgetRef ref) {
    return FloatingActionButton(onPressed: () => _open(null), child: const Icon(Icons.add));
  }

  Future<void> _open(UserCampModel? userCamp) async {
    final saved = await showDialog<bool>(
      barrierDismissible: false,
      context: context,
      builder: (context) => UserCampDialog(userCamp: userCamp, seasonYear: state.query.filter),
    );
    if (saved == true) notifier.reload();
  }
}
