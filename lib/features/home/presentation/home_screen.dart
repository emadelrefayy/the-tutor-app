import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../balance/presentation/balance_card.dart';
import '../../characters/presentation/characters_screen.dart';
import '../../content/presentation/content_status_card.dart';
import '../../content/presentation/subject_offerings_card.dart';
import '../../play/presentation/play_view.dart';
import '../../school/presentation/school_type_controller.dart';
import '../../school/presentation/school_type_screen.dart';
import '../../dashboard/presentation/dashboard_screen.dart';
import '../../leaderboard/presentation/leaderboard_screen.dart';
import '../../presence/presentation/online_badge.dart';
import '../../presence/presentation/presence_controller.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../../core/l10n/strings.dart';

/// The shell the game screens will live inside.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    // Watching presence here keeps the channel open while the app is on screen.
    ref.watch(presenceProvider);

    final pages = [
      const _PlayTab(),
      const LeaderboardScreen(),
      const CharactersScreen(),
      const _MeTab(),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) => setState(() => _index = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.play_circle_outline),
            selectedIcon: Icon(Icons.play_circle),
            label: Strings.tabPlay,
          ),
          NavigationDestination(
            icon: Icon(Icons.leaderboard_outlined),
            selectedIcon: Icon(Icons.leaderboard),
            label: Strings.tabBoard,
          ),
          NavigationDestination(
            icon: Icon(Icons.emoji_people_outlined),
            selectedIcon: Icon(Icons.emoji_people),
            label: Strings.tabCharacters,
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: Strings.tabMe,
          ),
        ],
      ),
    );
  }
}

class _PlayTab extends ConsumerWidget {
  const _PlayTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(currentSessionProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text('${Strings.greeting} ${session?.displayName ?? ''}'),
        actions: const [
          Padding(
            padding: EdgeInsetsDirectional.only(end: 12),
            child: Center(child: OnlineBadge()),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          const BalanceCard(),
          const SizedBox(height: 16),
          const ContentStatusCard(),
          const SizedBox(height: 16),
          const PlayView(),
          const SizedBox(height: 16),
          const SubjectOfferingsCard(),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              Strings.playLocalNote,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MeTab extends ConsumerWidget {
  const _MeTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(currentSessionProvider);
    final school = ref.watch(schoolTypeProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text(Strings.tabMe)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person)),
              title: Text(session?.displayName ?? ''),
              subtitle: Text('${Strings.boardGrade} ${session?.grade ?? ''}'),
            ),
          ),
          const SizedBox(height: 12),
          ListTile(
            leading: const Icon(Icons.translate_rounded),
            title: const Text('نوع المدرسة'),
            subtitle: Text(school?.detail ?? 'لسه ما اخترتش'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(school?.shortLabel ?? '',
                    style: theme.textTheme.labelLarge),
                const Icon(Icons.chevron_left),
              ],
            ),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const SchoolTypeScreen(canGoBack: true),
              ),
            ),
          ),
          const SizedBox(height: 12),
          ListTile(
            leading: const Icon(Icons.school_outlined),
            title: const Text(Strings.dashboardTitle),
            trailing: const Icon(Icons.chevron_left),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const DashboardScreen(),
              ),
            ),
          ),
          const SizedBox(height: 24),
          OutlinedButton(
            onPressed: () async {
              // A classroom phone is shared: the next child answers for
              // themselves rather than inheriting this one's school type.
              await ref.read(schoolTypeControllerProvider.notifier).forget();
              await ref.read(authControllerProvider.notifier).signOut();
            },
            child: Text(
              'خروج',
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        ],
      ),
    );
  }
}
