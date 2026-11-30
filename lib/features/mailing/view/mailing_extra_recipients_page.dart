import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:localization/localization.dart';
import 'package:work_hu/app/framework/api_exception.dart';
import 'package:work_hu/app/platform/adaptive.dart';
import 'package:work_hu/app/widgets/base_container.dart';
import 'package:work_hu/features/mailing/data/model/mailing_models.dart';
import 'package:work_hu/features/mailing/view/mailing_page.dart';

final mailingExtraRecipientsProvider = FutureProvider.autoDispose<List<MailingExtraRecipientModel>>(
  (ref) => ref.read(mailingRepoProvider).getExtraRecipients(),
);

/// Admin → Mailing → Other recipients: addresses outside the app that get every mailing next to the members. Several
/// can be pasted at once (commas, semicolons, spaces or new lines); the server checks them and says which were listed
/// already or are no address.
class MailingExtraRecipientsPage extends ConsumerStatefulWidget {
  const MailingExtraRecipientsPage({super.key});

  @override
  ConsumerState<MailingExtraRecipientsPage> createState() => _MailingExtraRecipientsPageState();
}

class _MailingExtraRecipientsPageState extends ConsumerState<MailingExtraRecipientsPage> {
  final _addresses = TextEditingController();
  final _name = TextEditingController();
  bool _busy = false;

  /// What the last add said about addresses it didn't add.
  List<String> _notes = const [];

  @override
  void dispose() {
    _addresses.dispose();
    _name.dispose();
    super.dispose();
  }

  void _changed() {
    ref.invalidate(mailingExtraRecipientsProvider);
    ref.invalidate(mailingRecipientsProvider);
  }

  Future<void> _add() async {
    final text = _addresses.text.trim();
    if (text.isEmpty) return;
    setState(() => _busy = true);
    try {
      final name = _name.text.trim();
      final result = await ref.read(mailingRepoProvider).addExtraRecipients(text, name.isEmpty ? null : name);
      _changed();
      if (!mounted) return;
      setState(() {
        _notes = [
          if (result.alreadyListed.isNotEmpty) "mailing_extra_already".i18n([result.alreadyListed.join(", ")]),
          if (result.invalid.isNotEmpty) "mailing_extra_invalid".i18n([result.invalid.join(", ")]),
        ];
        if (result.invalid.isEmpty) {
          _addresses.clear();
          _name.clear();
        } else {
          // keep only what needs fixing in the field
          _addresses.text = result.invalid.join("\n");
        }
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("mailing_extra_added".i18n(["${result.added}"]))));
    } on ApiException catch (e) {
      showApiError(e.message);
    } catch (_) {
      showApiError("api_unknown_error".i18n());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(MailingExtraRecipientModel recipient) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AdaptiveAlertDialog(
        title: Text("mailing_extra_remove".i18n()),
        content: Text("mailing_extra_remove_question".i18n([recipient.email])),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: Text("base_cancel".i18n())),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text("mailing_extra_remove".i18n()),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(mailingRepoProvider).removeExtraRecipient(recipient.id);
      _changed();
    } on ApiException catch (e) {
      showApiError(e.message);
    } catch (_) {
      showApiError("api_unknown_error".i18n());
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final recipients = ref.watch(mailingExtraRecipientsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text("mailing_extra_title".i18n(), style: const TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: ListView(
        padding: EdgeInsets.all(16.sp),
        children: [
          Text("mailing_extra_hint".i18n(), style: theme.textTheme.bodyMedium),
          SizedBox(height: 16.sp),
          BaseContainer(
            padding: EdgeInsets.all(16.sp),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _addresses,
                  minLines: 2,
                  maxLines: 6,
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: "mailing_extra_addresses".i18n(),
                    hintText: "mailing_extra_addresses_hint".i18n(),
                  ),
                ),
                SizedBox(height: 8.sp),
                TextField(
                  controller: _name,
                  maxLength: 100,
                  decoration: InputDecoration(labelText: "mailing_extra_name".i18n(), counterText: ""),
                ),
                SizedBox(height: 12.sp),
                FilledButton.icon(
                  onPressed: _busy ? null : _add,
                  icon: const Icon(Icons.person_add_alt),
                  label: Text("mailing_extra_add".i18n()),
                ),
                for (final note in _notes) ...[
                  SizedBox(height: 8.sp),
                  Text(note, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error)),
                ],
              ],
            ),
          ),
          SizedBox(height: 16.sp),
          recipients.when(
            loading: () => const Center(child: CircularProgressIndicator.adaptive()),
            error: (error, _) => Text(error is ApiException ? error.message : "api_unknown_error".i18n()),
            data: (list) => list.isEmpty
                ? Padding(
                    padding: EdgeInsets.symmetric(vertical: 16.sp),
                    child: Text("mailing_extra_empty".i18n(), textAlign: TextAlign.center),
                  )
                : BaseContainer(
                    padding: EdgeInsets.symmetric(vertical: 4.sp),
                    child: Column(
                      children: [
                        for (final r in list)
                          ListTile(
                            leading: const Icon(Icons.alternate_email),
                            title: Text(r.email),
                            subtitle: r.name == null ? null : Text(r.name!),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline),
                              tooltip: "mailing_extra_remove".i18n(),
                              onPressed: () => _remove(r),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
