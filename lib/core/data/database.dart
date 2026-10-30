import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';

part 'database.g.dart';

// Drift owns the connection and transactions. The explicit SQL schema keeps the
// event and wallet constraints visible to future PHP sync implementers.
class SchemaMeta extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  @override
  Set<Column> get primaryKey => {key};
}

@DriftDatabase(tables: [SchemaMeta])
class BrainDatabase extends _$BrainDatabase {
  BrainDatabase([QueryExecutor? executor])
    : super(
        executor ??
            driftDatabase(
              name: 'brainloop',
              native: const DriftNativeOptions(
                databaseDirectory: getApplicationSupportDirectory,
              ),
            ),
      );

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      for (final sql in schemaStatements) {
        await customStatement(sql);
      }
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        // Version 1 only contained SchemaMeta in generated Drift tables. Keep
        // every original row and backfill the derived score in-place.
        await customStatement(
          'ALTER TABLE sessions ADD COLUMN normalized_score INTEGER NOT NULL DEFAULT 0 CHECK(normalized_score BETWEEN 0 AND 1000)',
        );
        await customStatement(
          '''UPDATE sessions SET normalized_score = MIN(1000,
          CAST(1000.0 * score / (MAX(1, rounds) * (125 + 30 *
            CASE difficulty WHEN 'easy' THEN 0 WHEN 'medium' THEN 1
              WHEN 'hard' THEN 2 WHEN 'expert' THEN 3 ELSE 4 END)) AS INTEGER))''',
        );
        await customStatement(
          'CREATE INDEX idx_sessions_day_game ON sessions(played_day, game_id)',
        );
        await customStatement(
          'ALTER TABLE events ADD COLUMN attempt_count INTEGER NOT NULL DEFAULT 0',
        );
        await customStatement(
          'ALTER TABLE events ADD COLUMN last_attempt_at TEXT',
        );
        await customStatement(
          'ALTER TABLE events ADD COLUMN acknowledged_at TEXT',
        );
      }
      if (from < 3) {
        // Older sessions did not record the actual terminal state. Keep the
        // historical majority rule for those rows; every new run stores its
        // explicit outcome, including a timeout or exhausted lives.
        await customStatement(
          'ALTER TABLE sessions ADD COLUMN won INTEGER NOT NULL DEFAULT 0 CHECK(won IN (0,1))',
        );
        await customStatement(
          'UPDATE sessions SET won=CASE WHEN correct * 2 > rounds THEN 1 ELSE 0 END',
        );
      }
      if (from < 4) {
        await customStatement(announcementsTableSql);
        await customStatement(announcementReceiptsTableSql);
        await customStatement(announcementIndexSql);
      } else if (from < 5) {
        for (final column in announcementV5Columns) {
          await customStatement('ALTER TABLE announcements ADD COLUMN $column');
        }
        for (final column in announcementReceiptV5Columns) {
          await customStatement('ALTER TABLE announcement_receipts ADD COLUMN $column');
        }
        await customStatement(
          "UPDATE announcements SET created_at=starts_at, primary_button_action=action_route WHERE created_at=''",
        );
        await customStatement('''UPDATE announcement_receipts SET
          dont_show_again_at=suppressed_at,
          show_count=CASE WHEN read_at IS NOT NULL OR suppressed_at IS NOT NULL THEN 1 ELSE 0 END,
          first_seen_at=COALESCE(read_at,suppressed_at),
          last_seen_at=COALESCE(read_at,suppressed_at)''');
        await customStatement(announcementIndexSql);
      }
      if (from < 5) {
        // This ID was an unconditional sample in v4. Preserve its receipt,
        // but never show development content in production upgrades.
        await customStatement(
          "UPDATE announcements SET active=0 WHERE id='offline_play_v1'",
        );
      }
    },
  );

  Future<List<Map<String, dynamic>>> rows(
    String sql, [
    List<Variable> args = const [],
  ]) async => (await customSelect(
    sql,
    variables: args,
  ).get()).map((e) => e.data).toList();

  Future<Map<String, dynamic>?> one(
    String sql, [
    List<Variable> args = const [],
  ]) async {
    final values = await rows(sql, args);
    return values.isEmpty ? null : values.first;
  }
}

const announcementsTableSql = '''CREATE TABLE announcements (
    id TEXT PRIMARY KEY, title_json TEXT NOT NULL, body_json TEXT NOT NULL,
    action_route TEXT, starts_at TEXT NOT NULL, expires_at TEXT,
    priority INTEGER NOT NULL DEFAULT 0, active INTEGER NOT NULL DEFAULT 1 CHECK(active IN (0,1)),
    image_url TEXT, icon TEXT, primary_button_text TEXT, primary_button_action TEXT,
    secondary_button_text TEXT, kind TEXT NOT NULL DEFAULT 'information',
    audience TEXT NOT NULL DEFAULT 'all', target_segment TEXT,
    show_once INTEGER NOT NULL DEFAULT 1 CHECK(show_once IN (0,1)),
    show_on_every_launch INTEGER NOT NULL DEFAULT 0 CHECK(show_on_every_launch IN (0,1)),
    max_shows INTEGER CHECK(max_shows IS NULL OR max_shows > 0),
    allow_dont_show_again INTEGER NOT NULL DEFAULT 1 CHECK(allow_dont_show_again IN (0,1)),
    dismissible INTEGER NOT NULL DEFAULT 1 CHECK(dismissible IN (0,1)),
    target_language TEXT, target_platform TEXT NOT NULL DEFAULT 'all',
    min_app_version TEXT, max_app_version TEXT, created_at TEXT NOT NULL)''';
const announcementReceiptsTableSql = '''CREATE TABLE announcement_receipts (
    announcement_id TEXT PRIMARY KEY REFERENCES announcements(id) ON DELETE CASCADE,
    read_at TEXT, suppressed_at TEXT, dismissed_at TEXT, dont_show_again_at TEXT,
    show_count INTEGER NOT NULL DEFAULT 0 CHECK(show_count >= 0),
    first_seen_at TEXT, last_seen_at TEXT, last_shown_launch_id TEXT)''';
const announcementIndexSql =
    'CREATE INDEX idx_announcements_active_priority ON announcements(active,priority DESC,starts_at DESC)';

const announcementV5Columns = <String>[
  'image_url TEXT', 'icon TEXT', 'primary_button_text TEXT',
  'primary_button_action TEXT', 'secondary_button_text TEXT',
  "kind TEXT NOT NULL DEFAULT 'information'", "audience TEXT NOT NULL DEFAULT 'all'",
  'target_segment TEXT', 'show_once INTEGER NOT NULL DEFAULT 1',
  'show_on_every_launch INTEGER NOT NULL DEFAULT 0', 'max_shows INTEGER',
  'allow_dont_show_again INTEGER NOT NULL DEFAULT 1',
  'dismissible INTEGER NOT NULL DEFAULT 1', 'target_language TEXT',
  "target_platform TEXT NOT NULL DEFAULT 'all'", 'min_app_version TEXT',
  'max_app_version TEXT', "created_at TEXT NOT NULL DEFAULT ''",
];
const announcementReceiptV5Columns = <String>[
  'dismissed_at TEXT', 'dont_show_again_at TEXT',
  'show_count INTEGER NOT NULL DEFAULT 0', 'first_seen_at TEXT',
  'last_seen_at TEXT', 'last_shown_launch_id TEXT',
];

const schemaStatements = <String>[
  '''CREATE TABLE profile (
    id TEXT PRIMARY KEY, installation_id TEXT NOT NULL, name TEXT NOT NULL,
    avatar_id TEXT NOT NULL, character_id TEXT NOT NULL, language TEXT NOT NULL,
    xp INTEGER NOT NULL DEFAULT 0 CHECK(xp >= 0), created_at TEXT NOT NULL)''',
  '''CREATE TABLE balances (
    currency TEXT PRIMARY KEY CHECK(currency IN ('coins','diamonds')),
    amount INTEGER NOT NULL DEFAULT 0 CHECK(amount >= 0))''',
  '''CREATE TABLE wallet_transactions (
    id TEXT PRIMARY KEY, currency TEXT NOT NULL, amount INTEGER NOT NULL CHECK(amount <> 0),
    transaction_type TEXT NOT NULL, source TEXT NOT NULL, reference_id TEXT NOT NULL,
    balance_before INTEGER NOT NULL, balance_after INTEGER NOT NULL CHECK(balance_after >= 0),
    created_at TEXT NOT NULL)''',
  'CREATE INDEX idx_wallet_created ON wallet_transactions(created_at DESC)',
  '''CREATE TABLE events (
    id TEXT PRIMARY KEY, installation_id TEXT NOT NULL, event_type TEXT NOT NULL,
    payload_json TEXT NOT NULL, created_at TEXT NOT NULL, synced INTEGER NOT NULL DEFAULT 0,
    attempt_count INTEGER NOT NULL DEFAULT 0, last_attempt_at TEXT, acknowledged_at TEXT)''',
  'CREATE INDEX idx_events_sync ON events(synced, created_at)',
  '''CREATE TABLE sessions (
    id TEXT PRIMARY KEY, game_id TEXT NOT NULL, mode TEXT NOT NULL, difficulty TEXT NOT NULL,
    score INTEGER NOT NULL CHECK(score >= 0), rounds INTEGER NOT NULL, correct INTEGER NOT NULL,
    duration_ms INTEGER NOT NULL, played_at TEXT NOT NULL, played_day TEXT NOT NULL,
    normalized_score INTEGER NOT NULL DEFAULT 0 CHECK(normalized_score BETWEEN 0 AND 1000),
    won INTEGER NOT NULL DEFAULT 0 CHECK(won IN (0,1)))''',
  'CREATE INDEX idx_sessions_game ON sessions(game_id, score DESC)',
  'CREATE INDEX idx_sessions_date ON sessions(played_at DESC)',
  'CREATE INDEX idx_sessions_day_game ON sessions(played_day, game_id)',
  '''CREATE TABLE inventory (
    item_id TEXT PRIMARY KEY, kind TEXT NOT NULL, acquired_at TEXT NOT NULL,
    equipped INTEGER NOT NULL DEFAULT 0, favorite INTEGER NOT NULL DEFAULT 0)''',
  '''CREATE TABLE missions (
    id TEXT PRIMARY KEY, spec_id TEXT NOT NULL, period_key TEXT NOT NULL,
    progress INTEGER NOT NULL DEFAULT 0, target INTEGER NOT NULL, claimed INTEGER NOT NULL DEFAULT 0)''',
  '''CREATE TABLE achievements (
    id TEXT PRIMARY KEY, unlocked_at TEXT NOT NULL)''',
  '''CREATE TABLE daily_challenges (
    day TEXT PRIMARY KEY, game_id TEXT NOT NULL, difficulty TEXT NOT NULL,
    completed INTEGER NOT NULL DEFAULT 0, score INTEGER NOT NULL DEFAULT 0)''',
  '''CREATE TABLE activity (
    day TEXT PRIMARY KEY, games INTEGER NOT NULL DEFAULT 0, score INTEGER NOT NULL DEFAULT 0)''',
  '''CREATE TABLE preferences (
    key TEXT PRIMARY KEY, value TEXT NOT NULL)''',
  '''CREATE TABLE streak (
    id INTEGER PRIMARY KEY CHECK(id = 1), current_days INTEGER NOT NULL DEFAULT 0,
    best_days INTEGER NOT NULL DEFAULT 0, last_day TEXT, freezes INTEGER NOT NULL DEFAULT 0)''',
  '''CREATE TABLE claims (
    id TEXT PRIMARY KEY, claimed_at TEXT NOT NULL)''',
  '''CREATE TABLE ad_rewards (
    id TEXT PRIMARY KEY, placement TEXT NOT NULL, status TEXT NOT NULL, created_at TEXT NOT NULL)''',
  announcementsTableSql,
  announcementReceiptsTableSql,
  announcementIndexSql,
];
