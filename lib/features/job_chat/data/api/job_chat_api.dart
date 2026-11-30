import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:work_hu/api/dio_client.dart';
import 'package:work_hu/app/locator.dart';

class JobChatApi {
  final DioClient _dioClient = locator<DioClient>();

  /// No parameters: the newest messages. [after]: only newer ones. [before]: the page of older ones.
  /// [reactionsSince]: also the reactions changed since then (the previous answer's `reactionsNext`).
  Future<dynamic> getChat(num jobId, {num? after, num? before, String? reactionsSince}) async =>
      (await _dioClient.dio.get(
        "/job/$jobId/chat",
        queryParameters: {"after": after, "before": before, "reactionsSince": ?reactionsSince},
      )).data;

  /// [reaction] LIKE or DISLIKE; null takes the user's reaction back.
  Future<dynamic> react(num jobId, num messageId, String? reaction) async => reaction == null
      ? (await _dioClient.dio.delete("/job/$jobId/chat/messages/$messageId/reaction")).data
      : (await _dioClient.dio.put("/job/$jobId/chat/messages/$messageId/reaction", data: {"type": reaction})).data;

  Future<dynamic> send(num jobId, String text) async =>
      (await _dioClient.dio.post("/job/$jobId/chat", data: {"text": text})).data;

  /// Who liked and who disliked a message.
  Future<dynamic> getReactors(num jobId, num messageId) async =>
      (await _dioClient.dio.get("/job/$jobId/chat/messages/$messageId/reactions")).data;

  /// An image (JPEG or PNG) with an optional caption; only the job's organisers may send one.
  /// [onProgress] gets the share sent so far (0..1).
  Future<dynamic> sendImage(
    num jobId,
    Uint8List bytes,
    String fileName,
    String? caption, {
    void Function(double sent)? onProgress,
  }) async => (await _dioClient.dio.post(
    "/job/$jobId/chat/images",
    data: FormData.fromMap({
      "file": MultipartFile.fromBytes(bytes, filename: fileName),
      if (caption != null && caption.trim().isNotEmpty) "caption": caption.trim(),
    }),
    onSendProgress: onProgress == null ? null : (sent, total) => onProgress(total > 0 ? sent / total : 0),
  )).data;

  /// The image of a message, as bytes (it needs the user's login, so it can't be loaded as a plain address). Read as a
  /// stream, like the Bible texts, so the request logger doesn't print every byte: printing a 500 KB image as text
  /// blocked the app for minutes and every other request timed out behind it.
  Future<Uint8List> getImage(num jobId, num messageId) async {
    final res = await _dioClient.dio.get<ResponseBody>(
      "/job/$jobId/chat/messages/$messageId/image",
      options: Options(responseType: ResponseType.stream),
    );
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in res.data!.stream) {
      bytes.add(chunk);
    }
    return bytes.takeBytes();
  }

  Future<dynamic> getPeople(num jobId) async => (await _dioClient.dio.get("/job/$jobId/chat/members")).data;

  Future<dynamic> addMember(num jobId, num userId) async =>
      (await _dioClient.dio.post("/job/$jobId/chat/members", data: {"userId": userId})).data;

  Future<dynamic> removeMember(num jobId, num userId) async =>
      (await _dioClient.dio.delete("/job/$jobId/chat/members/$userId")).data;

  Future<dynamic> setMuted(num jobId, bool muted) async =>
      (await _dioClient.dio.put("/job/$jobId/chat/mute", data: {"muted": muted})).data;
}
