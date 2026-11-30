import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';
import 'package:work_hu/app/framework/api_exception.dart';
import 'package:work_hu/app/widgets/base_form_field.dart';
import 'package:work_hu/features/camps/provider/camps_provider.dart';
import 'package:work_hu/features/goal/data/model/camp_goal_plan.dart';
import 'package:work_hu/features/goal/provider/goal_provider.dart';
import 'package:work_hu/features/utils.dart';

/// Admin → Goals → "Goals from camps": a season's goals from its camp registrations (the sum of the prices of the
/// camps each person takes part in). Shows what would be created or changed first; applying it again later only
/// changes what changed since. Pops true when goals were written.
class CampGoalsDialog extends ConsumerStatefulWidget {
  const CampGoalsDialog({super.key});

  @override
  ConsumerState<CampGoalsDialog> createState() => _CampGoalsDialogState();
}

class _CampGoalsDialogState extends ConsumerState<CampGoalsDialog> {
  int _seasonYear = DateTime.now().year + 1;
  CampGoalPlan? _plan;
  bool _busy = false;
  bool _applied = false;

  static const _actions = ["CREATE", "UPDATE", "UNCHANGED", "NO_CAMPS"];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool apply = false}) async {
    setState(() => _busy = true);
    try {
      final repo = ref.read(goalRepoProvider);
      final plan = apply ? await repo.applyGoalsFromCamps(_seasonYear) : await repo.previewGoalsFromCamps(_seasonYear);
      if (mounted) {
        setState(() {
          _plan = plan;
          _applied |= plan.applied;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _plan = null);
      showApiError(e.message);
    } catch (_) {
      showApiError("api_unknown_error".i18n());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _goalText(CampGoalChange c) {
    String money(num? v) => v == null ? "–" : Utils.creditFormatting(v);
    return switch (c.action) {
      "CREATE" => money(c.newGoal),
      "UPDATE" => "${money(c.currentGoal)} → ${money(c.newGoal)}",
      "NO_CAMPS" => money(c.currentGoal),
      _ => money(c.newGoal),
    };
  }

  @override
  Widget build(BuildContext context) {
    final plan = _plan;
    final toWrite = plan == null || plan.applied ? 0 : plan.count("CREATE") + plan.count("UPDATE");
    return Dialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(icon: const Icon(Icons.close), onPressed: () => context.pop(_applied)),
          title: Text("camp_goals_title".i18n(), style: const TextStyle(fontWeight: FontWeight.w800)),
          actions: [
            if (toWrite > 0)
              TextButton(
                onPressed: _busy ? null : () => _load(apply: true),
                child: Text("camp_goals_apply".i18n([toWrite.toString()])),
              ),
          ],
        ),
        body: ListView(
          padding: EdgeInsets.all(8.sp),
          children: [
            BaseDropdownFormField<int>(
              labelText: "camp_maintenance_season",
              initialValue: _seasonYear,
              items: [for (final y in seasonYearChoices()) DropdownMenuItem(value: y, child: Text("$y"))],
              onChanged: (y) {
                if (y == null) return;
                setState(() => _seasonYear = y);
                _load();
              },
            ),
            Padding(
              padding: EdgeInsets.all(8.sp),
              child: Text("camp_goals_info".i18n(), style: Theme.of(context).textTheme.bodySmall),
            ),
            if (_busy && plan == null) const Center(child: CircularProgressIndicator.adaptive()),
            if (plan != null) ...[
              if (plan.applied)
                Padding(
                  padding: EdgeInsets.all(8.sp),
                  child: Text("camp_goals_done".i18n(), style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              Wrap(
                spacing: 8.sp,
                children: [
                  for (final a in _actions) Chip(label: Text("${"camp_goals_action_$a".i18n()}: ${plan.count(a)}")),
                ],
              ),
              for (final a in _actions)
                if (plan.changes.any((c) => c.action == a)) ...[
                  Padding(
                    padding: EdgeInsets.only(top: 12.sp, bottom: 4.sp),
                    child: Text("camp_goals_action_$a".i18n(), style: Theme.of(context).textTheme.titleMedium),
                  ),
                  for (final c in plan.changes.where((c) => c.action == a))
                    ListTile(
                      dense: true,
                      title: Text(c.name ?? "#${c.userId}"),
                      subtitle: Text("MyShare ${c.myShareId ?? '–'} · ${"camp_goals_camps".i18n([c.camps.toString()])}"),
                      trailing: Text(_goalText(c)),
                    ),
                ],
            ],
          ],
        ),
      ),
    );
  }
}
