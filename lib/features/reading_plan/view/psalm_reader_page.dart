import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';
import 'package:work_hu/features/bible/data/model/bible_model.dart';
import 'package:work_hu/features/bible/providers/bible_annotations_provider.dart';
import 'package:work_hu/features/bible/providers/bible_provider.dart';
import 'package:work_hu/features/bible/view/bible_annotation_widgets.dart';
import 'package:work_hu/features/bible/view/bible_chapter_page.dart' show BibleVerseTile;
import 'package:work_hu/features/bible/view/reading_text_size.dart';
import 'package:work_hu/features/reading_plan/data/model/bible_translation.dart';
import 'package:work_hu/features/reading_plan/data/model/reading_plan_model.dart';
import 'package:work_hu/features/reading_plan/providers/public_notes_provider.dart';
import 'package:work_hu/features/reading_plan/providers/reading_plan_provider.dart';
import 'package:work_hu/features/reading_plan/view/offline_hint.dart';
import 'package:work_hu/features/reading_plan/view/public_notes_section.dart';
import 'package:work_hu/app/widgets/home_leading.dart';

/// One item of the reading plan: for a Psalms plan a psalm of a bundled translation, for a plan of another book that
/// book's chapter from the downloaded Bible (downloaded here when it isn't on the device yet).
///
/// One psalm in a bundled translation (the user's pick, else by app language), with previous / next and the "read it"
/// button. Tapping verses selects them for the Bible's highlights, notes, bookmarks, copy and link (the same marks as
/// in the Bible reader: book "Ps", numbering from [psalmNumbering]) and, for church members while the plan is open,
/// a public note; the psalm's public notes are listed below its text.
class PsalmReaderPage extends ConsumerStatefulWidget {
  const PsalmReaderPage({super.key, required this.number});

  final int number;

  @override
  ConsumerState<PsalmReaderPage> createState() => _PsalmReaderPageState();
}

class _PsalmReaderPageState extends ConsumerState<PsalmReaderPage> {
  final _selected = <int>{};

  int get number => widget.number;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plan = ref.watch(readingPlanProvider).plan;
    final translation = ref.watch(activeTranslationProvider);
    final access = ref.watch(publicNotesAccessProvider);
    final book = plan?.book ?? 'Ps';
    String key(String k) => plan?.textKey(k) ?? k;

    // The text: the bundled psalms, or the chapter of the downloaded Bible
    final List<Verse>? verses;
    final ({String name, String abbreviation}) names;
    final String numbering;
    final Widget? waiting;
    if (book == 'Ps') {
      final text = ref.watch(psalmTextProvider(translation.id));
      verses = text.value?[number];
      names = psalmsBookName(translation.languageCode);
      numbering = psalmNumbering(translation.id, number);
      waiting = text.isLoading
          ? const Center(child: CircularProgressIndicator.adaptive())
          : text.hasError
          ? Center(child: Text("api_unknown_error".i18n()))
          : null;
    } else {
      final bible = ref.watch(bibleTextProvider(translation.id));
      final bibleBook = bible.bible?.book(book);
      verses = bibleBook?.chapter(number);
      names = bibleBook == null
          ? (name: plan?.title ?? book, abbreviation: book)
          : (name: bibleBook.name, abbreviation: bibleBook.abbreviation);
      numbering = bibleBook?.numberingOf(number) ?? 'kjv';
      waiting = bible.bible != null
          ? null
          : bible.failed
          ? _DownloadFailed(onRetry: () => ref.read(bibleTextProvider(translation.id).notifier).retry())
          : Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator.adaptive(),
                  SizedBox(height: 12.sp),
                  Text("reading_plan_downloading".i18n()),
                ],
              ),
            );
    }
    final lastVerse = verses?.lastOrNull?.number;
    final place = BiblePlace(
      translation: translation.id,
      numbering: numbering,
      book: book,
      chapter: number,
      lastVerse: lastVerse,
    );
    final marks = verseMarks(ref.watch(bibleAnnotationsProvider), book, number, numbering, lastVerse: lastVerse);
    final last = plan?.itemCount ?? 150;
    final done = plan?.myItems.contains(number) ?? false;
    final canMark = plan != null && plan.open;
    final publicNotes = plan != null && access.read;
    final title = book == 'Ps' || verses == null
        ? key("reading_plan_psalm_title").i18n([number.toString()])
        : "${names.name} $number";
    return Scaffold(
      appBar: AppBar(
        leading: homeLeading(context),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          const ReadingTextSizeButton(),
          PopupMenuButton<String>(
            tooltip: "reading_plan_translation_pick".i18n(),
            initialValue: translation.id,
            onSelected: (id) => ref.read(bibleChoiceProvider.notifier).select(id),
            itemBuilder: (context) => [
              for (final t in bibleTranslations) PopupMenuItem(value: t.id, child: Text(t.name)),
            ],
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 12.sp),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.translate),
                  SizedBox(width: 4.sp),
                  Text(translation.shortName, style: const TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child:
                waiting ??
                (verses == null
                    ? Center(child: Text(key("reading_plan_missing_text").i18n()))
                    : ReadingTextScale(
                        child: ListView(
                          padding: EdgeInsets.fromLTRB(12.sp, 8.sp, 12.sp, 16.sp),
                          children: [
                            Padding(
                              padding: EdgeInsets.only(left: 4.sp),
                              child: Text(
                                translation.name,
                                style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
                              ),
                            ),
                            SizedBox(height: 8.sp),
                            for (final v in verses)
                              Padding(
                                padding: EdgeInsets.only(bottom: 6.sp),
                                child: BibleVerseTile(
                                  verse: v,
                                  marks: marks[v.number],
                                  textStyle: theme.textTheme.bodyLarge?.copyWith(height: 1.6),
                                  numberWidth: 28.sp,
                                  selected: _selected.contains(v.number),
                                  onTap: () => setState(
                                    () => _selected.contains(v.number)
                                        ? _selected.remove(v.number)
                                        : _selected.add(v.number),
                                  ),
                                  onNotes: (notes) => showNotesSheet(context, ref, names.name, notes),
                                ),
                              ),
                            if (publicNotes)
                              PublicNotesSection(
                                planId: plan.id,
                                item: number,
                                numbering: numbering,
                                open: plan.open,
                                emptyText: key("reading_plan_public_empty").i18n(),
                              ),
                          ],
                        ),
                      )),
          ),
          if (_selected.isNotEmpty && verses != null)
            BibleSelectionBar(
              place: place,
              bookName: names.name,
              bookAbbreviation: names.abbreviation,
              translationName: translation.name,
              verses: verses,
              selected: _selected,
              onDone: () => setState(_selected.clear),
              extraActions: [
                if (publicNotes && plan.open)
                  SelectionAction(
                    icon: Icons.forum_outlined,
                    label: "reading_plan_public_short".i18n(),
                    onTap: () async {
                      final sorted = _selected.toList()..sort();
                      final text = await showNoteEditor(
                        context,
                        title:
                            "${"reading_plan_public_note".i18n()} – ${names.name} ${verseRange(number, sorted.first, sorted.last)}",
                        notice: "reading_plan_public_notice".i18n(),
                        maxLength: 2000,
                      );
                      if (text != null) {
                        await ref
                            .read(publicNotesProvider((planId: plan.id, item: number)).notifier)
                            .create(
                              verseStart: sorted.first,
                              verseEnd: sorted.last,
                              translation: translation.id,
                              numbering: numbering,
                              text: text,
                            );
                      }
                      if (mounted) setState(_selected.clear);
                    },
                  ),
              ],
            )
          else
            SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(16.sp, 8.sp, 16.sp, 8.sp),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ReadingPlanOfflineHint(padding: EdgeInsets.only(bottom: 4.sp)),
                    SizedBox(
                      width: double.infinity,
                      child: done
                          ? FilledButton.tonalIcon(
                              onPressed: canMark
                                  ? () => ref.read(readingPlanProvider.notifier).setRead(number, read: false)
                                  : null,
                              icon: const Icon(Icons.check_circle),
                              label: Text("reading_plan_undo".i18n()),
                            )
                          : FilledButton.icon(
                              onPressed: canMark
                                  ? () => ref.read(readingPlanProvider.notifier).setRead(number, read: true)
                                  : null,
                              icon: const Icon(Icons.check),
                              label: Text("reading_plan_mark".i18n()),
                            ),
                    ),
                    if (plan != null && !plan.open)
                      Padding(
                        padding: EdgeInsets.only(top: 4.sp),
                        child: Text(
                          "reading_plan_closed_hint".i18n(),
                          style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
                        ),
                      ),
                    Row(
                      children: [
                        TextButton.icon(
                          onPressed: number > 1 ? () => context.pushReplacement('/psalms/${number - 1}') : null,
                          icon: const Icon(Icons.chevron_left),
                          label: Text("reading_plan_previous".i18n()),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: number < last ? () => context.pushReplacement('/psalms/${number + 1}') : null,
                          icon: const Icon(Icons.chevron_right),
                          iconAlignment: IconAlignment.end,
                          label: Text("reading_plan_next".i18n()),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The chapter's translation isn't on the device and could not be downloaded.
class _DownloadFailed extends StatelessWidget {
  const _DownloadFailed({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: EdgeInsets.all(24.sp),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text("reading_plan_download_failed".i18n(), textAlign: TextAlign.center),
          SizedBox(height: 12.sp),
          FilledButton.tonal(onPressed: onRetry, child: Text("reading_plan_retry".i18n())),
        ],
      ),
    ),
  );
}
