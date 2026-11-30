import 'package:dio/dio.dart';
import 'package:work_hu/api/dio_client.dart';
import 'package:work_hu/app/locator.dart';

/// What the TV shows while it waits: the code (as a QR code of [url] and as text) and until when it is valid.
class TvPairing {
  const TvPairing({
    required this.userCode,
    required this.secret,
    required this.url,
    required this.expiresAt,
    required this.pollSeconds,
  });

  final String userCode;
  final String secret;
  final String url;
  final DateTime expiresAt;
  final int pollSeconds;

  /// "ABCD-EFGH": easier to read off the screen and type.
  String get shownCode => userCode.length == 8 ? '${userCode.substring(0, 4)}-${userCode.substring(4)}' : userCode;

  /// [expiresAt] on this device's clock: from `expiresInSeconds` when the server sends it, as a TV's clock may be
  /// minutes off.
  factory TvPairing.fromJson(Map<String, dynamic> json) {
    final expiresIn = (json['expiresInSeconds'] as num?)?.toInt();
    return TvPairing(
      userCode: json['userCode'] as String,
      secret: json['secret'] as String,
      url: json['url'] as String,
      expiresAt: expiresIn != null
          ? DateTime.now().add(Duration(seconds: expiresIn))
          : DateTime.parse(json['expiresAt'] as String).toLocal(),
      pollSeconds: (json['pollSeconds'] as num?)?.toInt() ?? 5,
    );
  }
}

/// The answer to a poll: still waiting, the tokens (signed in), or gone (expired: start again).
sealed class TvPollResult {
  const TvPollResult();
}

class TvPollWaiting extends TvPollResult {
  const TvPollWaiting();
}

class TvPollExpired extends TvPollResult {
  const TvPollExpired();
}

class TvPollSignedIn extends TvPollResult {
  const TvPollSignedIn({required this.token, required this.refreshToken});

  final String token;
  final String refreshToken;
}

/// The TV waiting to be signed in, as the phone sees it before confirming.
class TvWaiting {
  const TvWaiting({required this.userCode, this.deviceName});

  final String userCode;
  final String? deviceName;

  factory TvWaiting.fromJson(Map<String, dynamic> json) =>
      TvWaiting(userCode: json['userCode'] as String, deviceName: json['deviceName'] as String?);
}

/// Signing in a TV with a QR code: the TV starts and polls without a login ([DioClient.plainDio]); the phone, signed
/// in, confirms.
class TvLoginApi {
  final DioClient _dioClient = locator<DioClient>();

  Future<TvPairing> start(String? deviceName) async => TvPairing.fromJson(
    (await _dioClient.plainDio.post("/auth/tv/start", data: {"deviceName": deviceName})).data as Map<String, dynamic>,
  );

  Future<TvPollResult> poll(String secret) async {
    try {
      final res = await _dioClient.plainDio.post("/auth/tv/poll", data: {"secret": secret});
      if (res.statusCode == 202) return const TvPollWaiting();
      final data = res.data as Map<String, dynamic>;
      return TvPollSignedIn(token: data['token'] as String, refreshToken: data['refreshToken'] as String);
    } on DioException catch (e) {
      if (e.response?.statusCode == 410) return const TvPollExpired();
      rethrow;
    }
  }

  Future<TvWaiting> waiting(String code) async =>
      TvWaiting.fromJson((await _dioClient.dio.get("/tv-login/$code")).data as Map<String, dynamic>);

  Future<void> approve(String code) => _dioClient.dio.post("/tv-login/$code/approve");
}
