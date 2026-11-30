import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';
import 'package:work_hu/app/framework/api_exception.dart';
import 'package:work_hu/features/user_camps/data/model/camp_import_result.dart';
import 'package:work_hu/features/user_camps/providers/users_camps_provider.dart';
import 'package:work_hu/features/utils.dart';

/// Picks a CSV of `myShareId, campId` rows (header optional; comma, semicolon or tab) and opens the preview.
/// Pops nothing; returns true when registrations were created.
Future<bool> importCampRegistrations(BuildContext context) async {
  final picked = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['csv', 'txt']);
  if (picked.isEmpty || !context.mounted) return false;
  final csv = utf8.decode(await picked.first.readAsBytes(), allowMalformed: true);
  if (!context.mounted) return false;
  final created = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => CampImportDialog(csv: csv),
  );
  return created == true;
}

/// Asks the backend what the file would do (dry run), shows it, and imports on confirmation. Safe to repeat:
/// registrations that already exist are skipped.
class CampImportDialog extends ConsumerStatefulWidget {
  const CampImportDialog({super.key, required this.csv});

  final String csv;

  @override
  ConsumerState<CampImportDialog> createState() => _CampImportDialogState();
}

class _CampImportDialogState extends ConsumerState<CampImportDialog> {
  CampImportResult? _result;
  bool _busy = true;

  static const _statuses = ["CREATE", "DUPLICATE", "UNKNOWN_USER", "UNKNOWN_CAMP", "INVALID"];

  @override
  void initState() {
    super.initState();
    _run(dryRun: true);
  }

  Future<void> _run({required bool dryRun}) async {
    setState(() => _busy = true);
    try {
      final result = await ref.read(userCampRepoProvider).importUserCamps(widget.csv, dryRun: dryRun);
      if (mounted) setState(() => _result = result);
    } on ApiException catch (e) {
      showApiError(e.message);
      if (mounted && _result == null) context.pop(false);
    } catch (_) {
      showApiError("api_unknown_error".i18n());
      if (mounted && _result == null) context.pop(false);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _rowText(CampImportRow row) {
    final who = row.name ?? "MyShare ${row.myShareId ?? '?'}";
    final camp = row.campName ?? "#${row.campId ?? '?'}";
    final price = row.price == null ? "" : " · ${Utils.creditFormatting(row.price!)}";
    final age = row.status == "CREATE" ? (row.under18 ? " · U18" : " · O18") : "";
    final birth = row.noBirthDate ? " · ${"camp_import_no_birth_date".i18n()}" : "";
    return "$who – $camp$price$age$birth";
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final applied = result != null && !result.dryRun;
    return Dialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(icon: const Icon(Icons.close), onPressed: () => context.pop(applied)),
          title: Text("camp_import_title".i18n(), style: const TextStyle(fontWeight: FontWeight.w800)),
          actions: [
            if (result != null && result.dryRun && result.count("CREATE") > 0)
              TextButton(
                onPressed: _busy ? null : () => _run(dryRun: false),
                child: Text("camp_import_confirm".i18n([result.count("CREATE").toString()])),
              ),
          ],
        ),
        body: result == null
            ? const Center(child: CircularProgressIndicator.adaptive())
            : ListView(
                padding: EdgeInsets.all(8.sp),
                children: [
                  if (applied)
                    Padding(
                      padding: EdgeInsets.all(8.sp),
                      child: Text(
                        "camp_import_done".i18n([result.created.toString()]),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  Wrap(
                    spacing: 8.sp,
                    children: [
                      for (final s in _statuses)
                        Chip(label: Text("${"camp_import_status_$s".i18n()}: ${result.count(s)}")),
                    ],
                  ),
                  for (final s in _statuses)
                    if (result.rows.any((r) => r.status == s)) ...[
                      Padding(
                        padding: EdgeInsets.only(top: 12.sp, bottom: 4.sp),
                        child: Text(
                          "camp_import_status_$s".i18n(),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      for (final row in result.rows.where((r) => r.status == s))
                        ListTile(
                          dense: true,
                          leading: Text("${row.line}."),
                          title: Text(s == "INVALID" ? row.text : _rowText(row)),
                        ),
                    ],
                ],
              ),
      ),
    );
  }
}
