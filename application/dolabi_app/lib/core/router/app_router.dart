import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/closet/presentation/closet_screen.dart';
import '../../features/closet/presentation/item_detail_screen.dart';
import '../../features/closet/presentation/item_editor_screen.dart';
import '../../features/auth/presentation/auth_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/laundry/presentation/laundry_screen.dart';
import '../../features/onboarding/presentation/onboarding_screens.dart';
import '../../features/outfits/presentation/outfits_screen.dart';
import '../../features/planner/presentation/planner_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/stats/presentation/stats_screen.dart';
import '../../features/try_on/presentation/try_on_screen.dart';
import '../../core/l10n/generated/app_localizations.dart';
import 'app_route_observer.dart';

final GoRouter appRouter = GoRouter(
  initialLocation: '/splash',
  routes: [
    GoRoute(
      path: '/splash',
      pageBuilder: (context, state) =>
          _fadeSlidePage(state, const SplashScreen()),
    ),
    GoRoute(
      path: '/auth',
      pageBuilder: (context, state) => _fadeSlidePage(
        state,
        AuthScreen(
          createAccount: state.uri.queryParameters['mode'] == 'create',
        ),
      ),
    ),
    GoRoute(
      path: '/onboarding',
      pageBuilder: (context, state) =>
          _fadeSlidePage(state, const OnboardingScreen()),
    ),
    GoRoute(
      path: '/setup',
      pageBuilder: (context, state) =>
          _fadeSlidePage(state, const ProfileSetupScreen()),
    ),
    ShellRoute(
      observers: [appRouteObserver],
      builder: (context, state, child) => _DolabiShell(
        selectedIndex: _locationToIndex(state.uri.path),
        child: child,
      ),
      routes: [
        GoRoute(path: '/home', builder: (context, state) => const HomeScreen()),
        GoRoute(
          path: '/closet',
          builder: (context, state) => const ClosetScreen(),
        ),
        GoRoute(
          path: '/outfits',
          builder: (context, state) => const OutfitsScreen(),
        ),
        GoRoute(
          path: '/planner',
          builder: (context, state) => const PlannerScreen(),
        ),
        GoRoute(
          path: '/profile',
          builder: (context, state) => const ProfileScreen(),
        ),
      ],
    ),
    GoRoute(
      path: '/add-item',
      builder: (context, state) => const ItemEditorScreen(),
    ),
    GoRoute(
      path: '/edit-item/:id',
      builder: (context, state) =>
          ItemEditorScreen(itemId: int.parse(state.pathParameters['id']!)),
    ),
    GoRoute(
      path: '/item/:id',
      builder: (context, state) =>
          ItemDetailScreen(itemId: int.parse(state.pathParameters['id']!)),
    ),
    GoRoute(
      path: '/builder',
      builder: (context, state) => OutfitBuilderScreen(
        outfitId: int.tryParse(state.uri.queryParameters['outfitId'] ?? ''),
      ),
    ),
    GoRoute(
      path: '/try-on',
      builder: (context, state) => TryOnScreen(
        initialItemIds: (state.uri.queryParameters['outfitId'] ?? '')
            .split(',')
            .where((value) => value.isNotEmpty)
            .map(int.parse)
            .toList(),
      ),
    ),
    GoRoute(
      path: '/laundry',
      builder: (context, state) => const LaundryScreen(),
    ),
    GoRoute(path: '/stats', builder: (context, state) => const StatsScreen()),
    GoRoute(path: '/about', builder: (context, state) => const AboutScreen()),
  ],
  errorBuilder: (context, state) => Scaffold(
    body: Center(
      child: Text(AppLocalizations.of(context)?.errorGeneric ?? 'Dolabi'),
    ),
  ),
);

CustomTransitionPage<void> _fadeSlidePage(
  GoRouterState state,
  Widget child,
) => CustomTransitionPage<void>(
  key: state.pageKey,
  child: child,
  transitionDuration: const Duration(milliseconds: 320),
  reverseTransitionDuration: const Duration(milliseconds: 260),
  transitionsBuilder: (context, animation, secondaryAnimation, child) {
    final slide = Tween<Offset>(
      begin: const Offset(0.035, 0),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic));
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(position: slide, child: child),
    );
  },
);

class _DolabiShell extends StatelessWidget {
  const _DolabiShell({required this.selectedIndex, required this.child});

  final int selectedIndex;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) {
          if (index == 2) {
            context.push('/add-item');
            return;
          }
          final route = switch (index) {
            0 => '/home',
            1 => '/closet',
            3 => '/outfits',
            _ => '/profile',
          };
          context.go(route);
        },
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home_rounded),
            label: strings.home,
          ),
          NavigationDestination(
            icon: const Icon(Icons.checkroom_outlined),
            selectedIcon: const Icon(Icons.checkroom_rounded),
            label: strings.closet,
          ),
          NavigationDestination(
            icon: const Icon(Icons.add_circle_outline_rounded, size: 32),
            selectedIcon: const Icon(Icons.add_circle_rounded, size: 32),
            label: strings.addItem,
          ),
          NavigationDestination(
            icon: const Icon(Icons.style_outlined),
            selectedIcon: const Icon(Icons.style_rounded),
            label: strings.outfits,
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline_rounded),
            selectedIcon: const Icon(Icons.person_rounded),
            label: strings.profile,
          ),
        ],
      ),
    );
  }
}

int _locationToIndex(String path) {
  if (path.startsWith('/closet')) return 1;
  if (path.startsWith('/outfits')) return 3;
  if (path.startsWith('/profile')) return 4;
  return 0;
}
