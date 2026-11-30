import 'dart:async';

import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:localization/localization.dart';
import 'package:work_hu/api/dio_client.dart';
import 'package:work_hu/app/locator.dart';
import 'package:work_hu/app/providers/auth_init_provider.dart';
import 'package:work_hu/app/providers/locale_provider.dart';
import 'package:work_hu/app/providers/user_provider.dart';
import 'package:work_hu/app/style/app_style.dart';
import 'package:work_hu/features/login/data/model/user_model.dart';
import 'package:work_hu/features/streams/data/model/live_stream_model.dart';
import 'package:work_hu/features/streams/providers/streams_provider.dart';
import 'package:work_hu/features/streams/view/live_languages.dart';
import 'package:work_hu/features/streams/view/live_player.dart';
import 'package:work_hu/features/tv/data/tv_login_api.dart';
import 'package:work_hu/features/tv/tv_device.dart';
import 'package:work_hu/features/utils.dart';

/// The app on a TV (Android TV / Google TV, see [TvDevice]): only the live broadcasts, made for the remote. Signing in
/// is a QR code scanned with a phone where a member is signed in ([TvSignInPage]); afterwards the TV stays signed in
/// like the phone app (refresh token), until "Sign out".
class TvApp extends ConsumerWidget {
  const TvApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider).maybeWhen(data: (l) => l, orElse: () => supportedLocales.first);
    LocalJsonLocalization.delegate.directories = ['lib/I18n'];
    return ScreenUtilInit(
      // A TV is 960×540 logical pixels (1080p at density 2); the shared widgets size themselves in these units
      designSize: const Size(960, 540),
      minTextAdapt: true,
      builder: (context, child) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: GlobalTheme().globalDarkTheme,
        locale: locale,
        supportedLocales: supportedLocales,
        localizationsDelegates: [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          LocalJsonLocalization.delegate,
        ],
        home: const TvHome(),
      ),
    );
  }
}

/// Signed in: the broadcasts; otherwise the QR code.
class TvHome extends ConsumerWidget {
  const TvHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final init = ref.watch(authInitProvider);
    final user = ref.watch(userDataProvider).user;
    if (init.isLoading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return user == null ? const TvSignInPage() : const TvLivePage();
  }
}

/// Shows a QR code (and the same code as text) and waits until a member confirms it on their phone.
class TvSignInPage extends ConsumerStatefulWidget {
  const TvSignInPage({super.key, this.api, this.deviceName = TvDevice.name});

  /// For tests.
  final TvLoginApi? api;
  final Future<String?> Function() deviceName;

  @override
  ConsumerState<TvSignInPage> createState() => _TvSignInPageState();
}

class _TvSignInPageState extends ConsumerState<TvSignInPage> {
  late final TvLoginApi _api = widget.api ?? TvLoginApi();
  TvPairing? _pairing;
  Timer? _timer;
  bool _failed = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    _timer?.cancel();
    try {
      final pairing = await _api.start(await widget.deviceName());
      if (!mounted) return;
      setState(() {
        _pairing = pairing;
        _failed = false;
      });
      _timer = Timer.periodic(Duration(seconds: pairing.pollSeconds), (_) => _poll());
    } catch (e) {
      debugPrint('TV sign-in could not start: $e');
      if (!mounted) return;
      setState(() => _failed = true);
      _timer = Timer(const Duration(seconds: 5), _start);
    }
  }

  Future<void> _poll() async {
    final pairing = _pairing;
    if (pairing == null || _busy) return;
    _busy = true;
    try {
      final result = await _api.poll(pairing.secret);
      switch (result) {
        case TvPollWaiting():
          if (_failed && mounted) setState(() => _failed = false);
        case TvPollExpired():
          await _start();
        case TvPollSignedIn(:final token, :final refreshToken):
          _timer?.cancel();
          await _signIn(token, refreshToken);
      }
    } catch (e) {
      debugPrint('TV sign-in poll failed: $e');
      if (mounted) setState(() => _failed = true);
    } finally {
      _busy = false;
    }
  }

  /// Keeps the tokens like a normal sign-in with "keep me logged in", then loads the user.
  Future<void> _signIn(String token, String refreshToken) async {
    await Utils.saveData("jwt_token", token);
    await Utils.saveData("refresh_token", refreshToken);
    await Utils.saveData("keep_logged_in", "true");
    final userProvider = ref.read(userDataProvider);
    await userProvider.setToken(token);
    final res = await locator<DioClient>().dio.get("/user/me");
    await userProvider.setUser(UserModel.fromJson(res.data as Map<String, dynamic>));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pairing = _pairing;
    final minutes = pairing == null
        ? 10
        : (pairing.expiresAt.difference(DateTime.now()).inSeconds / 60).ceil().clamp(1, 60); // a fresh code: 10, not 9
    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 64, vertical: 40),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("DukApp", style: theme.textTheme.titleLarge?.copyWith(color: theme.colorScheme.primary)),
                  const SizedBox(height: 8),
                  Text(
                    "tv_sign_in_title".i18n(),
                    style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 24),
                  Text("1. ${"tv_sign_in_step1".i18n()}", style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  Text("2. ${"tv_sign_in_step2".i18n()}", style: theme.textTheme.titleMedium),
                  const SizedBox(height: 16),
                  if (pairing != null)
                    Text(
                      pairing.shownCode,
                      style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.bold, letterSpacing: 6),
                    ),
                  const SizedBox(height: 16),
                  Text(
                    _failed ? "tv_sign_in_error".i18n() : "tv_sign_in_expires".i18n(["$minutes"]),
                    style: theme.textTheme.bodyMedium?.copyWith(color: theme.hintColor),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 48),
            Container(
              width: 280,
              height: 280,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
              child: pairing == null
                  ? const Center(child: CircularProgressIndicator())
                  : BarcodeWidget(barcode: Barcode.qrCode(), data: pairing.url, color: Colors.black),
            ),
          ],
        ),
      ),
    );
  }
}

/// The broadcasts on the air, one large card each, chosen with the remote; refreshes itself.
class TvLivePage extends ConsumerWidget {
  const TvLivePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final user = ref.watch(userDataProvider).user;
    final streams = ref.watch(liveStreamsProvider).value ?? const <LiveStreamModel>[];
    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.live_tv, color: theme.colorScheme.primary, size: 36),
                const SizedBox(width: 12),
                Text(
                  "tv_live_title".i18n(),
                  style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                if (user != null) Text(user.getFullName(), style: theme.textTheme.titleMedium),
                const SizedBox(width: 16),
                TvFocusable(
                  onPressed: () => ref.read(userDataProvider).logout(),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(
                      children: [
                        const Icon(Icons.logout, size: 20),
                        const SizedBox(width: 8),
                        Text("tv_sign_out".i18n()),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
            Expanded(
              child: user != null && !user.isMember()
                  ? Center(child: Text("tv_live_not_member".i18n(), style: theme.textTheme.titleLarge))
                  : streams.isEmpty
                  ? Center(
                      child: Text(
                        "tv_live_none".i18n(),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleLarge,
                      ),
                    )
                  : Wrap(
                      spacing: 24,
                      runSpacing: 24,
                      children: [
                        for (var i = 0; i < streams.length; i++)
                          TvFocusable(
                            autofocus: i == 0,
                            onPressed: () => Navigator.of(
                              context,
                            ).push(MaterialPageRoute<void>(builder: (_) => TvPlayerPage(stream: streams[i]))),
                            child: SizedBox(
                              width: 380,
                              height: 160,
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: const Color(
                                              0xFFD32F2F,
                                            ), // white on strong red: the dark theme's error pair is hard to read
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            "live_now".i18n(),
                                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                        if (streams[i].language.isNotEmpty) ...[
                                          const SizedBox(width: 12),
                                          Text(
                                            liveLanguageName(streams[i].language),
                                            style: theme.textTheme.titleMedium,
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      streams[i].title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The broadcast on the whole screen; the remote's back button returns to the list. If the broadcast ends (it drops
/// out of the list for three minutes, like on the phone's Live page), the page closes by itself.
class TvPlayerPage extends ConsumerStatefulWidget {
  const TvPlayerPage({super.key, required this.stream});

  final LiveStreamModel stream;

  @override
  ConsumerState<TvPlayerPage> createState() => _TvPlayerPageState();
}

class _TvPlayerPageState extends ConsumerState<TvPlayerPage> {
  static const _giveUpAfter = Duration(minutes: 3);
  DateTime? _missingSince;

  @override
  Widget build(BuildContext context) {
    ref.listen(liveStreamsProvider, (_, next) {
      final live = next.value;
      if (live == null) return;
      if (live.any((s) => s.uid == widget.stream.uid)) {
        _missingSince = null;
      } else {
        _missingSince ??= DateTime.now();
        if (DateTime.now().difference(_missingSince!) >= _giveUpAfter && mounted) Navigator.of(context).maybePop();
      }
    });
    return Scaffold(
      backgroundColor: Colors.black,
      body: LivePlayer(stream: widget.stream, audioOnly: false, tv: true),
    );
  }
}

/// A button or card for the remote: the arrow keys move the focus between them, OK (select / enter) presses; the
/// focused one is outlined and slightly larger, so it can be seen from the sofa.
class TvFocusable extends StatefulWidget {
  const TvFocusable({super.key, required this.child, required this.onPressed, this.autofocus = false});

  final Widget child;
  final VoidCallback onPressed;
  final bool autofocus;

  @override
  State<TvFocusable> createState() => _TvFocusableState();
}

class _TvFocusableState extends State<TvFocusable> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FocusableActionDetector(
      autofocus: widget.autofocus,
      onShowFocusHighlight: (value) => setState(() => _focused = value),
      onFocusChange: (value) => setState(() => _focused = value),
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.select): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.gameButtonA): ActivateIntent(),
      },
      actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => widget.onPressed())},
      child: GestureDetector(
        onTap: widget.onPressed,
        child: AnimatedScale(
          scale: _focused ? 1.05 : 1,
          duration: const Duration(milliseconds: 120),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            decoration: BoxDecoration(
              color: _focused ? scheme.primaryContainer : scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _focused ? scheme.primary : Colors.transparent, width: 4),
            ),
            child: DefaultTextStyle.merge(
              style: TextStyle(color: _focused ? scheme.onPrimaryContainer : scheme.onSurface),
              child: IconTheme.merge(
                data: IconThemeData(color: _focused ? scheme.onPrimaryContainer : scheme.onSurface),
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
