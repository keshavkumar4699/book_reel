import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'data/settings.dart';
import 'data/settings_provider.dart';
import 'data/sync_service.dart';
import 'data/usage.dart';
import 'services/billing.dart';
import 'services/books_folder.dart';
import 'features/dewey/meet_dewey_screen.dart';
import 'features/friends/friends_screen.dart';
import 'features/settings/legal_screen.dart';
import 'features/social/people_screen.dart';
import 'features/social/reader_profile_screen.dart';
import 'features/library/library_screen.dart';
import 'features/notebook/notebook_screen.dart';
import 'features/notebook/word_review_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/premium/premium_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/reader/reader_screen.dart';
import 'features/reader/reading_tab.dart';
import 'features/settings/licenses_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/shell/home_shell.dart';
import 'features/shell/swipe_tabs.dart';
import 'l10n/l10n.dart';
import 'features/journal/journal_screen.dart';
import 'ui/haptics.dart';
import 'ui/kit.dart';

final _rootKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: _rootKey,
    // Reading is the main tab: the app opens on the book you're reading.
    initialLocation: '/reading',
    redirect: (context, state) {
      final done = ref.read(settingsProvider).onboardingDone;
      final atOnboarding = state.matchedLocation == '/onboarding';
      // A link to a passage (e.g. a shared quote) opens before onboarding too.
      final deepLink = state.matchedLocation.startsWith('/read/') || state.uri.queryParameters.containsKey('book');
      if (!done && !atOnboarding && !deepLink) return '/onboarding';
      return null;
    },
    routes: [
      GoRoute(path: '/onboarding', builder: (context, state) => const OnboardingScreen()),
      StatefulShellRoute(
        builder: (context, state, shell) => HomeShell(shell: shell),
        // The tabs side by side: a sideways swipe moves between them.
        navigatorContainerBuilder: (context, shell, children) => SwipeTabs(shell: shell, children: children),
        // Reading · Library · Notebook · Journal · Profile. The others are
        // built up front, so a swipe slides a tab in with its content.
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/reading',
              builder: (c, s) => ReadingTab(bookId: s.uri.queryParameters['book'], startSid: s.uri.queryParameters['sid']),
            ),
          ]),
          StatefulShellBranch(preload: true, routes: [GoRoute(path: '/library', builder: (c, s) => const LibraryScreen())]),
          StatefulShellBranch(preload: true, routes: [
            GoRoute(
              path: '/notebook',
              builder: (c, s) => NotebookScreen(tab: s.uri.queryParameters['tab'], at: s.uri.queryParameters['at']),
            ),
          ]),
          StatefulShellBranch(preload: true, routes: [GoRoute(path: '/journal', builder: (c, s) => const JournalScreen())]),
          StatefulShellBranch(preload: true, routes: [GoRoute(path: '/profile', builder: (c, s) => const ProfileScreen())]),
        ],
      ),
      // The Journal tab was called Today.
      GoRoute(path: '/today', redirect: (context, state) => '/journal'),
      // Links to a book (and a passage in it) open it in the Reading tab.
      GoRoute(
        path: '/read/:bookId',
        redirect: (context, state) {
          final sid = state.uri.queryParameters['sid'];
          return Uri(path: '/reading', queryParameters: {'book': state.pathParameters['bookId']!, 'sid': ?sid}).toString();
        },
      ),
      // A saved, liked or highlighted reel, over the app: back returns to
      // where it was opened, and the book you're reading keeps its place.
      GoRoute(
        path: '/reel/:bookId',
        parentNavigatorKey: _rootKey,
        builder: (c, s) => ReaderScreen(
          bookId: s.pathParameters['bookId']!,
          startSid: s.uri.queryParameters['sid'],
          peek: true,
          peekLabel: switch (s.uri.queryParameters['from']) {
            'saved' => tr('Saved'),
            'liked' => tr('Liked'),
            'highlight' => tr('Highlight'),
            _ => null,
          },
        ),
      ),
      GoRoute(path: '/friends', parentNavigatorKey: _rootKey, builder: (c, s) => const FriendsScreen(asPage: true)),
      // Followers and following ("me", a user id or "@handle"), and another reader's profile.
      GoRoute(
        path: '/people/:userId',
        parentNavigatorKey: _rootKey,
        builder: (c, s) => PeopleScreen(
          userId: s.pathParameters['userId']!,
          tab: s.uri.queryParameters['tab'] == 'following' ? PeopleTab.following : PeopleTab.followers,
          name: s.uri.queryParameters['name'],
        ),
      ),
      GoRoute(path: '/u/:id', parentNavigatorKey: _rootKey, builder: (c, s) => ReaderProfileScreen(id: s.pathParameters['id']!)),
      GoRoute(path: '/settings', parentNavigatorKey: _rootKey, builder: (c, s) => const SettingsScreen()),
      // Cloro Lite, over everything: it rises in and fades.
      GoRoute(
        path: '/premium',
        parentNavigatorKey: _rootKey,
        pageBuilder: (c, s) => CustomTransitionPage(
          key: s.pageKey,
          fullscreenDialog: true,
          transitionDuration: const Duration(milliseconds: 420),
          reverseTransitionDuration: const Duration(milliseconds: 260),
          child: const PremiumScreen(),
          transitionsBuilder: (context, animation, _, child) {
            final a = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
            return FadeTransition(
              opacity: a,
              child: SlideTransition(position: Tween(begin: const Offset(0, 0.06), end: Offset.zero).animate(a), child: child),
            );
          },
        ),
      ),
      GoRoute(path: '/review', parentNavigatorKey: _rootKey, builder: (c, s) => const WordReviewScreen()),
      GoRoute(path: '/licenses', parentNavigatorKey: _rootKey, builder: (c, s) => const LicensesScreen()),
      GoRoute(path: '/dewey', parentNavigatorKey: _rootKey, builder: (c, s) => const MeetDeweyScreen()),
      GoRoute(
        path: '/legal/:doc',
        parentNavigatorKey: _rootKey,
        builder: (c, s) => LegalScreen(doc: LegalDoc.byName(s.pathParameters['doc']!) ?? LegalDoc.privacy),
      ),
    ],
  );
});

class BookReelApp extends ConsumerStatefulWidget {
  const BookReelApp({super.key});

  @override
  ConsumerState<BookReelApp> createState() => _BookReelAppState();
}

class _BookReelAppState extends ConsumerState<BookReelApp> with WidgetsBindingObserver {
  /// The language on screen (its text is in [Strings.current]).
  String _language = Strings.current.code;
  String? _loading;

  /// Loads [code]'s text, then draws every screen again in it (keeping
  /// where you are).
  Future<void> _useLanguage(String code) async {
    if (_loading == code) return;
    _loading = code;
    final strings = await Strings.load(code);
    if (!mounted || _loading != code) return;
    _loading = null;
    Strings.current = strings;
    setState(() => _language = code);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) rebuildAllText(context);
    });
  }

  @override
  void didChangeLocales(List<Locale>? locales) => setState(() {});

  // Screens outside the reader: plain light and dark (the reader wears its scene).
  static final _light = buildAppTheme(Kit.appLight);
  static final _dark = buildAppTheme(Kit.appDark);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The Vibration setting, for every haptic in the app.
    ref.listenManual(settingsProvider.select((s) => s.haptics), (_, on) => Haptics.enabled = on, fireImmediately: true);
    // A plan bought anywhere (Settings too, not only the premium screen) is
    // welcomed; one that ended is said kindly, with Renew (PREMIUM_AUDIT §2.6, §3).
    ref.listenManual(settingsProvider.select((s) => s.tier), (before, now) {
      if (before == null || !now.paid || now.index <= before.index) return;
      if (ref.read(routerProvider).routerDelegate.currentConfiguration.uri.path == '/premium') return; // it welcomes them itself
      final context = _rootKey.currentContext;
      if (context != null) showKitToast(context, tr('Welcome to {plan}', {'plan': now.label}), emoji: '✨', duration: const Duration(seconds: 3));
    });
    ref.listenManual(billingProvider.select((b) => b.ended), (_, ended) {
      final context = _rootKey.currentContext;
      if (ended == null || context == null) return;
      final billing = ref.read(billingProvider);
      final offer = billing.offer(ended, yearly: false);
      showKitToast(
        context,
        tr('Your {plan} plan ended on {date}. Your books and notes are all here.', {
          'plan': ended.label,
          'date': MaterialLocalizations.of(context).formatMediumDate(billing.endedOn ?? DateTime.now()),
        }),
        emoji: '📚',
        duration: const Duration(seconds: 5),
        actionLabel: offer == null ? null : tr('Renew'),
        onAction: offer == null ? null : () => ref.read(billingProvider.notifier).buy(offer),
      );
    });
    // Background sync with the server, when one is configured.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(syncServiceProvider).start();
      // Listen for Play purchases from the start (some complete while the app is closed).
      ref.read(billingProvider);
      _lookInBooksFolder();
      _opened();
    });
  }

  /// When the app went to the background.
  DateTime? _awaySince;

  /// The app is opened (or back after a long while): today counts as a day
  /// of use, and on the Free plan, after [premiumAfterDays] days of use, the
  /// premium screen comes first.
  void _opened({bool back = false}) {
    final now = DateTime.now();
    ref.read(usageProvider.notifier).recordOpen(now);
    final away = _awaySince;
    _awaySince = null;
    // Back after a moment (a message, a call): straight back to the book.
    if (back && (away == null || now.difference(away) < premiumAgainAfter)) return;
    if (!premiumDue(usage: ref.read(usageProvider), settings: ref.read(settingsProvider), now: now)) return;
    final router = ref.read(routerProvider);
    final at = router.routerDelegate.currentConfiguration.uri.path;
    // Never over onboarding, a link to a passage, or itself.
    if (at == '/onboarding' || at == '/premium' || at.startsWith('/read/') || at.startsWith('/reel/')) return;
    unawaited(router.push('/premium'));
  }

  /// Back after this long in the background counts as opening the app again.
  static const premiumAgainAfter = Duration(hours: 1);

  /// New books in the books folder, if one was chosen: a few seconds after
  /// the app opens or comes back, so the reel on screen comes first.
  Timer? _folderLook;
  void _lookInBooksFolder() {
    if (!ref.read(booksFolderProvider).chosen) return;
    _folderLook?.cancel();
    _folderLook = Timer(const Duration(seconds: 3), () {
      if (mounted) ref.read(booksFolderProvider.notifier).scan();
    });
  }

  @override
  void dispose() {
    _folderLook?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Sync once on the way out and back in; in between the app asks the
    // server nothing, so a server (and its database) with nobody using it
    // can sleep and cost nothing (docs/DEPLOY.md).
    final sync = ref.read(syncServiceProvider);
    if (state == AppLifecycleState.paused) {
      sync.syncNow();
      sync.stop();
      _awaySince ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      sync.start();
      _lookInBooksFolder();
      _opened(back: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final appearance = ref.watch(settingsProvider.select((s) => s.appearance));
    final wanted = resolveLanguage(ref.watch(settingsProvider.select((s) => s.language)), WidgetsBinding.instance.platformDispatcher.locales);
    if (wanted != _language) WidgetsBinding.instance.addPostFrameCallback((_) => _useLanguage(wanted));
    return MaterialApp.router(
      title: 'Cloro',
      // The app's language; Flutter's own text (and right-to-left for Arabic) follows it.
      locale: Locale(_language),
      supportedLocales: [for (final l in appLanguages) l.locale],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      debugShowCheckedModeBanner: false,
      theme: _light,
      darkTheme: _dark,
      themeMode: switch (appearance) {
        AppAppearance.system => ThemeMode.system,
        AppAppearance.light => ThemeMode.light,
        AppAppearance.dark => ThemeMode.dark,
      },
      routerConfig: router,
    );
  }
}
