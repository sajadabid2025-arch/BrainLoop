import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/catalog.dart';
import '../../core/design/brain_style.dart';
import '../../core/localization/strings.dart';
import '../../core/state.dart';
import '../../shared/components.dart';

class RewardsPage extends ConsumerWidget {
  const RewardsPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(
      appProvider.select(
        (state) =>
            (state.balances, state.streak, state.unlocked, state.loginClaimed),
      ),
    );
    final state = ref.read(appProvider);
    return PageFrame(
      children: [
        Text(
          tr(state.language, 'rewards.hero'),
          style: Theme.of(context).textTheme.headlineLarge,
        ),
        const SizedBox(height: 8),
        Text(tr(state.language, 'rewards.subtitle')),
        const SizedBox(height: 22),
        Row(
          children: [
            CurrencyChip(value: state.coins, diamond: false),
            const SizedBox(width: 8),
            CurrencyChip(value: state.diamonds, diamond: true),
          ],
        ),
        SectionHeading(tr(state.language, 'rewards.today')),
        BrainCard(
          child: Row(
            children: [
              const Icon(Icons.card_giftcard, size: 32),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Daily login',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const Text('Collect 50 coins once each day'),
                  ],
                ),
              ),
              FilledButton(
                onPressed: state.loginClaimed
                    ? null
                    : () async {
                        try {
                          await ref.read(appProvider.notifier).claimLogin();
                        } catch (e) {
                          if (context.mounted) showFriendlyError(context, e);
                        }
                      },
                child: Text(state.loginClaimed ? 'Claimed' : 'Claim'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        BrainCard(
          child: Row(
            children: [
              const Icon(
                Icons.local_fire_department_rounded,
                color: Color(0xFFE59253),
                size: 32,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${state.streakDays} day streak',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const Text('Play once today to continue your streak.'),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        BrainCard(
          child: Row(
            children: [
              const Icon(Icons.ac_unit_rounded, size: 30),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Streak freeze · ${state.streak['freezes'] ?? 0} owned',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const Text('Covers one missed day. 8 diamonds.'),
                  ],
                ),
              ),
              TextButton(
                onPressed: () async {
                  try {
                    await ref.read(appProvider.notifier).buyStreakFreeze();
                  } catch (e) {
                    if (context.mounted) showFriendlyError(context, e);
                  }
                },
                child: const Text('Get'),
              ),
            ],
          ),
        ),
        SectionHeading(tr(state.language, 'rewards.daily_missions')),
        ...missions
            .where((e) => e.period == 'daily')
            .map((spec) => _MissionCard(spec)),
        SectionHeading(tr(state.language, 'rewards.weekly_missions')),
        ...missions
            .where((e) => e.period == 'weekly')
            .map((spec) => _MissionCard(spec)),
        SectionHeading(tr(state.language, 'achievements')),
        BrainCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${state.unlocked.length} / ${achievements.length} unlocked',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value: state.unlocked.length / achievements.length,
                borderRadius: BorderRadius.circular(8),
              ),
              const SizedBox(height: 10),
              ...achievements
                  .where((a) => state.unlocked.contains(a.id))
                  .take(3)
                  .map(
                    (a) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.emoji_events_outlined),
                      title: Text(a.name),
                    ),
                  ),
              if (state.unlocked.isEmpty)
                const Text('Your first achievement is one game away.'),
            ],
          ),
        ),
        SectionHeading(tr(state.language, 'rewards.watch_earn')),
        BrainCard(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr(state.language, 'rewards.ad_optional'),
              style: TextStyle(color: BrainStyle.mutedText(context))),
            const SizedBox(height: 12),
            Wrap(spacing: 10, runSpacing: 8, children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.toll_rounded, color: BrainStyle.gold),
                label: Text(tr(state.language, 'rewards.ad_coins')),
                onPressed: () => _watchAd(context, ref, 'watch_coins',
                  'coins', 25),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.diamond_rounded, color: BrainStyle.blue),
                label: Text(tr(state.language, 'rewards.ad_diamonds')),
                onPressed: () => _watchAd(context, ref, 'watch_diamonds',
                  'diamonds', 2),
              ),
            ]),
          ],
        )),
      ],
    );
  }

  Future<void> _watchAd(BuildContext context, WidgetRef ref,
      String placement, String currency, int amount) async {
    final state = ref.read(appProvider);
    // No artificial reward when the ad is unavailable or skipped.
    final earned = await ref.read(mobileAdsProvider).showRewarded(placement);
    if (!context.mounted) return;
    if (!earned) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(tr(state.language, 'rewards.ad_unavailable'))));
      return;
    }
    final granted = await ref.read(appProvider.notifier).grantAdReward(
      const Uuid().v4(), placement, currency, amount);
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(tr(state.language, granted
        ? 'rewards.ad_received' : 'rewards.ad_limit'))));
  }
}

class _MissionCard extends ConsumerWidget {
  const _MissionCard(this.spec);
  final MissionSpec spec;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(missionStateProvider);
    final state = ref.read(appProvider);
    final row = state.missionRows
        .where((e) => e['spec_id'] == spec.id)
        .firstOrNull;
    final progress = (row?['progress'] as num?)?.toInt() ?? 0;
    final claimed = row?['claimed'] == 1;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: BrainCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    spec.title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Text(
                  '+${spec.coins} coins',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            LinearProgressIndicator(
              value: (progress / spec.target).clamp(0.0, 1.0).toDouble(),
              minHeight: 6,
              borderRadius: BorderRadius.circular(8),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Text('$progress / ${spec.target}'),
                const Spacer(),
                if (claimed)
                  const Icon(Icons.check_circle, color: Color(0xFF54A47B))
                else if (progress >= spec.target)
                  TextButton(
                    onPressed: () async {
                      try {
                        await ref.read(appProvider.notifier).claimMission(spec);
                      } catch (e) {
                        if (context.mounted) showFriendlyError(context, e);
                      }
                    },
                    child: const Text('Claim reward'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
