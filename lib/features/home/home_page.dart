import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/announcements.dart';
import '../../core/catalog.dart';
import '../../core/design/brain_style.dart';
import '../../core/localization/strings.dart';
import '../../core/state.dart';
import '../../shared/components.dart';
import 'announcement_ui.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});
  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  InAppAnnouncement? _pending;
  bool _checking = false;
  bool _presenting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_checkAnnouncements());
      // The local implementation returns immediately. A later PHP adapter
      // can refresh the cache in the background without delaying Home.
      unawaited(_refreshAnnouncements());
    });
  }

  Future<void> _refreshAnnouncements() async {
    try {
      await ref.read(announcementServiceProvider).refreshCache();
      if (mounted) await _checkAnnouncements();
    } catch (_) {
      // A failed optional refresh never affects Home or cached content.
    }
  }

  Future<void> _checkAnnouncements() async {
    if (_checking || _presenting || !mounted ||
        ref.read(announcementAutoShownProvider)) return;
    _checking = true;
    try {
      final service = ref.read(announcementServiceProvider);
      final contextInfo = currentAnnouncementContext(ref);
      final notice = await service.nextEligible(contextInfo);
      if (!mounted) return;
      if (notice == null) {
        setState(() => _pending = null);
        return;
      }
      if (ref.read(announcementAutoShownProvider) ||
          !await service.markSeen(notice.id, contextInfo) || !mounted) return;
      ref.read(announcementAutoShownProvider.notifier).state = true;
      _presenting = true;
      setState(() => _pending = notice);
      await _presentAnnouncement(notice);
    } catch (_) {
      // Optional content must never interrupt startup or gameplay.
    } finally {
      _checking = false;
      _presenting = false;
    }
  }

  Future<void> _presentAnnouncement(InAppAnnouncement notice) async {
    final service = ref.read(announcementServiceProvider);
    final language = ref.read(appProvider).language;
    final decision = await showAnnouncementPanel(
      context,
      notice,
      language: language,
      reduceMotion:
          ref.read(appProvider).preferences['reduce_motion'] == 'true',
    );
    if (!mounted) return;
    try {
      if (decision == AnnouncementDecision.primary) {
        await service.actionClicked(notice.id);
        if (notice.primaryButtonAction == InAppAnnouncement.rewardAction) {
          final granted = await service.claimReward(notice.id);
          if (!granted && mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(announcementLabel(language, 'unavailable')),
            ));
          }
        } else {
          await service.markRead(notice.id);
          final route = notice.primaryButtonAction;
          if (mounted && route != null &&
              InAppAnnouncement.safeRoutes.contains(route)) {
            context.go(route);
          }
        }
      } else if (decision == AnnouncementDecision.suppress) {
        if (notice.allowDontShowAgain) {
          await service.dontShowAgain(notice.id);
        }
      } else if (notice.dismissible) {
        await service.dismiss(notice.id);
      }
    } catch (_) {
      // Keep the rest of the app usable even if a receipt write fails.
    }
    if (mounted) {
      final next = await service.nextEligible(currentAnnouncementContext(ref));
      if (mounted) setState(() => _pending = next);
    }
  }

  Future<void> _openAnnouncementCenter() async {
    if (_presenting || _checking) return;
    _presenting = true;
    try {
      final service = ref.read(announcementServiceProvider);
      final contextInfo = currentAnnouncementContext(ref);
      late final List<InAppAnnouncement> notices;
      try {
        notices = await service.cached(contextInfo);
      } catch (_) {
        return;
      }
      if (!mounted) return;
      final language = contextInfo.language;
      final selected = await showModalBottomSheet<InAppAnnouncement>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        sheetAnimationStyle:
            ref.read(appProvider).preferences['reduce_motion'] == 'true'
                ? AnimationStyle.noAnimation
                : null,
        builder: (sheet) => SafeArea(
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 560,
                maxHeight: MediaQuery.sizeOf(sheet).height * 0.65,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(announcementLabel(language, 'title'),
                      style: Theme.of(sheet).textTheme.titleLarge),
                  ),
                  Flexible(
                    child: notices.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(announcementLabel(language, 'empty')),
                          )
                        : ListView.builder(
                            shrinkWrap: true,
                            itemCount: notices.length,
                            itemBuilder: (_, index) {
                              final notice = notices[index];
                              return ListTile(
                                leading: Icon(announcementIcon(
                                    notice.icon, notice.type)),
                                title: Text(notice.localizedTitle(language)),
                                subtitle: Text(notice.localizedMessage(language),
                                    maxLines: 2, overflow: TextOverflow.ellipsis),
                                trailing: notice.state.status ==
                                        AnnouncementStatus.unseen
                                    ? const Icon(Icons.circle, size: 8)
                                    : null,
                                onTap: () => Navigator.of(sheet).pop(notice),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      if (!mounted || selected == null) return;
      if (announcementEligible(selected, currentAnnouncementContext(ref))) {
        await service.markSeen(selected.id, currentAnnouncementContext(ref));
      }
      if (mounted) await _presentAnnouncement(selected);
    } catch (_) {
      // Local announcements are optional; never surface a database exception.
    } finally {
      _presenting = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(
      appProvider.select(
        (state) => (
          state.profile,
          state.balances,
          state.owned,
          state.streak,
          state.daily,
          state.sessions,
          state.missionRows,
          state.stats,
          state.bestScores,
        ),
      ),
    );
    final state = ref.read(appProvider);
    final dailyId = state.daily['game_id'] as String? ?? 'pattern';
    final dailyGame = gameById(dailyId);
    final recentId = state.sessions.isEmpty
        ? null
        : state.sessions.first['game_id'] as String;
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 900;
    final main = <Widget>[
      LayoutBuilder(builder: (context, constraints) {
        final greeting = Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr(state.language, 'home.welcome', {'name': state.name}),
                  style: Theme.of(context).textTheme.titleMedium),
              Text(tr(state.language, 'home.level_title', {'level': '${state.level}', 'title': levelTitle(state.level)}),
                  style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        );
        final bell = IconButton(
          tooltip: announcementLabel(state.language, 'title'),
          onPressed: _openAnnouncementCenter,
          icon: Badge(
            isLabelVisible: _pending != null,
            child: const Icon(Icons.notifications_outlined),
          ),
        );
        final currencies = [
          CurrencyChip(value: state.coins, diamond: false),
          CurrencyChip(value: state.diamonds, diamond: true),
        ];
        if (constraints.maxWidth < 500) {
          return Column(
            children: [
              Row(children: [
                PlayerPortrait(player: state, size: 54),
                const SizedBox(width: 12),
                greeting,
                bell,
              ]),
              const SizedBox(height: 12),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Wrap(spacing: 6, runSpacing: 6, children: currencies),
              ),
            ],
          );
        }
        return Row(children: [
          PlayerPortrait(player: state, size: 54),
          const SizedBox(width: 12),
          greeting,
          currencies.first,
          const SizedBox(width: 6),
          currencies.last,
          bell,
        ]);
      }),
      const SizedBox(height: 23),
      Text(tr(state.language, 'home.hero'),
          style: Theme.of(context).textTheme.headlineLarge),
      const SizedBox(height: 8),
      Text(tr(state.language, 'home.subtitle'),
          style: TextStyle(color: BrainStyle.mutedText(context))),
      const SizedBox(height: 23),
      Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: Theme.of(context).brightness == Brightness.dark
              ? [const Color(0xFF363052), const Color(0xFF242B51)]
              : [const Color(0xFFF0E9FF), const Color(0xFFDDE7FF)],
          ),
          borderRadius: BrainStyle.r30,
          boxShadow: BrainStyle.shadow(context),
        ),
        padding: const EdgeInsets.all(20),
        child: LayoutBuilder(builder: (context, bounds) {
          final showArt = bounds.maxWidth > 280;
          return Row(children: [
            Expanded(flex: 4, child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.auto_awesome_rounded,
                      color: BrainStyle.violet, size: 18),
                  const SizedBox(width: 6),
                  Flexible(child: Text(tr(state.language, 'home.challenge'),
                    style: const TextStyle(fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: BrainStyle.violet, letterSpacing: .6))),
                ]),
                const SizedBox(height: 13),
                Text(dailyGame.name, maxLines: 2,
                  style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 7),
                Text(tr(state.language, 'home.challenge_meta', {
                  'difficulty': '${state.daily['difficulty'] ?? ''}',
                }), style: TextStyle(fontSize: 12,
                  color: BrainStyle.mutedText(context))),
                const SizedBox(height: 18),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: BrainStyle.violet,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 48),
                  ),
                  onPressed: state.daily['completed'] == 1 ? null : () =>
                    context.push('/play/$dailyId?mode=daily&difficulty=${state.daily['difficulty']}'),
                  icon: Icon(state.daily['completed'] == 1
                    ? Icons.check_rounded : Icons.play_arrow_rounded),
                  label: Text(state.daily['completed'] == 1
                    ? tr(state.language, 'home.completed')
                    : tr(state.language, 'home.play_challenge'),
                    maxLines: 2, overflow: TextOverflow.ellipsis),
                ),
              ],
            )),
            if (showArt) ...[
              const SizedBox(width: 8),
              Expanded(flex: 2, child: BrainArtwork(
                icon: dailyGame.icon,
                color: BrainStyle.violet,
                size: bounds.maxWidth > 470 ? 120 : 82)),
            ],
          ]);
        }),
      ),
      SectionHeading(tr(state.language, 'quick')),
      Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final game in [games[2], games[4], games[17]])
            SizedBox(
              width: wide ? 190 : (width < 360 ? width - 32 : (width - 44) / 2),
              child: Container(
                decoration: BoxDecoration(
                  gradient: BrainStyle.gradient(context,
                    BrainStyle.categoryColor(game.area.name)),
                  borderRadius: BrainStyle.r24,
                ),
                child: Material(color: Colors.transparent, child: InkWell(
                  borderRadius: BrainStyle.r24,
                  onTap: () => context.push('/game/${game.id}'),
                  child: Padding(padding: const EdgeInsets.all(15), child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      BrainArtwork(icon: game.icon,
                        color: BrainStyle.categoryColor(game.area.name), size: 55),
                      const SizedBox(height: 12),
                      Text(game.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text(game.area.name, style: TextStyle(
                        color: BrainStyle.mutedText(context), fontSize: 12)),
                    ],
                  )),
                )),
              ),
            ),
        ],
      ),
      if (recentId != null) ...[
        SectionHeading(tr(state.language, 'continue')),
        GameCard(
          game: gameById(recentId),
          best: state.best(recentId),
          onTap: () => context.push('/game/$recentId'),
        ),
      ],
    ];
    final side = <Widget>[
      BrainCard(
        child: Row(
          children: [
            const Icon(
              Icons.local_fire_department_rounded,
              color: Color(0xFFE59556),
              size: 32,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr(state.language, 'home.day_streak', {'days': '${state.streakDays}'}),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const Text('Play a game today to keep it going'),
                ],
              ),
            ),
          ],
        ),
      ),
      SectionHeading(tr(state.language, 'missions')),
      ...missions.where((e) => e.period == 'daily').take(3).map((mission) {
        final row = state.missionRows
            .where((r) => r['spec_id'] == mission.id)
            .firstOrNull;
        final progress = (row?['progress'] as num?)?.toInt() ?? 0;
        return Padding(
          padding: const EdgeInsets.only(bottom: 9),
          child: BrainCard(
            onTap: () => context.go('/rewards'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        mission.title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Text('$progress/${mission.target}'),
                  ],
                ),
                const SizedBox(height: 10),
                LinearProgressIndicator(
                  value: (progress / mission.target).clamp(0.0, 1.0).toDouble(),
                  minHeight: 5,
                  borderRadius: BorderRadius.circular(8),
                ),
              ],
            ),
          ),
        );
      }),
      SectionHeading(tr(state.language, 'home.progress')),
      BrainCard(
        onTap: () => context.push('/statistics'),
        child: Row(
          children: [
            ProgressRing(
              value: state.brainScore / 1000,
              label: '${state.brainScore}',
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Brain Score',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const Text('Your BrainLoop game performance score'),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
      ),
      const SizedBox(height: 10),
      BrainCard(
        onTap: () => context.go('/rewards'),
        child: Row(
          children: [
            const Icon(Icons.leaderboard_outlined),
            const SizedBox(width: 13),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'This week',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  Text('Complete weekly missions. Leagues arrive later.'),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
      ),
    ];
    return PageFrame(
      children: wide
          ? [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: main,
                    ),
                  ),
                  const SizedBox(width: 26),
                  Expanded(flex: 2, child: Column(children: side)),
                ],
              ),
            ]
          : [...main, ...side],
    );
  }
}
