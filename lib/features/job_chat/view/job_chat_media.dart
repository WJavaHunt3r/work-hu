import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:localization/localization.dart';
import 'package:work_hu/features/job_chat/data/model/job_chat_models.dart';
import 'package:work_hu/features/job_chat/providers/job_chat_provider.dart';

/// Who liked and who disliked a message, each in the order they reacted.
Future<void> showJobChatReactors(BuildContext context, num jobId, num messageId) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (_) => _ReactorsSheet(jobId: jobId, messageId: messageId),
);

class _ReactorsSheet extends ConsumerWidget {
  const _ReactorsSheet({required this.jobId, required this.messageId});

  final num jobId;
  final num messageId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final key = (jobId: jobId, messageId: messageId);
    // Reactions given or taken back while the list is open (the chat polls every few seconds): load it again
    ref.listen(
      jobChatProvider(jobId).select((s) {
        final m = s.messages.where((m) => m.id == messageId).firstOrNull;
        return m == null ? null : (m.likes, m.dislikes);
      }),
      (before, now) {
        if (before != null && now != before) ref.invalidate(jobChatReactorsProvider(key));
      },
    );
    final reactors = ref.watch(jobChatReactorsProvider(key));
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
        child: reactors.when(
          loading: () => Padding(
            padding: EdgeInsets.all(32.sp),
            child: const Center(child: CircularProgressIndicator.adaptive()),
          ),
          error: (_, _) => Padding(padding: EdgeInsets.all(24.sp), child: Text("api_unknown_error".i18n())),
          // Keeps the list shown while it reloads after a change
          skipLoadingOnRefresh: true,
          skipLoadingOnReload: true,
          data: (data) => ListView(
            shrinkWrap: true,
            padding: EdgeInsets.fromLTRB(16.sp, 0, 16.sp, 16.sp),
            children: [
              Text("jobs_chat_reactors_title".i18n(), style: theme.textTheme.titleMedium),
              if (data.likes.isEmpty && data.dislikes.isEmpty)
                Padding(
                  padding: EdgeInsets.only(top: 16.sp),
                  child: Text("jobs_chat_reactors_none".i18n()),
                ),
              if (data.likes.isNotEmpty) ..._group(context, Icons.thumb_up_alt, "jobs_chat_like".i18n(), data.likes),
              if (data.dislikes.isNotEmpty)
                ..._group(context, Icons.thumb_down_alt, "jobs_chat_dislike".i18n(), data.dislikes),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _group(BuildContext context, IconData icon, String label, List<JobChatReactor> people) {
    final theme = Theme.of(context);
    return [
      Padding(
        padding: EdgeInsets.only(top: 16.sp, bottom: 4.sp),
        child: Row(
          children: [
            Icon(icon, size: 18.sp, color: theme.colorScheme.primary),
            SizedBox(width: 8.sp),
            Text("$label · ${people.length}", style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold)),
          ],
        ),
      ),
      for (final p in people)
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(p.name),
          trailing: p.createDateTime == null
              ? null
              : Text(
                  DateFormat("MM.dd HH:mm").format(p.createDateTime!),
                  style: theme.textTheme.labelSmall?.copyWith(color: theme.hintColor),
                ),
        ),
    ];
  }
}

/// A chat image in its bubble: its place is kept from the known size while it loads; a tap opens it full screen.
class JobChatImageView extends ConsumerWidget {
  const JobChatImageView({super.key, required this.jobId, required this.message});

  final num jobId;
  final JobChatMessageModel message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final key = (jobId: jobId, messageId: message.id);
    final bytes = ref.watch(jobChatImageProvider(key));
    return ClipRRect(
      borderRadius: BorderRadius.circular(12.sp),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: 0.45.sh),
        child: AspectRatio(
          aspectRatio: message.image!.aspectRatio,
          child: bytes.when(
            loading: () => ColoredBox(
              color: theme.colorScheme.surfaceContainerHigh,
              child: const Center(child: CircularProgressIndicator.adaptive()),
            ),
            error: (_, _) => Material(
              color: theme.colorScheme.surfaceContainerHigh,
              child: InkWell(
                onTap: () => ref.invalidate(jobChatImageProvider(key)),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.broken_image_outlined, color: theme.hintColor),
                      Text("jobs_chat_image_retry".i18n(), style: theme.textTheme.labelSmall),
                    ],
                  ),
                ),
              ),
            ),
            data: (data) => GestureDetector(
              onTap: () => Navigator.of(context, rootNavigator: true).push(
                MaterialPageRoute<void>(
                  fullscreenDialog: true,
                  builder: (_) => _FullImage(bytes: data, caption: message.shownText),
                ),
              ),
              child: Semantics(
                label: "jobs_chat_image".i18n(),
                image: true,
                child: Image.memory(data, fit: BoxFit.cover, gaplessPlayback: true),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FullImage extends StatelessWidget {
  const _FullImage({required this.bytes, required this.caption});

  final Uint8List bytes;
  final String caption;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        leading: IconButton(
          tooltip: "jobs_chat_image_close".i18n(),
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: InteractiveViewer(
              maxScale: 5,
              child: Center(child: Image.memory(bytes, fit: BoxFit.contain)),
            ),
          ),
          if (caption.isNotEmpty)
            SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.all(16.sp),
                child: Text(caption, style: const TextStyle(color: Colors.white)),
              ),
            ),
        ],
      ),
    );
  }
}
