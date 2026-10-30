import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/catalog.dart';
import '../core/data/repository.dart';
import '../core/design/theme.dart';
import '../core/design/brain_style.dart';
import '../core/localization/strings.dart';
import '../core/state.dart';
import '../features/games/games_page.dart';
import '../features/games/play_page.dart';
import '../features/home/home_page.dart';
import '../features/onboarding/onboarding_page.dart';
import '../features/profile/profile_page.dart';
import '../features/rewards/rewards_page.dart';
import '../features/settings/settings_page.dart';
import '../features/shop/shop_page.dart';

class BrainApp extends ConsumerStatefulWidget {
  const BrainApp({super.key});
  @override
  ConsumerState<BrainApp> createState() => _BrainAppState();
}

class _BrainAppState extends ConsumerState<BrainApp>
    with WidgetsBindingObserver {
  late final GoRouter router;
  bool backgrounded = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final initial = ref.read(initialSnapshotProvider);
    router = GoRouter(
      initialLocation: initial.preferences['onboarding_done'] == 'true'
          ? '/'
          : '/onboarding',
      routes: [
        GoRoute(
          path: '/onboarding',
          builder: (context, state) => const OnboardingPage(),
        ),
        ShellRoute(
          builder: (context, state, child) => AppShell(child: child),
          routes: [
            GoRoute(path: '/', builder: (context, state) => const HomePage()),
            GoRoute(
              path: '/games',
              builder: (context, state) => const GamesPage(),
            ),
            GoRoute(
              path: '/rewards',
              builder: (context, state) => const RewardsPage(),
            ),
            GoRoute(
              path: '/shop',
              builder: (context, state) => const ShopPage(),
            ),
            GoRoute(
              path: '/profile',
              builder: (context, state) => const ProfilePage(),
            ),
          ],
        ),
        GoRoute(
          path: '/game/:id',
          builder: (context, state) =>
              GameDetailPage(gameId: state.pathParameters['id']!),
        ),
        GoRoute(
          path: '/play/:id',
          builder: (context, state) => PlayPage(
            gameId: state.pathParameters['id']!,
            mode: PlayMode.values.firstWhere(
              (e) => e.name == state.uri.queryParameters['mode'],
              orElse: () => PlayMode.classic,
            ),
            difficulty: GameDifficulty.values.firstWhere(
              (e) => e.name == state.uri.queryParameters['difficulty'],
              orElse: () => GameDifficulty.easy,
            ),
          ),
        ),
        GoRoute(
          path: '/result',
          builder: (context, state) => state.extra is GameResult
              ? ResultPage(result: state.extra! as GameResult)
              : const Scaffold(
                  body: Center(child: Text('Play a game to see results.')),
                ),
        ),
        GoRoute(
          path: '/inventory',
          builder: (context, state) => const Scaffold(
            appBar: _InventoryAppBar(),
            body: ShopPage(inventoryOnly: true),
          ),
        ),
        GoRoute(
          path: '/statistics',
          builder: (context, state) => const StatisticsPage(),
        ),
        GoRoute(
          path: '/achievements',
          builder: (context, state) => const AchievementsPage(),
        ),
        GoRoute(
          path: '/settings',
          builder: (context, state) => const SettingsPage(),
        ),
      ],
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if ((state == AppLifecycleState.paused ||
            state == AppLifecycleState.detached) &&
        !backgrounded) {
      backgrounded = true;
      unawaited(ref.read(repositoryProvider).recordClose());
    } else if (state == AppLifecycleState.resumed && backgrounded) {
      backgrounded = false;
      unawaited(ref.read(repositoryProvider).recordOpen());
      unawaited(
        ref.read(appProvider.notifier).refreshDomains({
          AppDomain.daily,
          AppDomain.missions,
          AppDomain.loginClaim,
        }),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final display = ref.watch(
      appProvider.select(
        (state) => (
          state.themeId,
          state.language,
          state.preferences['appearance'] as String? ?? 'system',
          state.preferences['high_contrast'] == 'true',
          state.preferences['large_text'] == 'true',
        ),
      ),
    );
    final themeMode = switch (display.$3) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    return MaterialApp.router(
      title: 'BrainLoop',
      debugShowCheckedModeBanner: false,
      theme: brainTheme(display.$1, 'light', display.$4),
      darkTheme: brainTheme(display.$1, 'dark', display.$4),
      themeMode: themeMode,
      routerConfig: router,
      locale: Locale(display.$2),
      supportedLocales: languageNames.keys.map(Locale.new).toList(),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      builder: (context, child) => Directionality(
        textDirection: directionFor(display.$2),
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: display.$5 ? const TextScaler.linear(1.18) : null,
          ),
          child: child ?? const SizedBox.shrink(),
        ),
      ),
    );
  }
}

class _InventoryAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _InventoryAppBar();
  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
  @override
  Widget build(BuildContext context) => AppBar(title: const Text('Collection'));
}

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.child});
  final Widget child;
  static const paths = ['/', '/games', '/rewards', '/shop', '/profile'];
  static const labels = ['home', 'games', 'rewards', 'shop', 'profile'];
  static const icons = [
    Icons.home_outlined,
    Icons.extension_outlined,
    Icons.card_giftcard_outlined,
    Icons.shopping_bag_outlined,
    Icons.person_outline,
  ];
  static const selectedIcons = [
    Icons.home_rounded,
    Icons.extension_rounded,
    Icons.card_giftcard_rounded,
    Icons.shopping_bag_rounded,
    Icons.person_rounded,
  ];
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(appProvider.select((state) => state.language));
    final width = MediaQuery.sizeOf(context).width;
    final rail = width >= 700;
    final path = GoRouterState.of(context).uri.path;
    final selected = paths.indexOf(path).clamp(0, 4).toInt();
    return Shortcuts(
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.digit1, control: true): _NavIntent(
          0,
        ),
        SingleActivator(LogicalKeyboardKey.digit2, control: true): _NavIntent(
          1,
        ),
        SingleActivator(LogicalKeyboardKey.digit3, control: true): _NavIntent(
          2,
        ),
        SingleActivator(LogicalKeyboardKey.digit4, control: true): _NavIntent(
          3,
        ),
        SingleActivator(LogicalKeyboardKey.digit5, control: true): _NavIntent(
          4,
        ),
      },
      child: Actions(
        actions: {
          _NavIntent: CallbackAction<_NavIntent>(
            onInvoke: (intent) {
              context.go(paths[intent.index]);
              return null;
            },
          ),
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            body: rail
                ? Row(
                    children: [
                      NavigationRail(
                        extended: width >= 1230,
                        selectedIndex: selected,
                        onDestinationSelected: (i) => context.go(paths[i]),
                        minWidth: 76,
                        leading: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 18),
                          child: Icon(
                            Icons.blur_on_rounded,
                            size: 32,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                        destinations: [
                          for (var i = 0; i < 5; i++)
                            NavigationRailDestination(
                              icon: Icon(icons[i]),
                              selectedIcon: Icon(selectedIcons[i]),
                              label: Text(tr(language, labels[i])),
                            ),
                        ],
                      ),
                      const VerticalDivider(width: 1),
                      Expanded(child: child),
                    ],
                  )
                : child,
            bottomNavigationBar: rail ? null : SafeArea(
              top: false,
              child: Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
                  boxShadow: BrainStyle.shadow(context),
                ),
                padding: const EdgeInsetsDirectional.fromSTEB(7, 9, 7, 6),
                child: Row(children: [
                  for (var i = 0; i < paths.length; i++) Expanded(
                    child: Semantics(
                      button: true,
                      selected: selected == i,
                      label: tr(language, labels[i]),
                      child: InkWell(
                        borderRadius: BrainStyle.r18,
                        onTap: () => context.go(paths[i]),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Icon(selected == i ? selectedIcons[i] : icons[i],
                              color: selected == i ? BrainStyle.violet
                                : BrainStyle.mutedText(context),
                              size: 25),
                            const SizedBox(height: 3),
                            FittedBox(child: Text(tr(language, labels[i]),
                              maxLines: 1,
                              style: TextStyle(fontSize: 11,
                                fontWeight: selected == i
                                  ? FontWeight.w800 : FontWeight.w500,
                                color: selected == i ? BrainStyle.violet
                                  : BrainStyle.mutedText(context)))),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavIntent extends Intent {
  const _NavIntent(this.index);
  final int index;
}
