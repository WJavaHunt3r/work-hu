import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';
import 'package:work_hu/app/framework/api_exception.dart';
import 'package:work_hu/app/widgets/base_container.dart';
import 'package:work_hu/features/tv/data/tv_login_api.dart';
import 'package:work_hu/app/widgets/home_leading.dart';

/// `/tv-login?code=...`: where the TV's QR code leads on the phone (the app, or the web app). Shows which TV is
/// waiting and lets the signed-in member sign it in with their account. Without a code (opened from the profile) the
/// code shown on the TV can be typed in.
class TvApprovePage extends StatefulWidget {
  const TvApprovePage({super.key, this.code, this.api});

  final String? code;

  /// For tests.
  final TvLoginApi? api;

  @override
  State<TvApprovePage> createState() => _TvApprovePageState();
}

enum _Step { enterCode, checking, confirm, done, problem }

class _TvApprovePageState extends State<TvApprovePage> {
  late final TvLoginApi _api = widget.api ?? TvLoginApi();
  final _codeField = TextEditingController();
  _Step _step = _Step.enterCode;
  TvWaiting? _waiting;
  String? _problem;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final code = widget.code?.trim() ?? '';
    if (code.isNotEmpty) _check(code);
  }

  @override
  void dispose() {
    _codeField.dispose();
    super.dispose();
  }

  static String _clean(String code) => code.replaceAll(RegExp('[^A-Za-z0-9]'), '').toUpperCase();

  Future<void> _check(String code) async {
    setState(() {
      _step = _Step.checking;
      _problem = null;
    });
    try {
      final waiting = await guardApi(() => _api.waiting(_clean(code)));
      if (mounted) {
        setState(() {
          _waiting = waiting;
          _step = _Step.confirm;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _fail(e.message));
    } catch (_) {
      if (mounted) setState(() => _fail("api_unknown_error".i18n()));
    }
  }

  void _fail(String message) {
    _problem = message;
    _step = _Step.problem;
  }

  Future<void> _approve() async {
    final waiting = _waiting;
    if (waiting == null) return;
    setState(() => _busy = true);
    try {
      await guardApi(() => _api.approve(waiting.userCode));
      if (mounted) setState(() => _step = _Step.done);
    } on ApiException catch (e) {
      if (mounted) setState(() => _fail(e.message));
    } catch (_) {
      if (mounted) setState(() => _fail("api_unknown_error".i18n()));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _shown(String code) => code.length == 8 ? '${code.substring(0, 4)}-${code.substring(4)}' : code;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: homeLeading(context),
        title: Text("tv_login_title".i18n(), style: const TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: ListView(
        padding: EdgeInsets.all(16.sp),
        children: [
          Icon(Icons.tv, size: 64.sp, color: theme.colorScheme.primary),
          SizedBox(height: 16.sp),
          BaseContainer(padding: EdgeInsets.all(20.sp), child: _content(theme)),
        ],
      ),
    );
  }

  Widget _content(ThemeData theme) {
    switch (_step) {
      case _Step.checking:
        return const Center(child: CircularProgressIndicator.adaptive());
      case _Step.enterCode:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text("tv_login_enter_hint".i18n(), style: theme.textTheme.bodyMedium),
            SizedBox(height: 16.sp),
            TextField(
              controller: _codeField,
              textCapitalization: TextCapitalization.characters,
              autocorrect: false,
              maxLength: 9,
              decoration: InputDecoration(labelText: "tv_login_code".i18n(), hintText: "ABCD-EFGH", counterText: ""),
              onSubmitted: (value) => _clean(value).length == 8 ? _check(value) : null,
            ),
            SizedBox(height: 16.sp),
            FilledButton(
              onPressed: () => _clean(_codeField.text).length == 8 ? _check(_codeField.text) : null,
              child: Text("tv_login_next".i18n()),
            ),
          ],
        );
      case _Step.confirm:
        final waiting = _waiting!;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              "tv_login_confirm_title".i18n(),
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 8.sp),
            Text("tv_login_confirm_hint".i18n(), style: theme.textTheme.bodyMedium),
            SizedBox(height: 16.sp),
            Text(
              _shown(waiting.userCode),
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold, letterSpacing: 4),
            ),
            if (waiting.deviceName != null)
              Text(waiting.deviceName!, textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
            SizedBox(height: 20.sp),
            FilledButton.icon(
              icon: const Icon(Icons.check),
              label: Text("tv_login_approve".i18n()),
              onPressed: _busy ? null : _approve,
            ),
            TextButton(
              onPressed: _busy ? null : () => context.canPop() ? context.pop() : context.go('/home'),
              child: Text("tv_login_cancel".i18n()),
            ),
          ],
        );
      case _Step.done:
        return Column(
          children: [
            Icon(Icons.check_circle, size: 48.sp, color: theme.colorScheme.primary),
            SizedBox(height: 12.sp),
            Text("tv_login_done".i18n(), textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
            SizedBox(height: 16.sp),
            FilledButton.tonal(
              onPressed: () => context.canPop() ? context.pop() : context.go('/home'),
              child: Text("tv_login_close".i18n()),
            ),
          ],
        );
      case _Step.problem:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_problem ?? "api_unknown_error".i18n(), textAlign: TextAlign.center),
            SizedBox(height: 16.sp),
            FilledButton.tonal(
              onPressed: () => setState(() {
                _step = _Step.enterCode;
                _codeField.clear();
              }),
              child: Text("tv_login_try_again".i18n()),
            ),
          ],
        );
    }
  }
}
