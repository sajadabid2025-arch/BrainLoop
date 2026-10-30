import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../catalog.dart';
import 'database.dart';

const _uuid = Uuid();
String dayKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
String weekKey(DateTime date) {
  final monday = DateTime(
    date.year,
    date.month,
    date.day,
  ).subtract(Duration(days: date.weekday - 1));
  return dayKey(monday);
}

int stableHash(String input) {
  var value = 2166136261;
  for (final code in input.codeUnits) {
    value = ((value ^ code) * 16777619) & 0x7fffffff;
  }
  return value;
}

class DailySelection {
  const DailySelection(this.day, this.gameId, this.difficulty);
  final String day, gameId, difficulty;
}

DailySelection dailySelection(DateTime date, String installationId) {
  final day = dayKey(date);
  final hash = stableHash('brainloop:v1:$day:$installationId');
  final pool = games.where((g) => !g.wordGame).toList();
  return DailySelection(
    day,
    pool[hash % pool.length].id,
    GameDifficulty.values[(hash ~/ pool.length) % 3].name,
  );
}

class StreakTransition {
  const StreakTransition(
    this.days,
    this.best,
    this.consumeFreeze,
    this.changed,
  );
  final int days, best;
  final bool consumeFreeze, changed;
}

StreakTransition advanceStreak({
  required String? lastDay,
  required DateTime today,
  required int current,
  required int best,
  required int freezes,
}) {
  if (lastDay == null)
    return StreakTransition(1, best < 1 ? 1 : best, false, true);
  final previous = DateTime.parse('${lastDay}T00:00:00Z');
  final now = DateTime.utc(today.year, today.month, today.day);
  final difference = now.difference(previous).inDays;
  if (difference <= 0) return StreakTransition(current, best, false, false);
  final freeze = difference == 2 && freezes > 0;
  final next = difference == 1 || freeze ? current + 1 : 1;
  return StreakTransition(next, next > best ? next : best, freeze, true);
}

class GameResult {
  const GameResult({
    required this.sessionId,
    required this.gameId,
    required this.mode,
    required this.difficulty,
    required this.score,
    required this.rounds,
    required this.correct,
    required this.durationMs,
    this.victory,
    this.previousBest = 0,
  });
  final String sessionId, gameId, mode, difficulty;
  final int score, rounds, correct, durationMs;

  /// A timed-out or interrupted run cannot become a win merely because its
  /// partial score happens to contain more correct than wrong answers.
  final bool? victory;
  final int previousBest;
  bool get won => victory ?? correct > rounds / 2;
  int get xp => 15 + correct * 12 + score ~/ 60;
  int get coins => 12 + correct * 8 + score ~/ 50;
}

/// Comparable game performance (0–1000), never a measure of intelligence.
/// The round count and difficulty are part of the denominator so an Endless
/// session cannot inflate the score merely by playing longer.
int normalizedGameScore(GameResult result) {
  final difficulty = GameDifficulty.values.firstWhere(
    (value) => value.name == result.difficulty,
    orElse: () => GameDifficulty.easy,
  );
  if (result.rounds <= 0) return 0;
  return (result.score *
          1000 ~/
          (result.rounds * (125 + 30 * difficulty.index)))
      .clamp(0, 1000);
}

class StatisticsSummary {
  const StatisticsSummary({
    required this.overview,
    required this.trends,
    required this.byGame,
    required this.activity,
  });
  final Map<String, dynamic> overview;
  final Map<String, int> trends;
  final List<Map<String, dynamic>> byGame, activity;
  int get games => (overview['games'] as num?)?.toInt() ?? 0;
  int get wins => (overview['wins'] as num?)?.toInt() ?? 0;
  int get durationMs => (overview['duration'] as num?)?.toInt() ?? 0;
  int get brainScore => (trends['all'] ?? 0);
}

class AppSnapshot {
  const AppSnapshot({
    required this.profile,
    required this.balances,
    required this.preferences,
    required this.owned,
    required this.sessions,
    required this.missionRows,
    required this.unlocked,
    required this.activity,
    required this.streak,
    required this.daily,
    required this.loginClaimed,
    required this.stats,
    required this.bestScores,
  });
  final Map<String, dynamic> profile,
      balances,
      preferences,
      streak,
      daily,
      stats;
  final Map<String, int> bestScores;
  final List<Map<String, dynamic>> owned, sessions, missionRows, activity;
  final Set<String> unlocked;
  final bool loginClaimed;
  int get coins => (balances['coins'] as num?)?.toInt() ?? 0;
  int get diamonds => (balances['diamonds'] as num?)?.toInt() ?? 0;
  int get xp => (profile['xp'] as num?)?.toInt() ?? 0;
  int get level => levelForXp(xp);
  String get name => profile['name'] as String? ?? 'Explorer';
  String get language => profile['language'] as String? ?? 'en';
  String get themeId => preferences['theme'] as String? ?? 'theme_0';
  int get streakDays => (streak['current_days'] as num?)?.toInt() ?? 0;
  bool owns(String id) => owned.any((e) => e['item_id'] == id);
  bool favorite(String id) =>
      owned.any((e) => e['item_id'] == id && e['favorite'] == 1);
  int best(String gameId) => bestScores[gameId] ?? 0;
  int get gamesPlayed => (stats['games'] as num?)?.toInt() ?? 0;
  int get brainScore => (stats['brain_score'] as num?)?.round() ?? 0;

  AppSnapshot copyWith({
    Map<String, dynamic>? profile,
    Map<String, dynamic>? balances,
    Map<String, dynamic>? preferences,
    List<Map<String, dynamic>>? owned,
    List<Map<String, dynamic>>? sessions,
    List<Map<String, dynamic>>? missionRows,
    Set<String>? unlocked,
    List<Map<String, dynamic>>? activity,
    Map<String, dynamic>? streak,
    Map<String, dynamic>? daily,
    bool? loginClaimed,
    Map<String, dynamic>? stats,
    Map<String, int>? bestScores,
  }) => AppSnapshot(
    profile: profile ?? this.profile,
    balances: balances ?? this.balances,
    preferences: preferences ?? this.preferences,
    owned: owned ?? this.owned,
    sessions: sessions ?? this.sessions,
    missionRows: missionRows ?? this.missionRows,
    unlocked: unlocked ?? this.unlocked,
    activity: activity ?? this.activity,
    streak: streak ?? this.streak,
    daily: daily ?? this.daily,
    loginClaimed: loginClaimed ?? this.loginClaimed,
    stats: stats ?? this.stats,
    bestScores: bestScores ?? this.bestScores,
  );
}

enum AppDomain {
  profile,
  wallet,
  settings,
  inventory,
  missions,
  achievements,
  activity,
  streak,
  daily,
  loginClaim,
  records,
}

class InsufficientFunds implements Exception {
  const InsufficientFunds();
}

class AlreadyOwned implements Exception {
  const AlreadyOwned();
}

class LocalRepository {
  LocalRepository(this.db, this.installationId);
  final BrainDatabase db;
  final String installationId;

  Future<void> initialize({
    String language = 'en',
    String character = 'character_0',
  }) async {
    await db.transaction(() async {
      final existing = await db.one('SELECT id FROM profile LIMIT 1');
      if (existing == null) {
        final now = DateTime.now().toUtc().toIso8601String();
        await db.customStatement(
          'INSERT INTO profile VALUES (?, ?, ?, ?, ?, ?, 0, ?)',
          [
            _uuid.v4(),
            installationId,
            'Explorer',
            'avatar_0',
            character,
            language,
            now,
          ],
        );
        await db.customStatement(
          "INSERT INTO balances VALUES ('coins', 0), ('diamonds', 0)",
        );
        await db.customStatement('INSERT INTO streak (id) VALUES (1)');
        for (final id in <String>['avatar_0', 'theme_0', character]) {
          await db.customStatement(
            'INSERT OR IGNORE INTO inventory (item_id,kind,acquired_at,equipped) VALUES (?,?,?,1)',
            [id, cosmeticById(id).kind, now],
          );
        }
        await db.customStatement(
          "INSERT INTO preferences VALUES ('theme','theme_0'),('sound','true'),('haptics','true'),('reduce_motion','false'),('reduce_effects','false'),('high_contrast','false'),('large_text','false')",
        );
        await _wallet('coins', 250, 'welcome', 'onboarding', 'starter');
        await _wallet('diamonds', 10, 'welcome', 'onboarding', 'starter');
        await _event('profile_created', {'guest': true});
      }
      await _ensureDaily(DateTime.now());
    });
    await recordOpen();
  }

  Future<void> recordOpen() async => db.transaction(() async {
    await _event('app_opened', {});
  });
  Future<void> recordClose() async => db.transaction(() async {
    await _event('app_closed', {});
  });

  // Used by the local announcement cache to append compact future-sync events
  // inside the same SQLite transaction as its receipt mutation.
  Future<void> queueAnnouncementEvent(
    String type,
    Map<String, Object?> payload,
  ) => _event(type, payload);

  Future<void> _event(String type, Map<String, Object?> payload) async {
    await db.customStatement(
      'INSERT INTO events (id,installation_id,event_type,payload_json,created_at,synced) VALUES (?,?,?,?,?,0)',
      [
        _uuid.v4(),
        installationId,
        type,
        jsonEncode(payload),
        DateTime.now().toUtc().toIso8601String(),
      ],
    );
  }

  Future<int> _wallet(
    String currency,
    int amount,
    String type,
    String source,
    String reference,
  ) async {
    if (amount == 0 || !['coins', 'diamonds'].contains(currency))
      throw ArgumentError('Invalid wallet operation');
    final row = await db.one('SELECT amount FROM balances WHERE currency=?', [
      Variable.withString(currency),
    ]);
    final before = (row?['amount'] as num?)?.toInt() ?? 0;
    final after = before + amount;
    if (after < 0) throw const InsufficientFunds();
    await db.customStatement('UPDATE balances SET amount=? WHERE currency=?', [
      after,
      currency,
    ]);
    await db.customStatement(
      'INSERT INTO wallet_transactions VALUES (?,?,?,?,?,?,?,?,?)',
      [
        _uuid.v4(),
        currency,
        amount,
        type,
        source,
        reference,
        before,
        after,
        DateTime.now().toUtc().toIso8601String(),
      ],
    );
    await _event(amount > 0 ? '${currency}_earned' : '${currency}_spent', {
      'currency': currency,
      'amount': amount,
      'balance': after,
      'reference': reference,
    });
    return after;
  }

  Future<void> _ensureDaily(DateTime now) async {
    final daily = dailySelection(now, installationId);
    await db.customStatement(
      'INSERT OR IGNORE INTO daily_challenges (day,game_id,difficulty) VALUES (?,?,?)',
      [daily.day, daily.gameId, daily.difficulty],
    );
    for (final mission in missions) {
      final period = mission.period == 'daily' ? dayKey(now) : weekKey(now);
      await db.customStatement(
        'INSERT OR IGNORE INTO missions (id,spec_id,period_key,target) VALUES (?,?,?,?)',
        ['${mission.id}:$period', mission.id, period, mission.target],
      );
    }
  }

  Future<AppSnapshot> snapshot() async {
    await db.transaction(() async {
      await _ensureDaily(DateTime.now());
    });
    final profile = await db.one('SELECT * FROM profile LIMIT 1') ?? {};
    final balanceRows = await db.rows('SELECT currency,amount FROM balances');
    final prefRows = await db.rows('SELECT key,value FROM preferences');
    final bestRows = await db.rows(
      'SELECT game_id,MAX(score) AS best FROM sessions GROUP BY game_id',
    );
    final day = dayKey(DateTime.now());
    final week = weekKey(DateTime.now());
    return AppSnapshot(
      profile: profile,
      balances: {
        for (final e in balanceRows) e['currency'] as String: e['amount'],
      },
      preferences: {for (final e in prefRows) e['key'] as String: e['value']},
      owned: await db.rows('SELECT * FROM inventory ORDER BY acquired_at DESC'),
      // The shell only needs "continue playing" and recent results. History
      // and aggregates are fetched by their own bounded statistics query.
      sessions: await db.rows(
        'SELECT * FROM sessions ORDER BY played_at DESC LIMIT 20',
      ),
      missionRows: await db.rows(
        'SELECT * FROM missions WHERE period_key=? OR period_key=?',
        [Variable.withString(day), Variable.withString(week)],
      ),
      unlocked: (await db.rows('SELECT id FROM achievements'))
          .map((e) => e['id'] as String)
          .toSet(),
      activity: await db.rows(
        'SELECT * FROM activity ORDER BY day DESC LIMIT 84',
      ),
      streak: await db.one('SELECT * FROM streak WHERE id=1') ?? {},
      daily:
          await db.one('SELECT * FROM daily_challenges WHERE day=?', [
            Variable.withString(day),
          ]) ??
          {},
      loginClaimed:
          await db.one('SELECT id FROM claims WHERE id=?', [
            Variable.withString('login:$day'),
          ]) !=
          null,
      stats:
          await db.one('''SELECT (SELECT COUNT(*) FROM sessions) AS games,
        (SELECT AVG(normalized_score) FROM (SELECT normalized_score FROM sessions
          ORDER BY played_at DESC LIMIT 30)) AS brain_score''') ??
          {},
      bestScores: {
        for (final e in bestRows)
          e['game_id'] as String: (e['best'] as num).toInt(),
      },
    );
  }

  /// Reloads only the domains touched by a mutation. Unchanged collections
  /// keep their identity, allowing Riverpod `select` listeners to stay quiet.
  Future<AppSnapshot> refreshDomains(
    AppSnapshot previous,
    Set<AppDomain> domains,
  ) async {
    if (domains.isEmpty) return previous;
    if (domains.contains(AppDomain.daily) ||
        domains.contains(AppDomain.missions)) {
      await db.transaction(() async => _ensureDaily(DateTime.now()));
    }
    final today = dayKey(DateTime.now());
    final week = weekKey(DateTime.now());
    final balanceRows = domains.contains(AppDomain.wallet)
        ? await db.rows('SELECT currency,amount FROM balances')
        : null;
    final prefRows = domains.contains(AppDomain.settings)
        ? await db.rows('SELECT key,value FROM preferences')
        : null;
    final bestRows = domains.contains(AppDomain.records)
        ? await db.rows(
            'SELECT game_id,MAX(score) AS best FROM sessions GROUP BY game_id',
          )
        : null;
    return previous.copyWith(
      profile: domains.contains(AppDomain.profile)
          ? await db.one('SELECT * FROM profile LIMIT 1') ?? {}
          : null,
      balances: balanceRows == null
          ? null
          : {
              for (final row in balanceRows)
                row['currency'] as String: row['amount'],
            },
      preferences: prefRows == null
          ? null
          : {for (final row in prefRows) row['key'] as String: row['value']},
      owned: domains.contains(AppDomain.inventory)
          ? await db.rows('SELECT * FROM inventory ORDER BY acquired_at DESC')
          : null,
      sessions: domains.contains(AppDomain.records)
          ? await db.rows(
              'SELECT * FROM sessions ORDER BY played_at DESC LIMIT 20',
            )
          : null,
      missionRows: domains.contains(AppDomain.missions)
          ? await db.rows(
              'SELECT * FROM missions WHERE period_key=? OR period_key=?',
              [Variable.withString(today), Variable.withString(week)],
            )
          : null,
      unlocked: domains.contains(AppDomain.achievements)
          ? (await db.rows('SELECT id FROM achievements'))
                .map((row) => row['id'] as String)
                .toSet()
          : null,
      activity: domains.contains(AppDomain.activity)
          ? await db.rows('SELECT * FROM activity ORDER BY day DESC LIMIT 84')
          : null,
      streak: domains.contains(AppDomain.streak)
          ? await db.one('SELECT * FROM streak WHERE id=1') ?? {}
          : null,
      daily: domains.contains(AppDomain.daily)
          ? await db.one('SELECT * FROM daily_challenges WHERE day=?', [
                  Variable.withString(today),
                ]) ??
                {}
          : null,
      loginClaimed: domains.contains(AppDomain.loginClaim)
          ? await db.one('SELECT id FROM claims WHERE id=?', [
                  Variable.withString('login:$today'),
                ]) !=
                null
          : null,
      stats: domains.contains(AppDomain.records)
          ? await db.one('''SELECT (SELECT COUNT(*) FROM sessions) AS games,
              (SELECT AVG(normalized_score) FROM (SELECT normalized_score FROM sessions
                ORDER BY played_at DESC LIMIT 30)) AS brain_score''') ??
                {}
          : null,
      bestScores: bestRows == null
          ? null
          : {
              for (final row in bestRows)
                row['game_id'] as String: (row['best'] as num).toInt(),
            },
    );
  }

  Future<List<Map<String, dynamic>>> sessionsPage({
    int offset = 0,
    int limit = 30,
  }) => db.rows(
    'SELECT * FROM sessions ORDER BY played_at DESC LIMIT ? OFFSET ?',
    [
      Variable.withInt(limit.clamp(1, 100)),
      Variable.withInt(offset < 0 ? 0 : offset),
    ],
  );

  /// Loaded only when Statistics is opened. All work scales with fixed SQL
  /// aggregates and 24 game groups, never with Dart session objects.
  Future<StatisticsSummary> statistics() async {
    final today = DateTime.now();
    String since(int days) => dayKey(
      DateTime(
        today.year,
        today.month,
        today.day,
      ).subtract(Duration(days: days - 1)),
    );
    final overview =
        await db.one('''SELECT COUNT(*) AS games,
      COALESCE(SUM(won),0) AS wins,
      COALESCE(SUM(duration_ms),0) AS duration,
      COALESCE(AVG(duration_ms),0) AS average_session,
      COALESCE(MAX(score),0) AS best FROM sessions''') ??
        {};
    final trendsRow =
        await db.one(
          '''SELECT
      COALESCE(AVG(CASE WHEN played_day >= ? THEN normalized_score END),0) AS today,
      COALESCE(AVG(CASE WHEN played_day >= ? THEN normalized_score END),0) AS week,
      COALESCE(AVG(CASE WHEN played_day >= ? THEN normalized_score END),0) AS month,
      COALESCE(AVG(normalized_score),0) AS all_time FROM sessions''',
          [
            Variable.withString(since(1)),
            Variable.withString(since(7)),
            Variable.withString(since(30)),
          ],
        ) ??
        {};
    return StatisticsSummary(
      overview: overview,
      trends: {
        'today': (trendsRow['today'] as num).round(),
        'week': (trendsRow['week'] as num).round(),
        'month': (trendsRow['month'] as num).round(),
        'all': (trendsRow['all_time'] as num).round(),
      },
      byGame: await db.rows(
        '''SELECT game_id, COUNT(*) AS games, MAX(score) AS best,
        AVG(normalized_score) AS performance, SUM(duration_ms) AS duration
        FROM sessions GROUP BY game_id ORDER BY games DESC, game_id''',
      ),
      activity: await db.rows(
        'SELECT * FROM activity ORDER BY day DESC LIMIT 84',
      ),
    );
  }

  Future<void> gameStarted(String gameId, String mode) async =>
      db.transaction(() async {
        await _event('game_started', {'game': gameId, 'mode': mode});
      });

  Future<List<Map<String, dynamic>>> pendingEvents({int limit = 100}) =>
      db.rows(
        'SELECT id,installation_id,event_type,payload_json,created_at FROM events WHERE synced=0 ORDER BY created_at LIMIT ?',
        [Variable.withInt(limit.clamp(1, 500).toInt())],
      );

  /// Called by a future sync adapter after it has selected a bounded batch.
  /// Retrying the same IDs is safe; acknowledgment remains a separate step.
  Future<void> markEventAttempt(Iterable<String> ids) async {
    final attempted = ids.toSet();
    if (attempted.isEmpty) return;
    await db.transaction(() async {
      final now = DateTime.now().toUtc().toIso8601String();
      for (final id in attempted) {
        await db.customStatement(
          'UPDATE events SET attempt_count=attempt_count+1,last_attempt_at=? WHERE id=? AND synced=0',
          [now, id],
        );
      }
    });
  }

  Future<void> acknowledgeEvents(Iterable<String> acceptedIds) async {
    final ids = acceptedIds.toSet().toList();
    if (ids.isEmpty) return;
    await db.transaction(() async {
      for (final id in ids) {
        await db.customStatement(
          'UPDATE events SET synced=1,acknowledged_at=? WHERE id=? AND synced=0',
          [DateTime.now().toUtc().toIso8601String(), id],
        );
      }
    });
  }

  Future<void> complete(GameResult result) async {
    if (result.score < 0 ||
        result.rounds <= 0 ||
        result.correct < 0 ||
        result.correct > result.rounds ||
        result.durationMs < 0) {
      throw ArgumentError('Invalid game result');
    }
    await db.transaction(() async {
      if (await db.one('SELECT id FROM sessions WHERE id=?', [
            Variable.withString(result.sessionId),
          ]) !=
          null)
        return;
      final now = DateTime.now();
      final today = dayKey(now);
      final previous = await db.one(
        'SELECT MAX(score) AS best FROM sessions WHERE game_id=?',
        [Variable.withString(result.gameId)],
      );
      final oldBest = (previous?['best'] as num?)?.toInt() ?? 0;
      final oldXp = await db.one('SELECT xp FROM profile LIMIT 1');
      final totalXp = (oldXp?['xp'] as num?)?.toInt() ?? 0;
      await db.customStatement(
        '''INSERT INTO sessions
        (id,game_id,mode,difficulty,score,rounds,correct,duration_ms,played_at,played_day,normalized_score,won)
        VALUES (?,?,?,?,?,?,?,?,?,?,?,?)''',
        [
          result.sessionId,
          result.gameId,
          result.mode,
          result.difficulty,
          result.score,
          result.rounds,
          result.correct,
          result.durationMs,
          now.toUtc().toIso8601String(),
          today,
          normalizedGameScore(result),
          result.won ? 1 : 0,
        ],
      );
      await db.customStatement('UPDATE profile SET xp=xp+?', [result.xp]);
      if (levelForXp(totalXp + result.xp) > levelForXp(totalXp)) {
        await _event('level_up', {'level': levelForXp(totalXp + result.xp)});
      }
      await _wallet(
        'coins',
        result.coins,
        'game_reward',
        result.gameId,
        result.sessionId,
      );
      await db.customStatement(
        'INSERT INTO activity (day,games,score) VALUES (?,1,?) ON CONFLICT(day) DO UPDATE SET games=games+1,score=score+excluded.score',
        [today, result.score],
      );
      await _touchStreak(now);
      var dailyCompleted = false;
      if (result.mode == PlayMode.daily.name && result.won) {
        final daily = await db.one(
          'SELECT * FROM daily_challenges WHERE day=?',
          [Variable.withString(today)],
        );
        if (daily?['game_id'] == result.gameId &&
            daily?['difficulty'] == result.difficulty &&
            daily?['completed'] == 0) {
          dailyCompleted = true;
          await db.customStatement(
            'UPDATE daily_challenges SET completed=1,score=? WHERE day=?',
            [result.score, today],
          );
          await _wallet('diamonds', 3, 'daily_challenge', result.gameId, today);
          await _event('daily_challenge_completed', {
            'day': today,
            'score': result.score,
          });
        }
      }
      await _advanceMissions(result, now, dailyCompleted);
      await _unlockAchievements();
      await _event('game_completed', {
        'game': result.gameId,
        'score': result.score,
        'session': result.sessionId,
      });
      if (!result.won)
        await _event('game_failed', {
          'game': result.gameId,
          'session': result.sessionId,
        });
      await _event('xp_earned', {
        'amount': result.xp,
        'session': result.sessionId,
      });
      if (result.score > oldBest)
        await _event('new_high_score', {
          'game': result.gameId,
          'score': result.score,
        });
    });
  }

  Future<void> _touchStreak(DateTime now) async {
    final row = await db.one('SELECT * FROM streak WHERE id=1') ?? {};
    final today = dayKey(now);
    final change = advanceStreak(
      lastDay: row['last_day'] as String?,
      today: now,
      current: (row['current_days'] as num).toInt(),
      best: (row['best_days'] as num).toInt(),
      freezes: (row['freezes'] as num).toInt(),
    );
    if (!change.changed) return;
    if (change.consumeFreeze)
      await db.customStatement(
        'UPDATE streak SET freezes=freezes-1 WHERE id=1',
      );
    await db.customStatement(
      'UPDATE streak SET current_days=?,best_days=?,last_day=? WHERE id=1',
      [change.days, change.best, today],
    );
    await _event('streak_updated', {'days': change.days});
    if (const [3, 7, 14, 30, 50, 100, 365].contains(change.days)) {
      await _wallet(
        'diamonds',
        change.days >= 30 ? 10 : 3,
        'streak_milestone',
        'streak',
        '${change.days}',
      );
    }
  }

  Future<void> _advanceMissions(
    GameResult result,
    DateTime now,
    bool dailyCompleted,
  ) async {
    for (final mission in missions) {
      final period = mission.period == 'daily' ? dayKey(now) : weekKey(now);
      final id = '${mission.id}:$period';
      var increment = switch (mission.metric) {
        'games' => 1,
        'wins' => result.won ? 1 : 0,
        'score' => result.score,
        'daily' => dailyCompleted ? 1 : 0,
        'distinct' => 0,
        _ => 0,
      };
      if (mission.metric == 'distinct') {
        final start = mission.period == 'daily' ? dayKey(now) : weekKey(now);
        final found = await db.one(
          'SELECT COUNT(DISTINCT game_id) AS n FROM sessions WHERE played_day >= ?',
          [Variable.withString(start)],
        );
        increment = (found?['n'] as num?)?.toInt() ?? 0;
        await db.customStatement(
          'UPDATE missions SET progress=MIN(target,?) WHERE id=?',
          [increment, id],
        );
      } else if (increment > 0) {
        await db.customStatement(
          'UPDATE missions SET progress=MIN(target,progress+?) WHERE id=?',
          [increment, id],
        );
      }
    }
  }

  Future<void> _unlockAchievements({bool collectionOnly = false}) async {
    final owned = await db.one('SELECT COUNT(*) AS n FROM inventory') ?? {};
    final metrics = <String, int>{
      'collection': (owned['n'] as num?)?.toInt() ?? 0,
    };
    if (!collectionOnly) {
      final total =
          await db.one(
            'SELECT COUNT(*) AS games, MAX(score) AS best, COUNT(DISTINCT game_id) AS distinct_games FROM sessions',
          ) ??
          {};
      final streak =
          await db.one('SELECT best_days FROM streak WHERE id=1') ?? {};
      metrics.addAll({
        'games': (total['games'] as num?)?.toInt() ?? 0,
        'best': (total['best'] as num?)?.toInt() ?? 0,
        'distinct': (total['distinct_games'] as num?)?.toInt() ?? 0,
        'streak': (streak['best_days'] as num?)?.toInt() ?? 0,
      });
      final categoryRows = await db.rows(
        'SELECT game_id,COUNT(*) AS n FROM sessions GROUP BY game_id',
      );
      for (final row in categoryRows) {
        final area = gameById(row['game_id'] as String).area.name;
        metrics[area] = (metrics[area] ?? 0) + (row['n'] as num).toInt();
      }
    }
    final unlocked = (await db.rows('SELECT id FROM achievements'))
        .map((e) => e['id'] as String)
        .toSet();
    var badgeAwarded = false;
    for (final spec in achievements) {
      if (collectionOnly && spec.metric != 'collection') continue;
      if ((metrics[spec.metric] ?? 0) < spec.target) continue;
      if (unlocked.contains(spec.id)) continue;
      await db.customStatement('INSERT INTO achievements VALUES (?,?)', [
        spec.id,
        DateTime.now().toUtc().toIso8601String(),
      ]);
      await _wallet('coins', spec.rewardCoins, 'achievement', spec.id, spec.id);
      await _event('achievement_unlocked', {'id': spec.id});
      unlocked.add(spec.id);
      if (unlocked.length <= badges.length) {
        final badgeId = 'badge_${unlocked.length - 1}';
        await db.customStatement(
          'INSERT OR IGNORE INTO inventory (item_id,kind,acquired_at) VALUES (?,\'badge\',?)',
          [badgeId, DateTime.now().toUtc().toIso8601String()],
        );
        badgeAwarded = true;
      }
    }
    if (badgeAwarded) await _unlockAchievements(collectionOnly: true);
  }

  Future<void> claimMission(MissionSpec spec) async {
    final period = spec.period == 'daily'
        ? dayKey(DateTime.now())
        : weekKey(DateTime.now());
    final id = '${spec.id}:$period';
    await db.transaction(() async {
      final row = await db.one('SELECT * FROM missions WHERE id=?', [
        Variable.withString(id),
      ]);
      if (row == null ||
          row['claimed'] != 0 ||
          (row['progress'] as num).toInt() < spec.target)
        return;
      await db.customStatement('UPDATE missions SET claimed=1 WHERE id=?', [
        id,
      ]);
      await _wallet('coins', spec.coins, 'mission', spec.id, id);
      await _event('mission_completed', {'id': spec.id});
    });
  }

  Future<void> claimLogin() async {
    final day = dayKey(DateTime.now());
    await db.transaction(() async {
      if (await db.one('SELECT id FROM claims WHERE id=?', [
            Variable.withString('login:$day'),
          ]) !=
          null)
        return;
      await db.customStatement('INSERT INTO claims VALUES (?,?)', [
        'login:$day',
        DateTime.now().toUtc().toIso8601String(),
      ]);
      await _wallet('coins', 50, 'daily_login', 'rewards', day);
    });
  }

  /// Rewarded-ad grants are idempotent and atomic with the wallet ledger.
  /// This method MUST be called only after the ad SDK's earned callback.
  Future<bool> claimVerifiedAdReward({required String impressionId,
      required String placement, required String currency,
      required int amount, int dailyLimit = 5}) async {
    if (amount <= 0 || !['coins', 'diamonds'].contains(currency) ||
        !['watch_coins', 'watch_diamonds'].contains(placement)) return false;
    return db.transaction(() async {
      final prior = await db.one('SELECT id FROM ad_rewards WHERE id=?', [
        Variable.withString(impressionId),
      ]);
      if (prior != null) return false;
      final today = dayKey(DateTime.now());
      final count = await db.one('''SELECT COUNT(*) AS n FROM ad_rewards
        WHERE status='earned' AND substr(created_at, 1, 10)=?''', [
          Variable.withString(today),
        ]);
      if (((count?['n'] as num?)?.toInt() ?? 0) >= dailyLimit) return false;
      await db.customStatement('''INSERT INTO ad_rewards
        (id,placement,status,created_at) VALUES (?,?,?,?)''', [
        impressionId, placement, 'earned', DateTime.now().toIso8601String(),
      ]);
      await _wallet(currency, amount, 'rewarded_ad', placement, impressionId);
      await _event('rewarded_ad_earned', {'placement': placement,
        'impressionId': impressionId});
      return true;
    });
  }

  Future<void> buyHint(String gameId) async => db.transaction(() async {
    await _wallet('coins', -30, 'hint', gameId, _uuid.v4());
  });

  Future<void> buyStreakFreeze() async => db.transaction(() async {
    await _wallet('diamonds', -8, 'streak_freeze', 'streak', _uuid.v4());
    await db.customStatement('UPDATE streak SET freezes=freezes+1 WHERE id=1');
  });

  Future<void> purchase(Cosmetic item) async {
    if (item.price <= 0 || !['coins', 'diamonds'].contains(item.currency))
      throw ArgumentError('Unavailable item');
    await db.transaction(() async {
      if (await db.one('SELECT item_id FROM inventory WHERE item_id=?', [
            Variable.withString(item.id),
          ]) !=
          null)
        throw const AlreadyOwned();
      await _wallet(
        item.currency,
        -item.price,
        'cosmetic_purchase',
        item.kind,
        item.id,
      );
      await db.customStatement(
        'INSERT INTO inventory (item_id,kind,acquired_at) VALUES (?,?,?)',
        [item.id, item.kind, DateTime.now().toUtc().toIso8601String()],
      );
      await _event('item_purchased', {'item': item.id});
      await _event('${item.kind}_unlocked', {'id': item.id});
      await _unlockAchievements(collectionOnly: true);
    });
  }

  Future<void> equip(Cosmetic item) async {
    await db.transaction(() async {
      if (await db.one('SELECT item_id FROM inventory WHERE item_id=?', [
            Variable.withString(item.id),
          ]) ==
          null)
        throw const AlreadyOwned();
      await db.customStatement('UPDATE inventory SET equipped=0 WHERE kind=?', [
        item.kind,
      ]);
      await db.customStatement(
        'UPDATE inventory SET equipped=1 WHERE item_id=?',
        [item.id],
      );
      if (item.kind == 'theme')
        await db.customStatement(
          "INSERT INTO preferences (key,value) VALUES ('theme',?) ON CONFLICT(key) DO UPDATE SET value=excluded.value",
          [item.id],
        );
      if (item.kind == 'avatar')
        await db.customStatement('UPDATE profile SET avatar_id=?', [item.id]);
      if (item.kind == 'character')
        await db.customStatement('UPDATE profile SET character_id=?', [
          item.id,
        ]);
      await _event('${item.kind}_equipped', {'id': item.id});
    });
  }

  Future<void> favorite(String itemId) async => db.transaction(() async {
    await db.customStatement(
      'UPDATE inventory SET favorite=1-favorite WHERE item_id=?',
      [itemId],
    );
  });

  Future<void> setPreference(String key, String value) async {
    const allowed = {
      'sound',
      'haptics',
      'reduce_motion',
      'reduce_effects',
      'high_contrast',
      'large_text',
      'color_blind',
      'appearance',
      'music',
      'notifications',
      'game_favorites',
    };
    if (!allowed.contains(key)) throw ArgumentError('Unknown preference');
    await db.transaction(() async {
      await db.customStatement(
        'INSERT INTO preferences (key,value) VALUES (?,?) ON CONFLICT(key) DO UPDATE SET value=excluded.value',
        [key, value],
      );
      await _event('settings_updated', {'key': key});
    });
  }

  Future<void> setLanguage(String code) async => db.transaction(() async {
    await db.customStatement('UPDATE profile SET language=?', [code]);
    await _event('profile_updated', {'language': code});
  });

  Future<void> finishOnboarding(String code, String characterId) async {
    if (![
      'character_0',
      'character_1',
      'character_2',
      'character_3',
    ].contains(characterId)) {
      throw ArgumentError('Invalid starter character');
    }
    await db.transaction(() async {
      await db.customStatement('UPDATE profile SET language=?,character_id=?', [
        code,
        characterId,
      ]);
      await db.customStatement(
        'INSERT OR IGNORE INTO inventory (item_id,kind,acquired_at,equipped) VALUES (?,\'character\',?,0)',
        [characterId, DateTime.now().toUtc().toIso8601String()],
      );
      await db.customStatement(
        "UPDATE inventory SET equipped=CASE WHEN item_id=? THEN 1 ELSE 0 END WHERE kind='character'",
        [characterId],
      );
      await db.customStatement(
        "INSERT INTO preferences (key,value) VALUES ('onboarding_done','true') ON CONFLICT(key) DO UPDATE SET value='true'",
      );
      await _event('profile_updated', {
        'onboarding': true,
        'character': characterId,
      });
    });
  }

  Future<void> rename(String name) async {
    final value = name.trim();
    if (value.isEmpty || value.length > 32)
      throw ArgumentError('Name must be 1–32 characters');
    await db.transaction(() async {
      await db.customStatement('UPDATE profile SET name=?', [value]);
      await _event('profile_updated', {'name_changed': true});
    });
  }
}
