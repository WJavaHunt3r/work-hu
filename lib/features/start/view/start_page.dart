import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:work_hu/app/framework/api_exception.dart';
import 'package:work_hu/app/providers/user_provider.dart';
import 'package:work_hu/app/widgets/base_container.dart';
import 'package:work_hu/app/widgets/snowfall.dart';
import 'package:work_hu/features/bible/providers/bible_provider.dart';
import 'package:work_hu/features/login/providers/login_provider.dart';
import 'package:work_hu/features/profile/view/profile_sheet.dart';
import 'package:work_hu/features/reading_plan/providers/reading_plan_provider.dart';
import 'package:work_hu/features/reading_plan/view/reading_plan_card.dart';
import 'package:work_hu/features/status/providers/status_providers.dart';
import 'package:work_hu/features/status/view/status_page.dart' show LocalStatusSection;
import 'package:work_hu/features/streams/view/live_page.dart';

/// The first tab (`/home`): for church members the live broadcast banner, the reading challenge, the church's status
/// this month, their activities and room booking, and the Bible; for users without a church the reading challenge and the Bible. The header's avatar opens the profile.
class StartPage extends ConsumerWidget {
  const StartPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final member = ref.watch(userDataProvider).user?.isMember() ?? false;
    return Scaffold(
      appBar: AppBar(
        leading: const ProfileAvatarButton(),
        title: Text("start_title".i18n(), style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
      ),
      body: Snowfall(
        child: RefreshIndicator.adaptive(
          onRefresh: () async {
            if (member) {
              ref.read(statusDataProvider.notifier).getUserInfoAndUserRounds();
              ref.invalidate(hasStatusGoalProvider); // a goal set since then brings the Status tab
            }
            await ref.read(readingPlanProvider.notifier).load();
          },
          child: ListView(
            padding: EdgeInsets.all(16.sp),
            children: [
              // Each shows itself only when there is something to show (a broadcast, a plan the user may see)
              if (member) const LiveBanner(),
              const ReadingPlanCard(),
              if (member) ...[
                const _LocalStatus(),
                SizedBox(height: 16.sp),
                const _QuickLinks(),
                SizedBox(height: 16.sp),
              ],
              const _BibleCard(),
            ],
          ),
        ),
      ),
    );
  }
}

class _LocalStatus extends ConsumerWidget {
  const _LocalStatus();

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      LocalStatusSection(head: ref.watch(statusDataProvider.select((s) => s.userRoundHead)));
}

/// Activities (Munkalapok) and room booking, for church members.
class _QuickLinks extends ConsumerWidget {
  const _QuickLinks();

  Future<void> _openBooking(WidgetRef ref) async {
    final String token;
    try {
      token = await guardApi(() => ref.read(loginRepoProvider).getBookingToken());
    } on ApiException catch (e) {
      showApiError(e.message);
      return;
    } catch (_) {
      showApiError("api_unknown_error".i18n());
      return;
    }
    final uri = Uri.parse("https://booking.bcc-ktk.org?token=$token");
    if (!await launchUrl(uri, mode: LaunchMode.inAppBrowserView, webOnlyWindowName: "_self")) {
      showApiError('booking_failed_to_launch'.i18n([uri.toString()]));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return BaseContainer(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          ListTile(
            contentPadding: EdgeInsets.symmetric(horizontal: 16.sp, vertical: 4.sp),
            leading: Icon(Icons.list_alt, color: theme.colorScheme.primary),
            title: Text("profile_my_activities".i18n(), style: const TextStyle(fontWeight: FontWeight.bold)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/profile/activities'),
          ),
          const Divider(height: 1),
          ListTile(
            contentPadding: EdgeInsets.symmetric(horizontal: 16.sp, vertical: 4.sp),
            leading: Icon(Icons.hotel_outlined, color: theme.colorScheme.primary),
            title: Text("profile_booking".i18n(), style: const TextStyle(fontWeight: FontWeight.bold)),
            trailing: const Icon(Icons.open_in_new, size: 20),
            onTap: () => _openBooking(ref),
          ),
        ],
      ),
    );
  }
}

/// The Bible: "Continue" at the last chapter read (its name remembered, so nothing is downloaded for it), else open.
class _BibleCard extends ConsumerWidget {
  const _BibleCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final position = ref.watch(biblePositionProvider);
    final label = position?.label;
    return BaseContainer(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          ListTile(
            contentPadding: EdgeInsets.symmetric(horizontal: 16.sp, vertical: 4.sp),
            leading: Icon(Icons.menu_book, color: theme.colorScheme.primary),
            title: Text("bible_title".i18n(), style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(
              position != null && label != null ? "bible_continue".i18n([label]) : "start_bible_subtitle".i18n(),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(position != null && label != null ? position.route : '/bible'),
          ),
          if (position != null && label != null) ...[
            const Divider(height: 1),
            ListTile(
              contentPadding: EdgeInsets.symmetric(horizontal: 16.sp),
              leading: Icon(Icons.grid_view, color: theme.colorScheme.primary),
              title: Text("start_bible_books".i18n()),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/bible'),
            ),
          ],
        ],
      ),
    );
  }
}
