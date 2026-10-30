import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

import 'app/app.dart';
import 'core/announcements.dart';
import 'core/localization/strings.dart' show loadLanguage;
import 'core/data/announcement_repository.dart';
import 'core/data/database.dart';
import 'core/data/repository.dart';
import 'core/state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final database = BrainDatabase();
  final installationId = await _installationId(database);
  final repository = LocalRepository(database, installationId);
  await repository.initialize();
  if (kReleaseMode) {
    await database.customStatement(
      "UPDATE announcements SET active=0 WHERE id='dev_announcement_v1'",
    );
  }
  if (kDebugMode &&
      const bool.fromEnvironment('BRAINLOOP_DEMO_ANNOUNCEMENT')) {
    await repository.upsertAnnouncements([developmentAnnouncement]);
  }
  final initial = await repository.snapshot();
  await loadLanguage(initial.preferences['language'] ?? 'en');
  runApp(
    ProviderScope(
      overrides: [
        repositoryProvider.overrideWithValue(repository),
        initialSnapshotProvider.overrideWithValue(initial),
      ],
      child: const BrainApp(),
    ),
  );
}

Future<String> _installationId(BrainDatabase db) async {
  final row = await db.one(
    "SELECT value FROM schema_meta WHERE key='installation_id'",
  );
  if (row != null) return row['value'] as String;
  String? id;
  try {
    id = await const FlutterSecureStorage().read(
      key: 'brainloop_installation_id',
    );
  } catch (_) {
    /* Local database remains the durable fallback. */
  }
  id ??= const Uuid().v4();
  await db.customStatement(
    "INSERT OR IGNORE INTO schema_meta (key,value) VALUES ('installation_id',?)",
    [id],
  );
  try {
    await const FlutterSecureStorage().write(
      key: 'brainloop_installation_id',
      value: id,
    );
  } catch (_) {
    /* Some desktop keyrings are unavailable; SQLite retains the id. */
  }
  return id;
}
