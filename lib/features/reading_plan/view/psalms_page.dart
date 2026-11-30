import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:localization/localization.dart';
import 'package:work_hu/app/models/permission.dart';
import 'package:work_hu/app/platform/adaptive.dart';
import 'package:work_hu/app/providers/user_provider.dart';
import 'package:work_hu/app/widgets/base_container.dart';
import 'package:work_hu/app/widgets/snowfall.dart';
import 'package:work_hu/features/reading_plan/data/model/reading_plan_model.dart';
import 'package:work_hu/features/reading_plan/data/store/reading_plan_cache.dart';
import 'package:work_hu/features/reading_plan/providers/public_notes_provider.dart';
import 'package:work_hu/features/reading_plan/providers/reading_plan_provider.dart';
import 'package:work_hu/features/reading_plan/view/offline_hint.dart';
import 'package:work_hu/app/widgets/home_leading.dart';

/// The reading challenge: the items (psalms, or a book's chapters) to tick off, the ranking and the plan.
class PsalmsPage extends ConsumerWidget {
  const PsalmsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(readingPlanProvider);
    final plan = state.plan;
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          leading: homeLeading(context),
          title: Text(plan?.title ?? "reading_plan_title".i18n(), style: const TextStyle(fontWeight: FontWeight.bold)),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: "reading_plan_tab_read".i18n()),
              Tab(text: "reading_plan_tab_articles".i18n()),
              Tab(text: "reading_plan_tab_ranking".i18n()),
              Tab(text: "reading_plan_tab_plan".i18n()),
            ],
          ),
        ),
        body: Snowfall(
          child: state.loading
              ? const Center(child: CircularProgressIndicator.adaptive())
              : plan == null
              ? Center(
                  child: Padding(
                    padding: EdgeInsets.all(24.sp),
                    child: Text(state.error ?? "reading_plan_none".i18n(), textAlign: TextAlign.center),
                  ),
                )
              : Column(
                  children: [
                    const ReadingPlanOfflineHint(),
                    Expanded(
                      child: TabBarView(
                        children: [
                          _ReadTab(plan: plan),
                          _ArticlesTab(plan: plan),
                          _RankingTab(plan: plan),
                          _PlanTab(plan: plan),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _ReadTab extends ConsumerWidget {
  const _ReadTab({required this.plan});

  final ReadingPlanModel plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final week = plan.weekOn(DateTime.now());
    final next = plan.nextUnread;
    final publicNoteCounts = ref.watch(publicNoteCountsProvider(plan.id)).value ?? const <int, int>{};
    return RefreshIndicator.adaptive(
      onRefresh: () => ref.read(readingPlanProvider.notifier).load(),
      child: ListView(
        padding: EdgeInsets.all(16.sp),
        children: [
          BaseContainer(
            padding: EdgeInsets.all(16.sp),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text("reading_plan_progress".i18n([plan.readCount.toString(), plan.itemCount.toString()])),
                    Text("${(plan.progress * 100).round()}%", style: const TextStyle(fontWeight: FontWeight.bold)),
                  ],
                ),
                SizedBox(height: 6.sp),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8.sp),
                  child: LinearProgressIndicator(value: plan.progress, minHeight: 10.sp),
                ),
                if (week != null) ...[
                  SizedBox(height: 10.sp),
                  Text(
                    "reading_plan_week_goal".i18n([
                      week.weekNumber.toString(),
                      plan.readIn(week).toString(),
                      week.size.toString(),
                    ]),
                  ),
                ],
              ],
            ),
          ),
          if (!plan.open)
            Padding(
              padding: EdgeInsets.only(top: 12.sp),
              child: Text(
                (DateTime.now().isBefore(plan.startDate) ? "reading_plan_not_started" : "reading_plan_ended").i18n(),
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.error),
              ),
            ),
          if (next != null)
            Padding(
              padding: EdgeInsets.only(top: 12.sp),
              child: FilledButton.icon(
                onPressed: () => context.push('/psalms/$next'),
                icon: const Icon(Icons.play_arrow),
                label: Text(plan.textKey("reading_plan_continue").i18n([next.toString()])),
              ),
            ),
          SizedBox(height: 12.sp),
          Text(
            plan.textKey("reading_plan_tap_hint").i18n(),
            style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
          ),
          SizedBox(height: 8.sp),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 5,
              mainAxisSpacing: 8.sp,
              crossAxisSpacing: 8.sp,
            ),
            itemCount: plan.itemCount,
            itemBuilder: (context, index) {
              final n = index + 1;
              return _PsalmTile(
                plan: plan,
                n: n,
                done: plan.myItems.contains(n),
                thisWeek: week?.contains(n) ?? false,
                publicNotes: publicNoteCounts[n] ?? 0,
              );
            },
          ),
        ],
      ),
    );
  }
}

class _PsalmTile extends StatelessWidget {
  const _PsalmTile({
    required this.plan,
    required this.n,
    required this.done,
    required this.thisWeek,
    this.publicNotes = 0,
  });

  final ReadingPlanModel plan;
  final int n;
  final bool done;
  final bool thisWeek;

  /// How many shared notes the psalm has: a small badge in the corner.
  final int publicNotes;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: plan.textKey("reading_plan_psalm_label").i18n([
        n.toString(),
        (done ? "reading_plan_read" : "reading_plan_unread").i18n(),
      ]),
      child: Material(
        color: done ? scheme.primary : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12.sp),
        child: InkWell(
          borderRadius: BorderRadius.circular(12.sp),
          onTap: () => context.push('/psalms/$n'),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12.sp),
              border: Border.all(
                color: thisWeek && !done ? scheme.primary : scheme.outlineVariant,
                width: thisWeek && !done ? 2 : 1,
              ),
            ),
            child: Stack(
              children: [
                Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        "$n",
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: done ? scheme.onPrimary : scheme.onSurface,
                        ),
                      ),
                      if (done) Icon(Icons.check, size: 14.sp, color: scheme.onPrimary),
                    ],
                  ),
                ),
                if (publicNotes > 0)
                  Positioned(
                    top: 3.sp,
                    right: 4.sp,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.forum, size: 9.sp, color: done ? scheme.onPrimary : scheme.primary),
                        SizedBox(width: 1.sp),
                        Text(
                          "$publicNotes",
                          style: TextStyle(fontSize: 9.sp, color: done ? scheme.onPrimary : scheme.primary),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The ranking of the user's own group: members and guests are ranked apart. Managers (READING_PLAN_MANAGE) can switch
/// between the two groups.
class _RankingTab extends ConsumerStatefulWidget {
  const _RankingTab({required this.plan});

  final ReadingPlanModel plan;

  @override
  ConsumerState<_RankingTab> createState() => _RankingTabState();
}

class _RankingTabState extends ConsumerState<_RankingTab> {
  /// The group a manager picked; null = the user's own.
  String? _group;

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    final user = ref.watch(userDataProvider).user;
    final manager = user?.hasPermission(Permission.READING_PLAN_MANAGE) ?? false;
    final group = _group;
    final board = group == null
        ? ref.watch(leaderboardProvider(plan.id))
        : ref.watch(leaderboardOfGroupProvider((planId: plan.id, group: group)));
    // The user's own group: their place is only shown there (a manager looking at the other group has none)
    final ownGroup = group == null ? null : ref.watch(leaderboardProvider(plan.id)).value?.group;
    final myId = user?.id;
    final theme = Theme.of(context);
    return RefreshIndicator.adaptive(
      onRefresh: () async => group == null
          ? ref.refresh(leaderboardProvider(plan.id).future)
          : ref.refresh(leaderboardOfGroupProvider((planId: plan.id, group: group)).future),
      child: board.when(
        loading: () => const Center(child: CircularProgressIndicator.adaptive()),
        error: (error, _) => ListView(
          children: [
            Padding(
              padding: EdgeInsets.all(24.sp),
              child: Text((isOfflineError(error) ? "reading_plan_offline_action" : "api_unknown_error").i18n()),
            ),
          ],
        ),
        data: (data) => ListView(
          padding: EdgeInsets.all(16.sp),
          children: [
            if (manager && data.group != null) ...[
              AdaptiveSegmented<String>(
                options: {"members": "reading_plan_group_members".i18n(), "guests": "reading_plan_group_guests".i18n()},
                selected: data.group,
                onChanged: (value) => setState(() => _group = value),
              ),
              SizedBox(height: 12.sp),
            ],
            if (ownGroup == null || data.group == ownGroup)
              BaseContainer(
                padding: EdgeInsets.all(16.sp),
                child: Text(
                  data.myRank == null
                      ? plan.textKey("reading_plan_my_rank_none").i18n()
                      : "reading_plan_my_rank".i18n([data.myRank.toString(), data.myPoints.toString()]),
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
            if (data.myArticlePoints > 0)
              Padding(
                padding: EdgeInsets.only(top: 6.sp, left: 4.sp),
                child: Text(
                  plan.textKey("reading_plan_breakdown").i18n([
                    data.myCount.toString(),
                    data.myArticlePoints.toString(),
                  ]),
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
                ),
              ),
            SizedBox(height: 12.sp),
            if (data.entries.isEmpty)
              Padding(padding: EdgeInsets.all(16.sp), child: Text(plan.textKey("reading_plan_ranking_empty").i18n()))
            else
              BaseContainer(
                padding: EdgeInsets.symmetric(horizontal: 16.sp, vertical: 4.sp),
                child: Column(
                  children: [
                    for (final e in data.entries)
                      Container(
                        padding: EdgeInsets.symmetric(vertical: 10.sp),
                        decoration: BoxDecoration(
                          border: Border(bottom: BorderSide(color: theme.colorScheme.outlineVariant)),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 16.sp,
                              backgroundColor: e.userId == myId
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.primary.withValues(alpha: 0.15),
                              child: Text(
                                "${e.rank}",
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: e.userId == myId ? theme.colorScheme.onPrimary : theme.colorScheme.primary,
                                ),
                              ),
                            ),
                            SizedBox(width: 12.sp),
                            Expanded(
                              child: Text(
                                e.name,
                                style: TextStyle(fontWeight: e.userId == myId ? FontWeight.bold : FontWeight.normal),
                              ),
                            ),
                            Text(
                              "reading_plan_points".i18n([e.count.toString()]),
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PlanTab extends StatelessWidget {
  const _PlanTab({required this.plan});

  final ReadingPlanModel plan;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final format = DateFormat('yyyy.MM.dd.');
    final today = plan.weekOn(DateTime.now());
    return ListView(
      padding: EdgeInsets.all(16.sp),
      children: [
        BaseContainer(
          padding: EdgeInsets.all(16.sp),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (plan.description.isNotEmpty) Text(plan.description),
              SizedBox(height: 8.sp),
              Text(
                "reading_plan_dates".i18n([format.format(plan.startDate), format.format(plan.endDate)]),
                style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 4.sp),
              Text(
                plan.textKey("reading_plan_totals").i18n([plan.participants.toString(), plan.totalReadings.toString()]),
                style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
              ),
            ],
          ),
        ),
        SizedBox(height: 12.sp),
        for (final w in plan.weeks)
          Padding(
            padding: EdgeInsets.only(bottom: 8.sp),
            child: BaseContainer(
              padding: EdgeInsets.all(16.sp),
              color: w == today ? theme.colorScheme.primary.withValues(alpha: 0.12) : null,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          plan.textKey("reading_plan_week_title").i18n([
                            w.weekNumber.toString(),
                            w.startItem.toString(),
                            w.endItem.toString(),
                          ]),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          "${format.format(w.startsOn)} – ${format.format(w.endsOn)}",
                          style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
                        ),
                      ],
                    ),
                  ),
                  Text("${plan.readIn(w)}/${w.size}", style: const TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// The articles of the plan, read for extra points.
class _ArticlesTab extends ConsumerWidget {
  const _ArticlesTab({required this.plan});

  final ReadingPlanModel plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final articles = ref.watch(articlesProvider(plan.id));
    return RefreshIndicator.adaptive(
      onRefresh: () async => ref.refresh(articlesProvider(plan.id).future),
      child: articles.when(
        loading: () => const Center(child: CircularProgressIndicator.adaptive()),
        error: (error, _) => ListView(
          children: [
            Padding(
              padding: EdgeInsets.all(24.sp),
              child: Text((isOfflineError(error) ? "reading_plan_offline_action" : "api_unknown_error").i18n()),
            ),
          ],
        ),
        data: (list) => list.isEmpty
            ? ListView(
                children: [Padding(padding: EdgeInsets.all(24.sp), child: Text("reading_plan_articles_none".i18n()))],
              )
            : ListView(
                padding: EdgeInsets.all(16.sp),
                children: [
                  Text(
                    "reading_plan_articles_hint".i18n(),
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
                  ),
                  SizedBox(height: 8.sp),
                  for (final a in list)
                    Padding(
                      padding: EdgeInsets.only(bottom: 8.sp),
                      child: BaseContainer(
                        padding: EdgeInsets.all(16.sp),
                        onTap: () async {
                          await context.push('/psalms/article/${a.id}');
                          ref.invalidate(articlesProvider(plan.id));
                        },
                        child: Row(
                          children: [
                            Icon(
                              a.read ? Icons.check_circle : Icons.article_outlined,
                              color: theme.colorScheme.primary,
                            ),
                            SizedBox(width: 12.sp),
                            Expanded(
                              child: Text(a.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                            ),
                            Text(
                              "reading_plan_article_points".i18n([a.points.toString()]),
                              style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
