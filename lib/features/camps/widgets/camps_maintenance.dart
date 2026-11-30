import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:localization/localization.dart';
import 'package:work_hu/app/framework/api_exception.dart';
import 'package:work_hu/app/platform/adaptive.dart';
import 'package:work_hu/app/widgets/base_form_field.dart';
import 'package:work_hu/app/widgets/base_text_from_field.dart';
import 'package:work_hu/features/camps/data/model/camp_model.dart';
import 'package:work_hu/features/camps/provider/camps_provider.dart';
import 'package:work_hu/features/season/provider/seasons_list_provider.dart';
import 'package:work_hu/features/utils.dart';

/// Admin → Camps: creates a camp ([camp] null) or edits one: season, name, camp and finance check dates and the
/// four fees. A registration's default price is the Brunstad plus the local fee of the person's age band.
/// Pops true when saved.
class CampEditDialog extends ConsumerStatefulWidget {
  const CampEditDialog({super.key, this.camp, this.seasonYear});

  final CampModel? camp;

  /// The season of a new camp (the list's season filter).
  final int? seasonYear;

  @override
  ConsumerState<CampEditDialog> createState() => _CampEditDialogState();
}

class _CampEditDialogState extends ConsumerState<CampEditDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _u18Brunstad = TextEditingController();
  final _u18Local = TextEditingController();
  final _o18Brunstad = TextEditingController();
  final _o18Local = TextEditingController();
  late int _seasonYear;
  DateTime? _campDate;
  DateTime? _financeCheckDate;
  bool _saving = false;

  bool get _isNew => widget.camp?.id == null;

  @override
  void initState() {
    super.initState();
    final camp = widget.camp;
    _seasonYear = camp?.season?.seasonYear.toInt() ?? widget.seasonYear ?? DateTime.now().year;
    _name.text = camp?.campName ?? "";
    _u18Brunstad.text = "${camp?.u18BrunstadFee ?? 0}";
    _u18Local.text = "${camp?.u18LocalFee ?? 0}";
    _o18Brunstad.text = "${camp?.o18BrunstadFee ?? 0}";
    _o18Local.text = "${camp?.o18LocalFee ?? 0}";
    _campDate = camp?.campDate;
    _financeCheckDate = camp?.financeCheckDate;
  }

  @override
  void dispose() {
    for (final c in [_name, _u18Brunstad, _u18Local, _o18Brunstad, _o18Local]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pick(DateTime? current, void Function(DateTime) set) async {
    final picked = await pickDate(
      context: context,
      initialDate: current ?? DateTime(_seasonYear, DateTime.now().month, DateTime.now().day),
      firstDate: DateTime(_seasonYear - 2),
      lastDate: DateTime(_seasonYear + 2, 12, 31),
    );
    if (picked != null) setState(() => set(picked));
  }

  int _fee(TextEditingController c) => int.tryParse(c.text.trim()) ?? 0;

  static final _date = DateFormat("yyyy-MM-dd");

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_name.text.trim().isEmpty || _campDate == null || _financeCheckDate == null) {
      showApiError("camp_maintenance_missing".i18n());
      return;
    }
    final seasons = ref.read(seasonsListProvider).value ?? const [];
    final season = seasons.where((s) => s.seasonYear == _seasonYear).firstOrNull;
    final data = <String, dynamic>{
      if (!_isNew) "id": widget.camp!.id,
      // A season that doesn't exist yet (next year's) is created by the backend from its year
      "season": season == null ? {"seasonYear": _seasonYear} : {"id": season.id, "seasonYear": _seasonYear},
      "campName": _name.text.trim(),
      "campDate": _date.format(_campDate!),
      "financeCheckDate": _date.format(_financeCheckDate!),
      "u18BrunstadFee": _fee(_u18Brunstad),
      "u18LocalFee": _fee(_u18Local),
      "o18BrunstadFee": _fee(_o18Brunstad),
      "o18LocalFee": _fee(_o18Local),
    };
    setState(() => _saving = true);
    try {
      final repo = ref.read(campsRepoProvider);
      _isNew ? await repo.postCamp(data) : await repo.putCamp(data, widget.camp!.id!);
      if (mounted) context.pop(true);
    } on ApiException catch (e) {
      showApiError(e.message);
    } catch (_) {
      showApiError("api_unknown_error".i18n());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _feeField(String label, TextEditingController controller) => Expanded(
    child: BaseTextFormField(
      labelText: label,
      controller: controller,
      keyBoardType: TextInputType.number,
      inputFormatter: FilteringTextInputFormatter.digitsOnly,
    ),
  );

  Widget _dateField(String label, DateTime? value, VoidCallback onTap) => BaseLabeledField(
    labelText: label.i18n(),
    child: InkWell(
      onTap: onTap,
      child: InputDecorator(
        decoration: baseInputDecoration(Theme.of(context), suffixIcon: const Icon(Icons.calendar_today_outlined)),
        child: Text(value == null ? " " : Utils.dateTimeToDateOnlyString(value)),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final years = {...seasonYearChoices(), _seasonYear}.toList()..sort((a, b) => b.compareTo(a));
    final u18 = _fee(_u18Brunstad) + _fee(_u18Local);
    final o18 = _fee(_o18Brunstad) + _fee(_o18Local);
    return Dialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(icon: const Icon(Icons.close), onPressed: () => context.pop(false)),
          title: Text(
            (_isNew ? "maintenance_mode_create" : "maintenance_mode_edit").i18n(),
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          actions: [
            TextButton(onPressed: _saving ? null : _save, child: Text("camp_maintenance_save".i18n())),
          ],
        ),
        body: SingleChildScrollView(
          padding: EdgeInsets.all(8.sp),
          child: Form(
            key: _formKey,
            onChanged: () => setState(() {}),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BaseDropdownFormField<int>(
                  labelText: "camp_maintenance_season",
                  initialValue: _seasonYear,
                  items: [for (final y in years) DropdownMenuItem(value: y, child: Text("$y"))],
                  onChanged: (value) => setState(() => _seasonYear = value ?? _seasonYear),
                ),
                BaseTextFormField(labelText: "camp_maintenance_campName", controller: _name),
                _dateField("camp_maintenance_campDate", _campDate, () => _pick(_campDate, (d) => _campDate = d)),
                _dateField(
                  "camp_maintenance_financeCheckDate",
                  _financeCheckDate,
                  () => _pick(_financeCheckDate, (d) => _financeCheckDate = d),
                ),
                Row(
                  children: [
                    _feeField("camp_maintenance_u18_brunstad", _u18Brunstad),
                    _feeField("camp_maintenance_u18_local", _u18Local),
                  ],
                ),
                Row(
                  children: [
                    _feeField("camp_maintenance_o18_brunstad", _o18Brunstad),
                    _feeField("camp_maintenance_o18_local", _o18Local),
                  ],
                ),
                Padding(
                  padding: EdgeInsets.all(8.sp),
                  child: Text(
                    "camp_maintenance_price_info".i18n([
                      Utils.creditFormatting(u18),
                      Utils.creditFormatting(o18),
                      "$_seasonYear",
                    ]),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
