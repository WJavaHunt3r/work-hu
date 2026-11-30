import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';
import 'package:work_hu/app/framework/api_exception.dart';
import 'package:work_hu/app/widgets/base_form_field.dart';
import 'package:work_hu/app/widgets/base_text_from_field.dart';
import 'package:work_hu/features/camps/provider/camps_provider.dart';
import 'package:work_hu/features/user_camps/data/model/user_camp_model.dart';
import 'package:work_hu/features/user_camps/providers/users_camps_provider.dart';
import 'package:work_hu/features/user_combo/data/model/user_combo_model.dart';
import 'package:work_hu/features/user_combo/view/user_combo.dart';

/// Admin → Camp registrations: registers a person for a camp of [seasonYear] ([userCamp] null) or edits a
/// registration (camp, price, takes part). An empty price on a new registration means the camp's fee for the
/// person's age band. Pops true when saved.
class UserCampDialog extends ConsumerStatefulWidget {
  const UserCampDialog({super.key, this.userCamp, required this.seasonYear});

  final UserCampModel? userCamp;
  final int seasonYear;

  @override
  ConsumerState<UserCampDialog> createState() => _UserCampDialogState();
}

class _UserCampDialogState extends ConsumerState<UserCampDialog> {
  final _user = TextEditingController();
  final _price = TextEditingController();
  num? _userId;
  num? _campId;
  bool _participates = true;
  bool _saving = false;

  bool get _isNew => widget.userCamp?.id == null;

  @override
  void initState() {
    super.initState();
    final userCamp = widget.userCamp;
    if (userCamp != null) {
      _userId = userCamp.userModel.id;
      _campId = userCamp.campModel.id;
      _price.text = "${userCamp.price}";
      _participates = userCamp.participates;
    }
  }

  @override
  void dispose() {
    _user.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_userId == null || _campId == null) {
      showApiError("user_camp_missing".i18n());
      return;
    }
    final price = int.tryParse(_price.text.trim());
    final data = <String, dynamic>{
      if (!_isNew) "id": widget.userCamp!.id,
      "user": {"id": _userId},
      "camp": {"id": _campId},
      "price": price,
      "participates": _participates,
    };
    setState(() => _saving = true);
    try {
      final repo = ref.read(userCampRepoProvider);
      _isNew ? await repo.postUserCamp(data) : await repo.putUserCamp(data, widget.userCamp!.id!);
      if (mounted) context.pop(true);
    } on ApiException catch (e) {
      showApiError(e.message);
    } catch (_) {
      showApiError("api_unknown_error".i18n());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final camps = ref.watch(seasonCampsProvider(widget.seasonYear));
    return Dialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(icon: const Icon(Icons.close), onPressed: () => context.pop(false)),
          title: Text(
            (_isNew ? "maintenance_mode_create" : "maintenance_mode_edit").i18n(),
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          actions: [TextButton(onPressed: _saving ? null : _save, child: Text("camp_maintenance_save".i18n()))],
        ),
        body: SingleChildScrollView(
          padding: EdgeInsets.all(8.sp),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_isNew)
                UserComboWidget(
                  controller: _user,
                  fldControl: "3",
                  labelText: "user_camp_user".i18n(),
                  onSuggestionSelected: (UserComboModel user) => setState(() => _userId = user.id),
                )
              else
                Padding(
                  padding: EdgeInsets.all(8.sp),
                  child: Text(widget.userCamp!.userModel.getFullName(), style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              camps.when(
                loading: () => const Center(child: CircularProgressIndicator.adaptive()),
                error: (_, _) => Text("api_unknown_error".i18n()),
                data: (list) => BaseDropdownFormField<num>(
                  labelText: "user_camp_camp",
                  initialValue: list.any((c) => c.id == _campId) ? _campId : null,
                  items: [
                    for (final c in list) DropdownMenuItem(value: c.id!, child: Text(c.campName ?? "")),
                  ],
                  onChanged: (value) => setState(() => _campId = value),
                ),
              ),
              BaseTextFormField(
                labelText: "user_camp_price",
                controller: _price,
                keyBoardType: TextInputType.number,
                inputFormatter: FilteringTextInputFormatter.digitsOnly,
              ),
              if (_isNew)
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8.sp),
                  child: Text("user_camp_price_info".i18n(), style: Theme.of(context).textTheme.bodySmall),
                ),
              SwitchListTile.adaptive(
                title: Text("user_camp_participates".i18n()),
                value: _participates,
                onChanged: (value) => setState(() => _participates = value),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
