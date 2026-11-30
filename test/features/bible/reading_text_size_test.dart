import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:work_hu/features/bible/view/reading_text_size.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('the size steps up and down within the list and is remembered', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(readingTextScaleProvider.notifier);
    await Future<void>.delayed(Duration.zero); // the saved size is read

    expect(container.read(readingTextScaleProvider), 1.0);
    notifier.larger();
    notifier.larger();
    expect(container.read(readingTextScaleProvider), 1.3);
    notifier.smaller();
    expect(container.read(readingTextScaleProvider), 1.15);
    await Future<void>.delayed(Duration.zero);
    expect((await SharedPreferences.getInstance()).getDouble('reading_text_scale'), 1.15);

    await notifier.set(0.85);
    notifier.smaller(); // already the smallest
    expect(container.read(readingTextScaleProvider), 0.85);
    await notifier.set(1.23); // not one of the sizes
    expect(container.read(readingTextScaleProvider), 0.85);
  });

  test('a remembered size is used from the start', () async {
    SharedPreferences.setMockInitialValues({'reading_text_scale': 1.5});
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(readingTextScaleProvider);
    await Future<void>.delayed(Duration.zero);
    expect(container.read(readingTextScaleProvider), 1.5);
  });

  testWidgets('only the reading text is scaled, on top of the phone\'s own setting', (tester) async {
    late TextScaler inside;
    late TextScaler outside;
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container.read(readingTextScaleProvider.notifier).set(1.5);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.2)),
          child: Builder(
            builder: (context) {
              outside = MediaQuery.textScalerOf(context);
              return ReadingTextScale(
                child: Builder(
                  builder: (context) {
                    inside = MediaQuery.textScalerOf(context);
                    return const SizedBox();
                  },
                ),
              );
            },
          ),
        ),
      ),
    );

    expect(outside.scale(10), closeTo(12, 0.001));
    expect(inside.scale(10), closeTo(18, 0.001)); // 10 × 1.2 (phone) × 1.5 (reader)
  });
}
