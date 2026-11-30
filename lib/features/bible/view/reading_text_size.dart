import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:localization/localization.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The sizes the reading text can take, as a factor on top of the phone's own text size.
const readingTextScales = [0.85, 1.0, 1.15, 1.3, 1.5, 1.75, 2.0];

/// The reader's text size (Bible, psalms, reading plan articles): a factor from [readingTextScales]. Remembered.
final readingTextScaleProvider = StateNotifierProvider<ReadingTextScaleNotifier, double>(
  (ref) => ReadingTextScaleNotifier(),
);

class ReadingTextScaleNotifier extends StateNotifier<double> {
  ReadingTextScaleNotifier() : super(1.0) {
    _load();
  }

  static const _key = 'reading_text_scale';

  Future<void> _load() async {
    try {
      final saved = (await SharedPreferences.getInstance()).getDouble(_key);
      if (mounted && saved != null && readingTextScales.contains(saved)) state = saved;
    } catch (_) {
      // Without the remembered size the normal one is used
    }
  }

  Future<void> set(double scale) async {
    if (!readingTextScales.contains(scale)) return;
    state = scale;
    try {
      await (await SharedPreferences.getInstance()).setDouble(_key, scale);
    } catch (_) {
      // Not remembered, still used for now
    }
  }

  void smaller() {
    final i = readingTextScales.indexOf(state);
    if (i > 0) set(readingTextScales[i - 1]);
  }

  void larger() {
    final i = readingTextScales.indexOf(state);
    if (i >= 0 && i < readingTextScales.length - 1) set(readingTextScales[i + 1]);
  }
}

/// The phone's own text scaling, times the reader's factor: the accessibility setting still counts.
class _TimesScaler extends TextScaler {
  const _TimesScaler(this.base, this.factor);

  final TextScaler base;
  final double factor;

  @override
  double scale(double fontSize) => base.scale(fontSize) * factor;

  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => base.textScaleFactor * factor;

  @override
  bool operator ==(Object other) => other is _TimesScaler && other.base == base && other.factor == factor;

  @override
  int get hashCode => Object.hash(base, factor);
}

/// Shows [child] (the text being read) in the reader's text size. Only the reading text goes inside, not the bars
/// and buttons around it.
class ReadingTextScale extends ConsumerWidget {
  const ReadingTextScale({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final factor = ref.watch(readingTextScaleProvider);
    if (factor == 1.0) return child;
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: _TimesScaler(MediaQuery.textScalerOf(context), factor)),
      child: child,
    );
  }
}

/// "Aa" in the readers' app bars: opens [showReadingTextSizeSheet].
class ReadingTextSizeButton extends StatelessWidget {
  const ReadingTextSizeButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    icon: const Icon(Icons.format_size),
    tooltip: "text_size_title".i18n(),
    onPressed: () => showReadingTextSizeSheet(context),
  );
}

/// The text size picker: smaller / larger, a slider over [readingTextScales], and a verse shown in the chosen size.
/// Changes apply at once (the reader behind the sheet follows).
Future<void> showReadingTextSizeSheet(BuildContext context) =>
    showModalBottomSheet<void>(context: context, showDragHandle: true, builder: (context) => const _TextSizeSheet());

class _TextSizeSheet extends ConsumerWidget {
  const _TextSizeSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scale = ref.watch(readingTextScaleProvider);
    final notifier = ref.read(readingTextScaleProvider.notifier);
    final index = readingTextScales.indexOf(scale).clamp(0, readingTextScales.length - 1);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16.sp, 0, 16.sp, 16.sp),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text("text_size_title".i18n(), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            SizedBox(height: 4.sp),
            Text("text_size_hint".i18n(), style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
            SizedBox(height: 8.sp),
            Row(
              children: [
                IconButton(
                  tooltip: "text_size_smaller".i18n(),
                  onPressed: index == 0 ? null : notifier.smaller,
                  icon: const Icon(Icons.text_decrease),
                ),
                Expanded(
                  child: Slider(
                    value: index.toDouble(),
                    min: 0,
                    max: (readingTextScales.length - 1).toDouble(),
                    divisions: readingTextScales.length - 1,
                    label: "${(scale * 100).round()}%",
                    onChanged: (v) => notifier.set(readingTextScales[v.round()]),
                  ),
                ),
                IconButton(
                  tooltip: "text_size_larger".i18n(),
                  onPressed: index == readingTextScales.length - 1 ? null : notifier.larger,
                  icon: const Icon(Icons.text_increase),
                ),
              ],
            ),
            Container(
              padding: EdgeInsets.all(12.sp),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12.sp),
              ),
              child: ReadingTextScale(
                child: Text("text_size_sample".i18n(), style: theme.textTheme.bodyLarge?.copyWith(height: 1.6)),
              ),
            ),
            if (scale != 1.0) TextButton(onPressed: () => notifier.set(1.0), child: Text("text_size_reset".i18n())),
          ],
        ),
      ),
    );
  }
}
