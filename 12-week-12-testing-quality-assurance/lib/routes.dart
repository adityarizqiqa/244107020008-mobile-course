import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'core/format.dart';
import 'features/ai_assistant/presentation/pages/ai_chat_page.dart';
import 'features/announcements/presentation/pages/announcement_detail_page.dart';
import 'features/announcements/presentation/pages/announcements_page.dart';
import 'features/notes/presentation/pages/notes_page.dart';

class AppRoutes {
  static const String notes = '/notes';
  static const String announcements = '/announcements';
  static const String announcementDetail = '/announcements/:id';
  static const String aiChat = '/ai-chat';
}

/// Creates an isolated [GoRouter] instance so tests never leak navigation state.
GoRouter createAppRouter({String initialLocation = AppRoutes.notes}) {
  final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');
  final shellNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'shell');

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: initialLocation,
    routes: [
      ShellRoute(
        navigatorKey: shellNavigatorKey,
        builder: (context, state, child) {
          return MainScaffold(child: child);
        },
        routes: [
          GoRoute(
            path: AppRoutes.notes,
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: NotesPage()),
          ),
          GoRoute(
            path: AppRoutes.announcements,
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: AnnouncementsPage()),
          ),
        ],
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.announcementDetail,
        builder: (context, state) {
          final id = parseIdFromRoute(state.uri.path) ?? 0;
          return AnnouncementDetailPage(id: id);
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.aiChat,
        builder: (context, state) => const AiChatPage(),
      ),
    ],
  );
}

final appRouter = createAppRouter();

class MainScaffold extends StatelessWidget {
  const MainScaffold({super.key, required this.child});

  final Widget child;

  int _calculateSelectedIndex(BuildContext context) {
    final location = GoRouterState.of(context).uri.toString();
    if (location.startsWith(AppRoutes.announcements)) {
      return 1;
    }
    return 0;
  }

  void _onItemTapped(int index, BuildContext context) {
    switch (index) {
      case 0:
        context.go(AppRoutes.notes);
        break;
      case 1:
        context.go(AppRoutes.announcements);
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedIndex = _calculateSelectedIndex(context);

    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (idx) => _onItemTapped(idx, context),
        destinations: const [
          NavigationDestination(
            key: Key('nav_notes_tab'),
            icon: Icon(Icons.note_alt_outlined),
            selectedIcon: Icon(Icons.note_alt),
            label: 'Catatan',
          ),
          NavigationDestination(
            key: Key('nav_announcements_tab'),
            icon: Icon(Icons.campaign_outlined),
            selectedIcon: Icon(Icons.campaign),
            label: 'Pengumuman',
          ),
        ],
      ),
    );
  }
}
