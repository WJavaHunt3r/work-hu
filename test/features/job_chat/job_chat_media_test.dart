import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:localization/localization.dart';
import 'package:work_hu/app/models/role.dart';
import 'package:work_hu/app/providers/user_provider.dart';
import 'package:work_hu/features/job_chat/data/model/job_chat_models.dart';
import 'package:work_hu/features/job_chat/data/repository/job_chat_repository.dart';
import 'package:work_hu/features/job_chat/providers/job_chat_provider.dart';
import 'package:work_hu/features/job_chat/view/job_chat_page.dart';
import 'package:work_hu/features/login/data/model/user_model.dart';

/// A 1×1 transparent PNG.
final _png = Uint8List.fromList([
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, //
  0x00, 0x00, 0x00, 0x01, 0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x44, 0x41, //
  0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00, 0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49, //
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

/// The chat backend for one job: a text message with reactions and an image with a caption.
class _FakeChat implements JobChatRepository {
  _FakeChat({required this.organiser});

  final bool organiser;
  final reactorRequests = <num>[];

  @override
  Future<JobChatModel> getChat(num jobId, {num? after, num? before, String? reactionsSince}) async =>
      JobChatModel.fromJson({
        'messages': after != null
            ? []
            : [
                {'id': 1, 'userId': 2, 'userName': 'Kiss Béla', 'text': 'Hozzatok kesztyűt', 'likes': 2, 'dislikes': 1},
                {
                  'id': 2,
                  'userId': 2,
                  'userName': 'Kiss Béla',
                  'text': '📷 Kép Ide gyertek',
                  'image': {'width': 800, 'height': 600},
                  'caption': 'Ide gyertek',
                },
              ],
        'muted': false,
        'archived': false,
        'canWrite': true,
      });

  @override
  Future<JobChatPeopleModel> getPeople(num jobId) async => JobChatPeopleModel(participants: const [], canManage: organiser);

  @override
  Future<JobChatReactorsModel> getReactors(num jobId, num messageId) async {
    reactorRequests.add(messageId);
    return JobChatReactorsModel.fromJson({
      'likes': [
        {'userId': 3, 'name': 'Nagy Anna', 'createDateTime': '2026-11-11T10:00:00'},
        {'userId': 4, 'name': 'Tóth Dóra', 'createDateTime': '2026-11-11T10:05:00'},
      ],
      'dislikes': [
        {'userId': 5, 'name': 'Szabó Cili', 'createDateTime': '2026-11-11T10:07:00'},
      ],
    });
  }

  final imageDownloads = <num>[];
  Completer<void>? upload;

  @override
  Future<Uint8List> getImage(num jobId, num messageId) async {
    imageDownloads.add(messageId);
    return _png;
  }

  @override
  Future<JobChatMessageModel> sendImage(
    num jobId,
    Uint8List bytes,
    String fileName,
    String? caption, {
    void Function(double sent)? onProgress,
  }) async {
    onProgress?.call(0.5);
    await upload?.future;
    onProgress?.call(1);
    return JobChatMessageModel.fromJson({
      'id': 3,
      'userId': 1,
      'userName': 'Én',
      'text': '📷 Kép',
      'image': {'width': 1, 'height': 1},
      'caption': '',
    });
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

class _FakeUser extends ChangeNotifier implements UserProvider {
  @override
  UserModel? get user => UserModel(id: 1, firstname: 'T', lastname: 'U', role: Role.USER, changedPassword: true);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    LocalJsonLocalization.delegate.directories = ['lib/I18n'];
    await LocalJsonLocalization.delegate.load(const Locale('hu', 'HU'));
  });

  test('an image message is read with its size and caption; older backends send text only', () {
    final image = JobChatMessageModel.fromJson({
      'id': 2,
      'userId': 2,
      'userName': 'B',
      'text': '📷 Kép',
      'image': {'width': 800, 'height': 600},
      'caption': '',
    });
    expect(image.isImage, isTrue);
    expect(image.image!.aspectRatio, closeTo(800 / 600, 0.001));
    expect(image.shownText, ''); // the placeholder is for app versions without images
    final text = JobChatMessageModel.fromJson({'id': 1, 'userId': 2, 'userName': 'B', 'text': 'Szia'});
    expect(text.isImage, isFalse);
    expect(text.shownText, 'Szia');
    // the image stays when reactions change
    expect(image.withReactions(const JobChatReactionsModel(messageId: 2, likes: 1)).isImage, isTrue);
  });

  Future<_FakeChat> pumpChat(WidgetTester tester, {required bool organiser}) async {
    final chat = _FakeChat(organiser: organiser);
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          jobChatRepoProvider.overrideWithValue(chat),
          userDataProvider.overrideWith((ref) => _FakeUser()),
        ],
        child: ScreenUtilInit(
          designSize: const Size(360, 640),
          builder: (context, child) => const MaterialApp(home: JobChatPage(jobId: 7)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return chat;
  }

  testWidgets('tapping "who" lists who liked and who disliked a message', (tester) async {
    final chat = await pumpChat(tester, organiser: false);

    await tester.tap(find.text('Ki?'));
    await tester.pumpAndSettle();

    expect(chat.reactorRequests, [1]);
    expect(find.text('Ki reagált?'), findsWidgets);
    expect(find.text('Nagy Anna'), findsOneWidget);
    expect(find.text('Tóth Dóra'), findsOneWidget);
    expect(find.text('Szabó Cili'), findsOneWidget);
    expect(find.text('Tetszik · 2'), findsOneWidget);
    expect(find.text('Nem tetszik · 1'), findsOneWidget);
  });

  testWidgets('an image shows with its caption, not the placeholder text', (tester) async {
    await pumpChat(tester, organiser: false);

    expect(find.byType(Image), findsOneWidget);
    expect(find.text('Ide gyertek'), findsOneWidget);
    expect(find.textContaining('📷'), findsNothing);
  });

  test('an image shows its progress while uploading, then comes from the phone, not downloaded again', () async {
    final chat = _FakeChat(organiser: true)..upload = Completer<void>();
    final container = ProviderContainer(overrides: [jobChatRepoProvider.overrideWithValue(chat)]);
    addTearDown(container.dispose);
    final sub = container.listen(jobChatProvider(7), (_, _) {});
    addTearDown(sub.close);
    await Future<void>.delayed(Duration.zero);
    final notifier = container.read(jobChatProvider(7).notifier);

    final sending = notifier.sendImage(_png, 'a.jpg', null);
    await Future<void>.delayed(Duration.zero);
    expect(container.read(jobChatProvider(7)).uploadPreview, _png);
    expect(container.read(jobChatProvider(7)).uploadProgress, 0.5);
    expect(container.read(jobChatProvider(7)).sending, isTrue);

    chat.upload!.complete();
    expect(await sending, isNull);
    expect(container.read(jobChatProvider(7)).uploadPreview, isNull);
    expect(container.read(jobChatProvider(7)).sending, isFalse);
    expect(container.read(jobChatProvider(7)).messages.last.isImage, isTrue);

    expect(await container.read(jobChatImageProvider((jobId: 7, messageId: 3)).future), _png);
    expect(chat.imageDownloads, isEmpty); // shown from the phone
  });

  testWidgets('only organisers get the image button', (tester) async {
    await pumpChat(tester, organiser: false);
    expect(find.byTooltip('Kép küldése'), findsNothing);
  });

  testWidgets('an organiser gets the image button', (tester) async {
    await pumpChat(tester, organiser: true);
    expect(find.byTooltip('Kép küldése'), findsOneWidget);
  });
}
