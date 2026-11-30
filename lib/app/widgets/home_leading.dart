import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:localization/localization.dart';

/// The app bar's leading button for pages a link can open directly (the psalms, the Bible, the TV sign-in): null,
/// so the usual back arrow shows, when there is a page to go back to; a Home button when the page was opened as the
/// first screen (a web address typed or bookmarked, a link that opened the app), which would otherwise leave no way
/// back.
Widget? homeLeading(BuildContext context) {
  final router = GoRouter.maybeOf(context);
  // without the app's router (a page shown on its own, e.g. in tests) the app bar decides as usual
  if (router == null || router.canPop()) return null;
  return const HomeButton();
}

class HomeButton extends StatelessWidget {
  const HomeButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    icon: const Icon(Icons.home_outlined),
    tooltip: 'nav_bar_start'.i18n(),
    onPressed: () => context.go('/home'),
  );
}
