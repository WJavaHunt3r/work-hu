import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Whether the app runs on a TV (Android TV / Google TV), and the device's name for the sign-in request. Asked from
/// `MainActivity` (channel `dukapp/device`: Android's TV UI mode or the leanback feature). `--dart-define=TV_MODE=true`
/// forces the TV mode, to try it on a phone or tablet.
class TvDevice {
  TvDevice._();

  static const _channel = MethodChannel('dukapp/device');
  static const _forced = bool.fromEnvironment('TV_MODE');

  static Future<bool> isTv() async {
    if (_forced) return true;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await _channel.invokeMethod<bool>('isTv') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// "Sony BRAVIA", "Chromecast": shown on the phone when confirming, so people know which TV they let in.
  static Future<String?> name() async {
    try {
      return await _channel.invokeMethod<String>('deviceName');
    } catch (_) {
      return null;
    }
  }
}
