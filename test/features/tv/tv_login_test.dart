import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:localization/localization.dart';
import 'package:work_hu/features/tv/data/tv_login_api.dart';
import 'package:work_hu/features/tv/view/tv_app.dart';
import 'package:work_hu/features/tv/view/tv_approve_page.dart';

/// The backend's TV sign-in, in memory.
class _FakeTvApi implements TvLoginApi {
  final approved = <String>[];
  final started = <String?>[];
  final polls = <TvPollResult>[];
  int pollCount = 0;
  String? waitingProblem;

  @override
  Future<TvPairing> start(String? deviceName) async {
    started.add(deviceName);
    return TvPairing(
      userCode: 'ABCDEFGH',
      secret: 's${started.length}',
      url: 'https://dukapp.bcc-ktk.org/tv-login?code=ABCDEFGH',
      expiresAt: DateTime.now().add(const Duration(minutes: 10)),
      pollSeconds: 5,
    );
  }

  @override
  Future<TvPollResult> poll(String secret) async {
    pollCount++;
    return polls.isEmpty ? const TvPollWaiting() : polls.removeAt(0);
  }

  @override
  Future<TvWaiting> waiting(String code) async {
    if (waitingProblem != null) throw Exception(waitingProblem);
    return TvWaiting(userCode: code, deviceName: 'Nappali TV');
  }

  @override
  Future<void> approve(String code) async => approved.add(code);
}

Widget _app(Widget home) => ProviderScope(
  child: ScreenUtilInit(
    designSize: const Size(360, 640),
    builder: (context, child) => MaterialApp(home: home),
  ),
);

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    LocalJsonLocalization.delegate.directories = ['lib/I18n'];
    await LocalJsonLocalization.delegate.load(const Locale('hu', 'HU'));
  });

  test('the code is shown as ABCD-EFGH and the answer of start is read', () {
    final pairing = TvPairing.fromJson({
      'userCode': 'ABCDEFGH',
      'secret': 'x',
      'url': 'https://dukapp.bcc-ktk.org/tv-login?code=ABCDEFGH',
      'expiresAt': '2026-11-13T10:10:00Z',
      'expiresInSeconds': 600,
      'pollSeconds': 5,
    });
    expect(pairing.shownCode, 'ABCD-EFGH');
    // the server's duration counts, not its clock (a TV's clock may be minutes off)
    expect(pairing.expiresAt.difference(DateTime.now()).inMinutes, 9);
    expect(pairing.pollSeconds, 5);
  });

  testWidgets('the phone shows the waiting TV from the QR link and confirms it', (tester) async {
    final api = _FakeTvApi();
    await tester.pumpWidget(_app(TvApprovePage(code: 'ABCDEFGH', api: api)));
    await tester.pumpAndSettle();

    expect(find.text('ABCD-EFGH'), findsOneWidget);
    expect(find.text('Nappali TV'), findsOneWidget);
    await tester.tap(find.text('Bejelentkezés jóváhagyása'));
    await tester.pumpAndSettle();

    expect(api.approved, ['ABCDEFGH']);
    expect(find.textContaining('A tévé néhány másodpercen belül'), findsOneWidget);
  });

  testWidgets('without a link the code from the TV can be typed, with a dash and in lower case', (tester) async {
    final api = _FakeTvApi();
    await tester.pumpWidget(_app(TvApprovePage(api: api)));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'abcd-efgh');
    await tester.tap(find.text('Tovább'));
    await tester.pumpAndSettle();

    expect(find.text('ABCD-EFGH'), findsOneWidget);
  });

  testWidgets('the TV shows the code and asks again until it is confirmed; an expired code starts anew', (tester) async {
    final api = _FakeTvApi()..polls.addAll([const TvPollWaiting(), const TvPollExpired()]);
    // a 1080p TV: 960×540 logical pixels
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(TvSignInPage(api: api, deviceName: () async => 'Nappali TV')));
    // the device name (a platform call, absent in tests), then the start
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }

    expect(find.text('ABCD-EFGH'), findsOneWidget);
    expect(api.started, ['Nappali TV']);

    await tester.pump(const Duration(seconds: 5)); // waiting
    await tester.pump(const Duration(seconds: 5)); // expired: a new code
    await tester.pump();
    expect(api.pollCount, 2);
    expect(api.started, hasLength(2));

    await tester.pumpWidget(const SizedBox()); // stops the timer
  });

  testWidgets('the remote\'s OK button presses the focused card', (tester) async {
    var pressed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TvFocusable(autofocus: true, onPressed: () => pressed++, child: const Text('Élő')),
        ),
      ),
    );
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(pressed, 2);
  });
}
