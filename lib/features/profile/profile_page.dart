import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/catalog.dart';
import '../../core/localization/strings.dart';
import '../../core/design/brain_style.dart';
import '../../core/data/repository.dart';
import '../../core/state.dart';
import '../../shared/components.dart';

class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(
      appProvider.select(
        (state) => (
          state.profile,
          state.balances,
          state.owned,
          state.streak,
          state.unlocked,
          state.stats,
          state.preferences,
        ),
      ),
    );
    final state = ref.read(appProvider);
    return PageFrame(
      children: [
        Row(
          children: [
            PlayerPortrait(player: state, size: 76),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    state.name,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  Text('Level ${state.level} · ${levelTitle(state.level)}'),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Settings',
              onPressed: () => context.push('/settings'),
              icon: const Icon(Icons.settings_outlined),
            ),
          ],
        ),
        const SizedBox(height: 20),
        BrainCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Level ${state.level}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const Spacer(),
                  Text(
                    '${xpIntoLevel(state.xp)} / ${100 + state.level * 40} XP',
                  ),
                ],
              ),
              const SizedBox(height: 12),
              LinearProgressIndicator(
                value: xpIntoLevel(state.xp) / (100 + state.level * 40),
                minHeight: 7,
                borderRadius: BorderRadius.circular(8),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            CurrencyChip(value: state.coins, diamond: false),
            CurrencyChip(value: state.diamonds, diamond: true),
            Chip(
              avatar: const Icon(Icons.local_fire_department, size: 17),
              label: Text('${state.streakDays} day streak'),
            ),
          ],
        ),
        const SectionHeading('Your progress'),
        _link(
          context,
          Icons.insights_outlined,
          'Statistics',
          '${state.gamesPlayed} games · Brain Score ${state.brainScore}',
          '/statistics',
        ),
        const SizedBox(height: 10),
        _link(
          context,
          Icons.calendar_month_outlined,
          'Activity',
          'Your play history',
          '/statistics',
        ),
        const SizedBox(height: 10),
        _link(
          context,
          Icons.inventory_2_outlined,
          'Collection',
          '${state.owned.length} items',
          '/inventory',
        ),
        const SizedBox(height: 10),
        _link(
          context,
          Icons.emoji_events_outlined,
          'Achievements',
          '${state.unlocked.length} / ${achievements.length}',
          '/achievements',
        ),
        SectionHeading(tr(state.language, 'profile.cloud')),
        BrainCard(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr(state.language, 'profile.save'),
              style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(tr(state.language, 'profile.local_only'),
              style: TextStyle(color: BrainStyle.mutedText(context))),
            const SizedBox(height: 13),
            if ((state.preferences['google_subject'] as String? ?? '').isNotEmpty)
              Row(children: [
                const Icon(Icons.verified_rounded, color: Color(0xFF359E78)),
                const SizedBox(width: 8),
                Expanded(child: Text(tr(state.language, 'profile.linked'))),
              ])
            else OutlinedButton.icon(
              icon: const Icon(Icons.account_circle_outlined),
              label: Text(tr(state.language, 'profile.google')),
              onPressed: () async {
                final auth = ref.read(googleAuthProvider);
                final linked = await auth.signInWithGoogle();
                if (!context.mounted) return;
                if (linked && auth.linkedSubject != null) {
                  await ref.read(appProvider.notifier)
                    .preference('google_subject', auth.linkedSubject!);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(tr(state.language, 'profile.google_unavailable'))));
                }
              },
            ),
          ],
        )),
        const SizedBox(height: 10),
        _link(
          context,
          Icons.tune_rounded,
          'Settings',
          'Language, appearance, accessibility',
          '/settings',
        ),
      ],
    );
  }

  Widget _link(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    String path,
  ) => BrainCard(
    onTap: () => context.push(path),
    child: Row(
      children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        const Icon(Icons.chevron_right_rounded),
      ],
    ),
  );
}

class StatisticsPage extends ConsumerWidget {
  const StatisticsPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appProvider.select((state) => (state.streak, state.unlocked)));
    final state = ref.read(appProvider);
    final report = ref.watch(statisticsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Statistics')),
      body: report.when(
        data: (summary) => _content(context, state, summary),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const PageFrame(
          children: [
            EmptyState(
              icon: Icons.insights_outlined,
              title: 'Statistics are unavailable',
              message: 'Your games and progress are safe. Open this page again in a moment.',
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(
    BuildContext context,
    AppSnapshot state,
    StatisticsSummary summary,
  ) {
    final popular = summary.byGame.isEmpty
        ? '—'
        : gameById(summary.byGame.first['game_id'] as String).name;
    final areaTotals = <BrainArea, (double, int)>{};
    for (final row in summary.byGame) {
      final area = gameById(row['game_id'] as String).area;
      final count = (row['games'] as num).toInt();
      final previous = areaTotals[area] ?? (0.0, 0);
      areaTotals[area] = (
        previous.$1 + (row['performance'] as num).toDouble() * count,
        previous.$2 + count,
      );
    }
    final activity = {
      for (final row in summary.activity)
        row['day'] as String: (row['games'] as num).toInt(),
    };
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return PageFrame(
      children: [
        Text(
          'Your play, at a glance.',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        const Text(
          'Brain Score reflects only your BrainLoop game performance. It is not an IQ or medical measure.',
        ),
        const SectionHeading('Overview'),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _stat(
              context,
              'Brain Score',
              '${summary.brainScore}',
              Icons.psychology_outlined,
            ),
            _stat(
              context,
              'Games',
              '${summary.games}',
              Icons.sports_esports_outlined,
            ),
            _stat(
              context,
              'Win rate',
              '${summary.games == 0 ? 0 : (summary.wins * 100 / summary.games).round()}%',
              Icons.verified_outlined,
            ),
            _stat(
              context,
              'Play time',
              '${(summary.durationMs / 60000).round()} min',
              Icons.schedule_outlined,
            ),
            _stat(
              context,
              'Streak',
              '${state.streakDays} days',
              Icons.local_fire_department_outlined,
            ),
            _stat(
              context,
              'Achievements',
              '${state.unlocked.length}',
              Icons.emoji_events_outlined,
            ),
          ],
        ),
        const SectionHeading('Brain Score trends'),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _stat(
              context,
              'Today',
              '${summary.trends['today']}',
              Icons.today_outlined,
            ),
            _stat(
              context,
              '7 days',
              '${summary.trends['week']}',
              Icons.date_range_outlined,
            ),
            _stat(
              context,
              '30 days',
              '${summary.trends['month']}',
              Icons.calendar_view_month_outlined,
            ),
            _stat(
              context,
              'All time',
              '${summary.brainScore}',
              Icons.all_inclusive,
            ),
          ],
        ),
        const SectionHeading('By skill'),
        BrainCard(
          child: Column(
            children: [
              for (final area in [
                BrainArea.memory,
                BrainArea.logic,
                BrainArea.math,
                BrainArea.focus,
                BrainArea.speed,
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 74,
                        child: Text(
                          area.name.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Expanded(
                        child: LinearProgressIndicator(
                          value: areaTotals[area] == null
                              ? 0.0
                              : (areaTotals[area]!.$1 /
                                        areaTotals[area]!.$2 /
                                        1000)
                                    .clamp(0.0, 1.0)
                                    .toDouble(),
                          minHeight: 8,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text('${areaTotals[area]?.$2 ?? 0}'),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SectionHeading('Activity · last 12 weeks'),
        BrainCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 132,
                child: GridView.builder(
                  scrollDirection: Axis.horizontal,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: 84,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    mainAxisSpacing: 4,
                    crossAxisSpacing: 4,
                  ),
                  itemBuilder: (context, i) {
                    final day = today.subtract(Duration(days: 83 - i));
                    final count = activity[dayKey(day)] ?? 0;
                    return Tooltip(
                      message: '${dayKey(day)} · $count games',
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primary
                              .withValues(
                                alpha: count == 0
                                    ? .08
                                    : min(.25 + count * .15, 1.0),
                              ),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 9),
              Text(
                '${activity.values.fold<int>(0, (a, b) => a + b)} games logged in the recent activity window',
              ),
            ],
          ),
        ),
        const SectionHeading('Personal records'),
        if (summary.byGame.isEmpty)
          const EmptyState(
            icon: Icons.bar_chart,
            title: 'Your story starts here',
            message: 'Play a game to see your records.',
          ),
        ...summary.byGame.map((row) {
          final game = gameById(row['game_id'] as String);
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: BrainCard(
              child: Row(
                children: [
                  Icon(game.icon),
                  const SizedBox(width: 12),
                  Expanded(child: Text(game.name)),
                  Text('Best ${row['best']}'),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 10),
        Text('Most played: $popular'),
        const SizedBox(height: 8),
        Text('Longest streak: ${state.streak['best_days'] ?? 0} days'),
        const SizedBox(height: 8),
        Text('Collection: ${state.owned.length} / ${cosmetics.length} items'),
      ],
    );
  }

  Widget _stat(
    BuildContext context,
    String label,
    String value,
    IconData icon,
  ) => SizedBox(
    width: 160,
    height: 116,
    child: BrainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary),
          const Spacer(),
          Text(value, style: Theme.of(context).textTheme.titleLarge),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    ),
  );
}

class AchievementsPage extends ConsumerWidget {
  const AchievementsPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unlocked = ref.watch(achievementStateProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Achievements')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 850),
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 90),
              itemCount: achievements.length + 1,
              itemBuilder: (context, index) {
                if (index == 0)
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: Text(
                      '${unlocked.length} of ${achievements.length} unlocked',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                  );
                final spec = achievements[index - 1];
                final earned = unlocked.contains(spec.id);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: BrainCard(
                    child: Row(
                      children: [
                        Icon(
                          earned ? spec.icon : Icons.lock_outline,
                          color: earned
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).disabledColor,
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                spec.name,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                spec.description,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          earned ? '✓' : '+${spec.rewardCoins}',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
