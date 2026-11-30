import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Snow falls from 1 to 26 December (the device's date).
bool isSnowSeason(DateTime now) => now.month == 12 && now.day <= 26;

/// The user's "Hóesés" switch in the profile: on unless switched off. Remembered.
final snowfallEnabledProvider = StateNotifierProvider<SnowfallEnabledNotifier, bool>(
  (ref) => SnowfallEnabledNotifier(),
);

class SnowfallEnabledNotifier extends StateNotifier<bool> {
  SnowfallEnabledNotifier() : super(true) {
    _load();
  }

  static const _key = 'snowfall_enabled';
  bool _set = false;

  Future<void> _load() async {
    try {
      final saved = (await SharedPreferences.getInstance()).getBool(_key);
      if (mounted && !_set && saved != null) state = saved;
    } catch (_) {
      // On then
    }
  }

  Future<void> set(bool enabled) async {
    _set = true;
    state = enabled;
    try {
      await (await SharedPreferences.getInstance()).setBool(_key, enabled);
    } catch (_) {
      // Not remembered, still used for now
    }
  }
}

/// Widget tests never get snow on their own: an endless animation would keep `pumpAndSettle` waiting.
bool get _inWidgetTest => !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

/// Light snow falling over [child] in the Christmas season ([isSnowSeason]), unless the user switched it off or the
/// phone asks for less motion. It never takes touches. [active] overrides the date and the test check (for tests).
class Snowfall extends ConsumerWidget {
  const Snowfall({super.key, required this.child, this.active});

  final Widget child;
  final bool? active;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(snowfallEnabledProvider);
    final season = active ?? (!_inWidgetTest && isSnowSeason(DateTime.now()));
    if (!season || !enabled || MediaQuery.of(context).disableAnimations) return child;
    return Stack(
      children: [
        child,
        const Positioned.fill(
          child: IgnorePointer(child: RepaintBoundary(child: _SnowLayer())),
        ),
      ],
    );
  }
}

class _Flake {
  _Flake(math.Random random)
    : x = random.nextDouble(),
      y = random.nextDouble(),
      radius = 1.2 + random.nextDouble() * 2.3,
      speed = 0.03 + random.nextDouble() * 0.05,
      sway = 6 + random.nextDouble() * 14,
      swaySpeed = 0.4 + random.nextDouble() * 0.8,
      phase = random.nextDouble() * math.pi * 2,
      opacity = 0.45 + random.nextDouble() * 0.45;

  /// Start position, as a share of the width and height.
  final double x;
  final double y;
  final double radius;

  /// Heights per second.
  final double speed;

  /// Sideways drift in pixels and its pace.
  final double sway;
  final double swaySpeed;
  final double phase;
  final double opacity;
}

class _SnowLayer extends StatefulWidget {
  const _SnowLayer();

  @override
  State<_SnowLayer> createState() => _SnowLayerState();
}

class _SnowLayerState extends State<_SnowLayer> with SingleTickerProviderStateMixin {
  static const _flakeCount = 45;
  final _flakes = List.generate(_flakeCount, (_) => _Flake(math.Random()));
  final _time = ValueNotifier<double>(0);
  late final Ticker _ticker;

  @override
  void initState() {
    super.initState();
    // A ticker stops by itself while the page is covered (TickerMode) and gets no frames in the background
    _ticker = createTicker((elapsed) => _time.value = elapsed.inMicroseconds / 1e6)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    // White flakes don't show on the light theme's white: a soft blue-grey there
    final color = dark ? Colors.white : const Color(0xFF9FB4CC);
    return CustomPaint(painter: _SnowPainter(_flakes, _time, color));
  }
}

class _SnowPainter extends CustomPainter {
  _SnowPainter(this.flakes, this.time, this.color) : super(repaint: time);

  final List<_Flake> flakes;
  final ValueNotifier<double> time;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = time.value;
    final paint = Paint();
    for (final f in flakes) {
      // From just above the top to just below the bottom, then again from the top
      final span = size.height + 20;
      final y = ((f.y + f.speed * t) % 1.0) * span - 10;
      final x = f.x * size.width + math.sin(t * f.swaySpeed + f.phase) * f.sway;
      paint.color = color.withValues(alpha: f.opacity);
      canvas.drawCircle(Offset(x, y), f.radius, paint);
    }
  }

  @override
  bool shouldRepaint(_SnowPainter old) => old.color != color || old.flakes != flakes;
}
