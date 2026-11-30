import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:work_hu/app/widgets/snowfall.dart';

Finder get _snow => find.descendant(of: find.byType(Snowfall), matching: find.byType(IgnorePointer));

Future<void> _pump(WidgetTester tester, {bool active = true, bool reduceMotion = false, VoidCallback? onTap}) =>
    tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduceMotion),
            child: Scaffold(
              body: Snowfall(
                active: active,
                child: Center(
                  child: TextButton(onPressed: onTap ?? () {}, child: const Text('Gomb')),
                ),
              ),
            ),
          ),
        ),
      ),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('snow falls from 1 to 26 December', () {
    expect(isSnowSeason(DateTime(2026, 11, 30)), isFalse);
    expect(isSnowSeason(DateTime(2026, 12, 1)), isTrue);
    expect(isSnowSeason(DateTime(2026, 12, 26, 23, 59)), isTrue);
    expect(isSnowSeason(DateTime(2026, 12, 27)), isFalse);
    expect(isSnowSeason(DateTime(2027, 1, 1)), isFalse);
  });

  testWidgets('the snow moves over the page and never takes a tap', (tester) async {
    var taps = 0;
    await _pump(tester, onTap: () => taps++);
    expect(_snow, findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Gomb'));
    expect(taps, 1);

    // Out of season, nothing is drawn and nothing runs
    await _pump(tester, active: false);
    expect(_snow, findsNothing);
    await tester.pumpAndSettle();
  });

  testWidgets('no snow when the phone asks for less motion', (tester) async {
    await _pump(tester, reduceMotion: true);
    expect(_snow, findsNothing);
  });

  testWidgets('the switch turns it off and is remembered', (tester) async {
    await _pump(tester);
    final container = ProviderScope.containerOf(tester.element(find.byType(Snowfall)));
    await container.read(snowfallEnabledProvider.notifier).set(false);
    await tester.pump();
    expect(_snow, findsNothing);
    expect((await SharedPreferences.getInstance()).getBool('snowfall_enabled'), isFalse);
  });

  test('a remembered "off" is used from the start', () async {
    SharedPreferences.setMockInitialValues({'snowfall_enabled': false});
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(snowfallEnabledProvider);
    await Future<void>.delayed(Duration.zero);
    expect(container.read(snowfallEnabledProvider), isFalse);
  });
}
