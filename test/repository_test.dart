import 'dart:io';

import 'package:brainloop/core/announcements.dart';
import 'package:brainloop/core/catalog.dart';
import 'package:brainloop/core/data/database.dart';
import 'package:brainloop/core/data/announcement_repository.dart';
import 'package:brainloop/core/data/repository.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late BrainDatabase db;
  late LocalRepository repo;
  setUp(() async {
    db = BrainDatabase(NativeDatabase.memory());
    repo = LocalRepository(db, 'installation-test');
    await repo.initialize();
  });
  tearDown(() async {
    await db.close();
  });

  test('rewarded ad receipts grant once and obey a daily cap', () async {
    final before = (await db.one(
      "SELECT amount FROM balances WHERE currency='coins'"))?['amount'] as num;
    expect(await repo.claimVerifiedAdReward(
      impressionId: 'ad-1', placement: 'watch_coins',
      currency: 'coins', amount: 25), isTrue);
    expect(await repo.claimVerifiedAdReward(
      impressionId: 'ad-1', placement: 'watch_coins',
      currency: 'coins', amount: 25), isFalse);
    for (var i = 2; i <= 5; i++) {
      expect(await repo.claimVerifiedAdReward(
        impressionId: 'ad-$i', placement: 'watch_coins',
        currency: 'coins', amount: 25), isTrue);
    }
    expect(await repo.claimVerifiedAdReward(
      impressionId: 'ad-6', placement: 'watch_coins',
      currency: 'coins', amount: 25), isFalse);
    final after = (await db.one(
      "SELECT amount FROM balances WHERE currency='coins'"))?['amount'] as num;
    expect(after - before, 125);
    expect((await db.one("SELECT COUNT(*) AS n FROM ad_rewards"))?['n'], 5);
    expect((await db.one("SELECT COUNT(*) AS n FROM wallet_transactions WHERE type='rewarded_ad'"))?['n'], 5);
    expect(await repo.claimVerifiedAdReward(
      impressionId: 'bad', placement: 'unknown',
      currency: 'coins', amount: 100), isFalse);
  });

  test('fresh database has current schema and required indexes', () async {
    expect((await db.one('PRAGMA user_version'))?['user_version'], 5);
    final sessionIndexes = await db.rows('PRAGMA index_list(sessions)');
    expect(
      sessionIndexes.map((row) => row['name']),
      contains('idx_sessions_day_game'),
    );
    final eventColumns = await db.rows('PRAGMA table_info(events)');
    expect(eventColumns.map((row) => row['name']), contains('acknowledged_at'));
    expect(eventColumns.map((row) => row['name']), contains('attempt_count'));
    final sessionColumns = await db.rows('PRAGMA table_info(sessions)');
    expect(sessionColumns.map((row) => row['name']), contains('won'));
    expect((await db.rows('PRAGMA table_info(announcement_receipts)')).length,
        greaterThan(0));
  });

  test('announcements work offline, retain receipts and emit events', () async {
    final context = AnnouncementContext(
      now: DateTime.now().toUtc(), launchId: 'one', language: 'fa',
      platform: 'android', appVersion: '0.1.0',
    );
    expect(await repo.nextAnnouncement(context), isNull);
    await repo.upsertAnnouncements([developmentAnnouncement]);
    final first = await repo.nextAnnouncement(context);
    expect(first?.id, 'dev_announcement_v1');
    expect(first?.localizedTitle('fa'), contains('اینترنت'));
    expect(await repo.markAnnouncementSeen(first!.id, context), isTrue);
    expect(await repo.markAnnouncementSeen(first.id, context), isFalse);
    expect(await repo.nextAnnouncement(context), isNull);
    await repo.markAnnouncementRead(first.id);
    await repo.upsertAnnouncements([developmentAnnouncement]);
    expect(await repo.nextAnnouncement(context), isNull);
    final history = await repo.cachedAnnouncements(context);
    expect(history.single.read, isTrue);
    expect(history.single.state.showCount, 1);
    expect(history.single.primaryButtonAction, '/games');
    final receipt = await db.one(
      "SELECT read_at FROM announcement_receipts WHERE announcement_id='dev_announcement_v1'",
    );
    expect(receipt?['read_at'], isNotNull);
    final events = await db.rows(
      "SELECT event_type FROM events WHERE event_type LIKE 'announcement_%'",
    );
    expect(events.map((e) => e['event_type']),
        containsAll(['announcement_seen', 'announcement_read']));
  });

  test('suppression and unsafe action are guarded', () async {
    final context = AnnouncementContext(
      now: DateTime.now().toUtc(), launchId: 'one', language: 'en',
      platform: 'android', appVersion: '0.1.0',
    );
    await repo.upsertAnnouncements([developmentAnnouncement]);
    await repo.suppressAnnouncement('dev_announcement_v1');
    expect(await repo.nextAnnouncement(context), isNull);
    expect((await repo.cachedAnnouncements(context)).single.suppressed, isTrue);
    final invalid = InAppAnnouncement(
      id: 'future', titles: const {'en': 'News'},
      bodies: const {'en': 'Details'},
      startsAt: DateTime.now().subtract(const Duration(days: 1)),
      createdAt: DateTime.now(),
      primaryButtonAction: 'https://untrusted.example',
    );
    await expectLater(repo.upsertAnnouncements([invalid]),
        throwsA(isA<FormatException>()));
    expect(await db.one("SELECT id FROM announcements WHERE id='future'"),
        isNull);
  });

  test('priority, expiration and malformed payload retain valid cache', () async {
    final start = DateTime.now().toUtc().subtract(const Duration(days: 1));
    final context = AnnouncementContext(
      now: DateTime.now().toUtc(), launchId: 'priority', language: 'en',
      platform: 'windows', appVersion: '0.1.0',
    );
    InAppAnnouncement item(String id, int priority, {DateTime? expiresAt}) =>
        InAppAnnouncement(
          id: id, titles: const {'en': 'News'},
          bodies: const {'en': 'Details'}, startsAt: start,
          createdAt: start, expiresAt: expiresAt, priority: priority,
        );
    await repo.upsertAnnouncements([
      item('low', 1), item('expired', 99,
          expiresAt: start.add(const Duration(hours: 1))), item('high', 10),
    ]);
    expect((await repo.nextAnnouncement(context))?.id, 'high');
    final accepted = await repo.cacheAnnouncementPayloads([
      {'id': 'bad', 'title': [], 'message': 'bad'},
    ]);
    expect(accepted, 0);
    expect((await repo.nextAnnouncement(context))?.id, 'high');
    await repo.dismissAnnouncement('high');
    expect((await repo.nextAnnouncement(context))?.id, 'low');
    expect((await db.one(
      "SELECT COUNT(*) AS n FROM events WHERE event_type='announcement_dismissed'",
    ))?['n'], 1);
  });

  test('every-launch limits and the dont-show-again policy are atomic', () async {
    final start = DateTime.now().toUtc().subtract(const Duration(days: 1));
    await repo.upsertAnnouncements([
      InAppAnnouncement(
        id: 'repeat', titles: const {'en': 'Repeat'},
        bodies: const {'en': 'Details'}, startsAt: start, createdAt: start,
        showOnce: false, showOnEveryLaunch: true, maxShows: 2,
        allowDontShowAgain: false,
      ),
    ]);
    AnnouncementContext launch(String id) => AnnouncementContext(
      now: DateTime.now().toUtc(), launchId: id, language: 'en',
      platform: 'android', appVersion: '0.1.0',
    );
    expect(await repo.markAnnouncementSeen('repeat', launch('one')), isTrue);
    expect(await repo.markAnnouncementSeen('repeat', launch('one')), isFalse);
    await repo.suppressAnnouncement('repeat');
    expect((await db.one(
      "SELECT dont_show_again_at FROM announcement_receipts WHERE announcement_id='repeat'",
    ))?['dont_show_again_at'], isNull);
    expect(await repo.markAnnouncementSeen('repeat', launch('two')), isTrue);
    expect(await repo.markAnnouncementSeen('repeat', launch('three')), isFalse);
    expect((await db.one(
      "SELECT show_count FROM announcement_receipts WHERE announcement_id='repeat'",
    ))?['show_count'], 2);
  });

  test('reward announcement cannot grant local currency without verification', () async {
    final coins = (await repo.snapshot()).coins;
    final notice = InAppAnnouncement(
      id: 'reward_notice', titles: const {'en': 'Reward'},
      bodies: const {'en': 'Optional offer'},
      startsAt: DateTime.now().toUtc().subtract(const Duration(days: 1)),
      createdAt: DateTime.now().toUtc(),
      type: AnnouncementType.reward,
      primaryButtonAction: InAppAnnouncement.rewardAction,
    );
    await repo.upsertAnnouncements([notice]);
    final service = CachedAnnouncementService(repo);
    await service.actionClicked(notice.id);
    expect(await service.claimReward(notice.id), isFalse);
    expect((await repo.snapshot()).coins, coins);
    expect((await db.one(
      "SELECT COUNT(*) AS n FROM events WHERE event_type='announcement_action_clicked'",
    ))?['n'], 1);
  });

  test('announcement state survives closing and reopening SQLite', () async {
    final directory = await Directory.systemTemp.createTemp('brainloop-notice');
    addTearDown(() => directory.delete(recursive: true));
    await db.close();
    final file = File('${directory.path}/state.sqlite');
    db = BrainDatabase(NativeDatabase(file));
    repo = LocalRepository(db, 'same-install');
    await repo.initialize();
    await repo.upsertAnnouncements([developmentAnnouncement]);
    final context = AnnouncementContext(
      now: DateTime.now().toUtc(), launchId: 'one', language: 'en',
      platform: 'android', appVersion: '0.1.0',
    );
    expect(await repo.markAnnouncementSeen('dev_announcement_v1', context), isTrue);
    await repo.suppressAnnouncement('dev_announcement_v1');
    await db.close();
    db = BrainDatabase(NativeDatabase(file));
    repo = LocalRepository(db, 'same-install');
    await repo.initialize();
    expect(await repo.nextAnnouncement(context), isNull);
    final saved = (await repo.cachedAnnouncements(context)).single.state;
    expect(saved.showCount, 1);
    expect(saved.firstSeenAt, isNotNull);
    expect(saved.dontShowAgainAt, isNotNull);
  });

  test('guest wallet is ledger backed and purchase is atomic', () async {
    final before = await repo.snapshot();
    expect(before.coins, 250);
    expect(before.diamonds, 10);
    await repo.purchase(themes[1]);
    final after = await repo.snapshot();
    expect(after.owns(themes[1].id), isTrue);
    final row = await db.one(
      "SELECT * FROM wallet_transactions WHERE reference_id='theme_1'",
    );
    expect(row?['balance_before'], 250);
    expect(row?['balance_after'], 250 - themes[1].price);
    final ledger = await db.one(
      "SELECT SUM(amount) AS total FROM wallet_transactions WHERE currency='coins'",
    );
    expect(ledger?['total'], after.coins);
  });

  test('insufficient balance never creates an item or a debit', () async {
    final item = characters[8];
    await expectLater(repo.purchase(item), throwsA(isA<InsufficientFunds>()));
    final state = await repo.snapshot();
    expect(state.diamonds, 10);
    expect(state.owns(item.id), isFalse);
    expect(
      await db.one(
        "SELECT id FROM wallet_transactions WHERE reference_id='character_8'",
      ),
      isNull,
    );
  });

  test(
    'duplicate cosmetic purchase is rejected before another wallet debit',
    () async {
      await repo.purchase(themes[1]);
      final before = await repo.snapshot();
      await expectLater(repo.purchase(themes[1]), throwsA(isA<AlreadyOwned>()));
      final after = await repo.snapshot();
      expect(after.coins, before.coins);
      final debits = await db.one(
        "SELECT COUNT(*) AS n FROM wallet_transactions WHERE reference_id='theme_1'",
      );
      expect(debits?['n'], 1);
    },
  );

  test(
    'settings and wallet mutations preserve unrelated session domains',
    () async {
      final before = await repo.snapshot();
      await repo.setPreference('appearance', 'dark');
      final settings = await repo.refreshDomains(before, {AppDomain.settings});
      expect(settings.preferences['appearance'], 'dark');
      expect(identical(before.sessions, settings.sessions), isTrue);
      expect(identical(before.bestScores, settings.bestScores), isTrue);
      await repo.buyHint('pattern');
      final wallet = await repo.refreshDomains(settings, {AppDomain.wallet});
      expect(wallet.coins, settings.coins - 30);
      expect(identical(settings.sessions, wallet.sessions), isTrue);
      expect(identical(settings.stats, wallet.stats), isTrue);
    },
  );

  test(
    'game completion is idempotent and updates missions, activity and events',
    () async {
      const result = GameResult(
        sessionId: 'one',
        gameId: 'math_rush',
        mode: 'classic',
        difficulty: 'easy',
        score: 600,
        rounds: 5,
        correct: 4,
        durationMs: 45000,
      );
      await repo.complete(result);
      final once = await repo.snapshot();
      await repo.complete(result);
      final twice = await repo.snapshot();
      expect(twice.gamesPlayed, 1);
      expect(twice.coins, once.coins);
      expect(twice.xp, result.xp);
      expect(
        twice.missionRows.firstWhere(
          (e) => e['spec_id'] == 'play_3',
        )['progress'],
        1,
      );
      expect(twice.activity.first['games'], 1);
      expect(twice.unlocked, contains('gameplay_1'));
      expect(twice.unlocked, contains('math_1'));
      expect(twice.unlocked, contains('collection_5'));
      final unsynced = await db.one(
        'SELECT COUNT(*) AS n FROM events WHERE synced=0',
      );
      expect((unsynced?['n'] as num).toInt(), greaterThan(0));
    },
  );

  test('daily reward can only be claimed once', () async {
    await repo.claimLogin();
    await repo.claimLogin();
    expect((await repo.snapshot()).coins, 300);
  });

  test('daily challenge requires a win at the assigned difficulty', () async {
    final initial = await repo.snapshot();
    final gameId = initial.daily['game_id'] as String;
    final assigned = initial.daily['difficulty'] as String;
    final other = assigned == 'master' ? 'easy' : 'master';
    await repo.complete(
      GameResult(
        sessionId: 'daily-loss',
        gameId: gameId,
        mode: 'daily',
        difficulty: assigned,
        score: 0,
        rounds: 3,
        correct: 0,
        durationMs: 5000,
      ),
    );
    await repo.complete(
      GameResult(
        sessionId: 'daily-wrong-level',
        gameId: gameId,
        mode: 'daily',
        difficulty: other,
        score: 500,
        rounds: 5,
        correct: 4,
        durationMs: 30000,
      ),
    );
    final pending = await repo.snapshot();
    expect(pending.daily['completed'], 0);
    expect(pending.diamonds, initial.diamonds);
    await repo.complete(
      GameResult(
        sessionId: 'daily-valid',
        gameId: gameId,
        mode: 'daily',
        difficulty: assigned,
        score: 500,
        rounds: 5,
        correct: 4,
        durationMs: 30000,
      ),
    );
    final complete = await repo.snapshot();
    expect(complete.daily['completed'], 1);
    expect(complete.diamonds, initial.diamonds + 3);
  });

  test(
    'a timed-out partial round remains a loss even with one correct answer',
    () async {
      const result = GameResult(
        sessionId: 'timeout',
        gameId: 'reaction',
        mode: 'classic',
        difficulty: 'easy',
        score: 100,
        rounds: 2,
        correct: 1,
        durationMs: 60000,
        victory: false,
      );
      expect(result.won, isFalse);
      await repo.complete(result);
      final failure = await db.one(
        "SELECT COUNT(*) AS n FROM events WHERE event_type='game_failed'",
      );
      expect(failure?['n'], 1);
      final stats = await repo.statistics();
      expect(stats.wins, 0);
    },
  );

  test('sync queue acknowledges only accepted event IDs', () async {
    final pending = await repo.pendingEvents();
    expect(pending, isNotEmpty);
    final id = pending.first['id'] as String;
    await repo.acknowledgeEvents([id]);
    final remaining = await repo.pendingEvents();
    expect(remaining.any((event) => event['id'] == id), isFalse);
    expect(remaining.length, pending.length - 1);
  });

  test('event retries and acknowledgment have durable metadata', () async {
    final pending = await repo.pendingEvents(limit: 1);
    final id = pending.single['id'] as String;
    await repo.markEventAttempt([id]);
    await repo.markEventAttempt([id]);
    final attempted = await db.one(
      'SELECT attempt_count,last_attempt_at FROM events WHERE id=?',
      [Variable.withString(id)],
    );
    expect(attempted?['attempt_count'], 2);
    expect(attempted?['last_attempt_at'], isNotNull);
    await repo.acknowledgeEvents([id, id]);
    final acknowledged = await db.one(
      'SELECT synced,acknowledged_at FROM events WHERE id=?',
      [Variable.withString(id)],
    );
    expect(acknowledged?['synced'], 1);
    expect(acknowledged?['acknowledged_at'], isNotNull);
  });

  test('10,000 sessions stay out of global state while SQL reports lifetime totals', () async {
    final day = dayKey(DateTime.now());
    await db.customStatement(
      '''WITH RECURSIVE n(x) AS
      (VALUES(1) UNION ALL SELECT x+1 FROM n WHERE x<10000)
      INSERT INTO sessions
      (id,game_id,mode,difficulty,score,rounds,correct,duration_ms,played_at,played_day,normalized_score,won)
      SELECT 'bulk_' || x,'pattern','classic','easy',500,5,4,30000,
        '2026-09-29T00:00:00Z',?,800,1 FROM n''',
      [day],
    );
    await db.customStatement('''WITH RECURSIVE n(x) AS
      (VALUES(1) UNION ALL SELECT x+1 FROM n WHERE x<2000)
      INSERT INTO events (id,installation_id,event_type,payload_json,created_at)
      SELECT 'bulk-event-' || x,'installation-test','game_completed','{}',
        '2026-09-29T00:00:00Z' FROM n''');
    await db.customStatement('''WITH RECURSIVE n(x) AS
      (VALUES(1) UNION ALL SELECT x+1 FROM n WHERE x<1000)
      INSERT INTO wallet_transactions
      (id,currency,amount,transaction_type,source,reference_id,balance_before,balance_after,created_at)
      SELECT 'bulk-ledger-' || x,'coins',CASE WHEN x%2=1 THEN 1 ELSE -1 END,
        'historical','test','history-' || x, CASE WHEN x%2=1 THEN 250 ELSE 251 END,
        CASE WHEN x%2=1 THEN 251 ELSE 250 END,'2026-09-29T00:00:00Z' FROM n''');
    for (final achievement in achievements.take(40)) {
      await db.customStatement('INSERT INTO achievements VALUES (?,?)', [
        achievement.id,
        '2026-09-29T00:00:00Z',
      ]);
    }
    final snapshot = await repo.snapshot();
    final summary = await repo.statistics();
    expect(snapshot.sessions.length, 20);
    expect(snapshot.gamesPlayed, 10000);
    expect(summary.games, 10000);
    expect(summary.wins, 10000);
    expect(summary.durationMs, 300000000);
    expect(summary.byGame.single['games'], 10000);
    expect((await repo.pendingEvents(limit: 100)).length, 100);
    expect(snapshot.unlocked.length, 40);
    final page = await repo.sessionsPage(offset: 60, limit: 30);
    expect(page.length, 30);
    await repo.setPreference('appearance', 'dark');
    final appearance = await repo.refreshDomains(snapshot, {
      AppDomain.settings,
    });
    expect(identical(snapshot.sessions, appearance.sessions), isTrue);
    expect(identical(snapshot.stats, appearance.stats), isTrue);
  });

  test(
    'schema 1 migrates existing progress without deleting sessions or events',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'brainloop-migrate',
      );
      addTearDown(() => directory.delete(recursive: true));
      final file = File('${directory.path}/v1.sqlite');
      await db.close();
      db = BrainDatabase(
        NativeDatabase(
          file,
          setup: (raw) {
            raw.execute(
              'CREATE TABLE schema_meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
            );
            raw.execute('''CREATE TABLE sessions (id TEXT PRIMARY KEY, game_id TEXT NOT NULL,
        mode TEXT NOT NULL, difficulty TEXT NOT NULL, score INTEGER NOT NULL,
        rounds INTEGER NOT NULL, correct INTEGER NOT NULL, duration_ms INTEGER NOT NULL,
        played_at TEXT NOT NULL, played_day TEXT NOT NULL)''');
            raw.execute('''CREATE TABLE events (id TEXT PRIMARY KEY, installation_id TEXT NOT NULL,
        event_type TEXT NOT NULL, payload_json TEXT NOT NULL, created_at TEXT NOT NULL,
        synced INTEGER NOT NULL DEFAULT 0)''');
            raw.execute(
              "INSERT INTO sessions VALUES ('old','pattern','classic','easy',500,5,4,1000,'2026-09-28T00:00:00Z','2026-09-28')",
            );
            raw.execute(
              "INSERT INTO events VALUES ('event','install','game_completed','{}','2026-09-28T00:00:00Z',0)",
            );
            raw.execute('PRAGMA user_version=1');
          },
        ),
      );
      final row = await db.one(
        "SELECT score,normalized_score,won FROM sessions WHERE id='old'",
      );
      expect(row?['score'], 500);
      expect(row?['normalized_score'], 800);
      expect(
        (await db.one(
          "SELECT attempt_count FROM events WHERE id='event'",
        ))?['attempt_count'],
        0,
      );
      expect(row?['won'], 1);
      expect((await db.one('PRAGMA user_version'))?['user_version'], 5);
    },
  );

  test(
    'schema 2 upgrades explicit outcomes without deleting progress',
    () async {
      final directory = await Directory.systemTemp.createTemp('brainloop-v2');
      addTearDown(() => directory.delete(recursive: true));
      await db.close();
      db = BrainDatabase(
        NativeDatabase(
          File('${directory.path}/v2.sqlite'),
          setup: (raw) {
            raw.execute(
              'CREATE TABLE schema_meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
            );
            raw.execute('''CREATE TABLE sessions (id TEXT PRIMARY KEY,
            game_id TEXT NOT NULL, mode TEXT NOT NULL, difficulty TEXT NOT NULL,
            score INTEGER NOT NULL, rounds INTEGER NOT NULL, correct INTEGER NOT NULL,
            duration_ms INTEGER NOT NULL, played_at TEXT NOT NULL,
            played_day TEXT NOT NULL, normalized_score INTEGER NOT NULL)''');
            raw.execute("""INSERT INTO sessions VALUES
            ('keep','math_rush','classic','hard',500,5,4,32000,
             '2026-09-28T00:00:00Z','2026-09-28',540)""");
            raw.execute('PRAGMA user_version=2');
          },
        ),
      );
      final previous = await db.one("SELECT * FROM sessions WHERE id='keep'");
      expect(previous?['score'], 500);
      expect(previous?['normalized_score'], 540);
      expect(previous?['won'], 1);
      expect((await db.one('PRAGMA user_version'))?['user_version'], 5);
    },
  );

  test('schema 3 upgrades announcements without touching balances', () async {
    final directory = await Directory.systemTemp.createTemp('brainloop-v3');
    addTearDown(() => directory.delete(recursive: true));
    await db.close();
    db = BrainDatabase(NativeDatabase(File('${directory.path}/v3.sqlite'),
      setup: (raw) {
        raw.execute('CREATE TABLE schema_meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)');
        raw.execute('CREATE TABLE balances (currency TEXT PRIMARY KEY, amount INTEGER NOT NULL)');
        raw.execute("INSERT INTO balances VALUES ('coins', 725)");
        raw.execute('PRAGMA user_version=3');
      },
    ));
    expect((await db.one("SELECT amount FROM balances WHERE currency='coins'"))?['amount'], 725);
    expect((await db.one('PRAGMA user_version'))?['user_version'], 5);
    expect((await db.rows('PRAGMA table_info(announcements)')).length, greaterThan(0));
  });

  test('schema 4 preserves read and suppressed receipts, disables sample', () async {
    final directory = await Directory.systemTemp.createTemp('brainloop-v4');
    addTearDown(() => directory.delete(recursive: true));
    await db.close();
    db = BrainDatabase(NativeDatabase(File('${directory.path}/v4.sqlite'),
      setup: (raw) {
        raw.execute('CREATE TABLE schema_meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)');
        raw.execute('''CREATE TABLE announcements (
          id TEXT PRIMARY KEY, title_json TEXT NOT NULL, body_json TEXT NOT NULL,
          action_route TEXT, starts_at TEXT NOT NULL, expires_at TEXT,
          priority INTEGER NOT NULL DEFAULT 0, active INTEGER NOT NULL DEFAULT 1)''');
        raw.execute('''CREATE TABLE announcement_receipts (
          announcement_id TEXT PRIMARY KEY, read_at TEXT, suppressed_at TEXT)''');
        raw.execute('''INSERT INTO announcements VALUES
          ('saved','{"en":"Old title"}','{"en":"Old body"}','/games',
           '2026-01-01T00:00:00Z',NULL,2,1),
          ('suppressed','{"en":"Hidden"}','{"en":"Hidden"}','/games',
           '2026-01-01T00:00:00Z',NULL,2,1),
          ('offline_play_v1','{"en":"Sample"}','{"en":"Sample"}','/games',
           '2026-01-01T00:00:00Z',NULL,1,1)''');
        raw.execute('''INSERT INTO announcement_receipts VALUES
          ('saved','2026-09-29T00:00:00Z',NULL),
          ('suppressed',NULL,'2026-09-29T00:00:00Z')''');
        raw.execute('PRAGMA user_version=4');
      },
    ));
    expect((await db.one('PRAGMA user_version'))?['user_version'], 5);
    expect((await db.one(
      "SELECT show_count,read_at,primary_button_action FROM announcement_receipts r JOIN announcements a ON a.id=r.announcement_id WHERE a.id='saved'",
    ))?['show_count'], 1);
    expect((await db.one(
      "SELECT dont_show_again_at FROM announcement_receipts WHERE announcement_id='suppressed'",
    ))?['dont_show_again_at'], '2026-09-29T00:00:00Z');
    expect((await db.one(
      "SELECT active FROM announcements WHERE id='offline_play_v1'",
    ))?['active'], 0);
  });

  test('progress survives database close and reopen', () async {
    final directory = await Directory.systemTemp.createTemp('brainloop-test');
    addTearDown(() => directory.delete(recursive: true));
    await db.close();
    final file = File('${directory.path}/progress.sqlite');
    db = BrainDatabase(NativeDatabase(file));
    repo = LocalRepository(db, 'same-install');
    await repo.initialize();
    await repo.rename('Ada');
    await repo.purchase(themes[1]);
    final balance = (await repo.snapshot()).coins;
    await db.close();
    db = BrainDatabase(NativeDatabase(file));
    repo = LocalRepository(db, 'same-install');
    await repo.initialize();
    final after = await repo.snapshot();
    expect(after.name, 'Ada');
    expect(after.owns(themes[1].id), isTrue);
    expect(after.coins, balance);
  });

  test('daily challenge is stable and streak guards clock rollback', () {
    final first = dailySelection(DateTime(2026, 9, 29), 'installation-test');
    final repeat = dailySelection(
      DateTime(2026, 9, 29, 20),
      'installation-test',
    );
    expect(first.gameId, repeat.gameId);
    expect(first.difficulty, repeat.difficulty);
    final freeze = advanceStreak(
      lastDay: '2026-09-27',
      today: DateTime(2026, 9, 29),
      current: 5,
      best: 5,
      freezes: 1,
    );
    expect(freeze.days, 6);
    expect(freeze.consumeFreeze, isTrue);
    final rollback = advanceStreak(
      lastDay: '2026-09-30',
      today: DateTime(2026, 9, 29),
      current: 6,
      best: 6,
      freezes: 0,
    );
    expect(rollback.changed, isFalse);
  });
}
