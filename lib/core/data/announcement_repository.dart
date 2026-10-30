import 'dart:convert';

import 'package:drift/drift.dart';

import '../announcements.dart';
import '../services.dart';
import 'repository.dart';

/// Cache writes and receipt transitions never depend on a network request.
extension LocalAnnouncementRepository on LocalRepository {
  Future<void> upsertAnnouncements(List<InAppAnnouncement> notices) async =>
      db.transaction(() async {
        for (final notice in notices) {
          notice.validate();
          const columns = <String>[
            'id', 'title_json', 'body_json', 'action_route', 'starts_at',
            'expires_at', 'priority', 'active', 'image_url', 'icon',
            'primary_button_text', 'primary_button_action', 'secondary_button_text',
            'kind', 'audience', 'target_segment', 'show_once',
            'show_on_every_launch', 'max_shows', 'allow_dont_show_again',
            'dismissible', 'target_language', 'target_platform',
            'min_app_version', 'max_app_version', 'created_at',
          ];
          final values = <Object?>[
            notice.id, jsonEncode(notice.titles), jsonEncode(notice.bodies),
            notice.primaryButtonAction, notice.startsAt.toUtc().toIso8601String(),
            notice.expiresAt?.toUtc().toIso8601String(), notice.priority,
            notice.active ? 1 : 0, notice.imageUrl, notice.icon,
            notice.primaryButtonText, notice.primaryButtonAction,
            notice.secondaryButtonText, notice.type.name, notice.audience.name,
            notice.targetSegment, notice.showOnce ? 1 : 0,
            notice.showOnEveryLaunch ? 1 : 0, notice.maxShows,
            notice.allowDontShowAgain ? 1 : 0, notice.dismissible ? 1 : 0,
            notice.targetLanguage, notice.targetPlatform, notice.minAppVersion,
            notice.maxAppVersion, notice.createdAt.toUtc().toIso8601String(),
          ];
          await db.customStatement(
            'INSERT INTO announcements (' + columns.join(',') + ') VALUES (' +
            List.filled(columns.length, '?').join(',') + ') ON CONFLICT(id) DO UPDATE SET ' +
            columns.skip(1).map((c) => c + '=excluded.' + c).join(','),
            values,
          );
        }
      });

  /// Skip malformed records; an empty or failed response keeps the old cache.
  Future<int> cacheAnnouncementPayloads(
    Iterable<Map<String, dynamic>> payloads,
  ) async {
    final valid = payloads
        .map(InAppAnnouncement.tryFromPayload)
        .whereType<InAppAnnouncement>()
        .toList();
    await upsertAnnouncements(valid);
    return valid.length;
  }

  Future<List<InAppAnnouncement>> cachedAnnouncements(
    AnnouncementContext context,
  ) async {
    final now = context.now.toUtc().toIso8601String();
    final rows = await db.rows(
      '''SELECT a.*, r.show_count, r.first_seen_at, r.last_seen_at,
        r.read_at, r.dismissed_at, r.dont_show_again_at, r.last_shown_launch_id
        FROM announcements a LEFT JOIN announcement_receipts r
        ON r.announcement_id=a.id
        WHERE a.active=1 AND a.starts_at<=? AND
          (a.expires_at IS NULL OR a.expires_at>?)
        ORDER BY a.priority DESC, a.starts_at DESC LIMIT 100''',
      [Variable.withString(now), Variable.withString(now)],
    );
    final result = <InAppAnnouncement>[];
    for (final row in rows) {
      try {
        final notice = InAppAnnouncement.fromRow(row);
        if (announcementTargeted(notice, context)) result.add(notice);
      } catch (_) {
        // Malformed cached content is isolated from the core application.
      }
    }
    return result;
  }

  Future<InAppAnnouncement?> nextAnnouncement(
    AnnouncementContext context,
  ) async {
    final now = context.now.toUtc().toIso8601String();
    for (var offset = 0;; offset += 50) {
      final rows = await db.rows(
        '''SELECT a.*, r.show_count, r.first_seen_at, r.last_seen_at,
          r.read_at, r.dismissed_at, r.dont_show_again_at, r.last_shown_launch_id
          FROM announcements a LEFT JOIN announcement_receipts r
          ON r.announcement_id=a.id
          WHERE a.active=1 AND a.starts_at<=? AND
            (a.expires_at IS NULL OR a.expires_at>?)
          ORDER BY a.priority DESC, a.starts_at DESC LIMIT 50 OFFSET ?''',
        [Variable.withString(now), Variable.withString(now), Variable.withInt(offset)],
      );
      for (final row in rows) {
        try {
          final notice = InAppAnnouncement.fromRow(row);
          if (announcementEligible(notice, context)) return notice;
        } catch (_) {
          // Continue to the next eligible cached record.
        }
      }
      if (rows.length < 50) return null;
    }
  }

  /// Eligibility and count change share one SQLite transaction.
  Future<bool> markAnnouncementSeen(
    String id,
    AnnouncementContext context,
  ) => db.transaction(() async {
    final row = await db.one(
      '''SELECT a.*, r.show_count, r.first_seen_at, r.last_seen_at,
        r.read_at, r.dismissed_at, r.dont_show_again_at, r.last_shown_launch_id
        FROM announcements a LEFT JOIN announcement_receipts r
        ON r.announcement_id=a.id WHERE a.id=?''',
      [Variable.withString(id)],
    );
    if (row == null) return false;
    late final InAppAnnouncement notice;
    try {
      notice = InAppAnnouncement.fromRow(row);
    } catch (_) {
      return false;
    }
    if (!announcementEligible(notice, context)) return false;
    final now = context.now.toUtc().toIso8601String();
    await db.customStatement(
      'INSERT OR IGNORE INTO announcement_receipts (announcement_id) VALUES (?)',
      [id],
    );
    await db.customStatement(
      '''UPDATE announcement_receipts SET
        show_count=show_count+1, first_seen_at=COALESCE(first_seen_at,?),
        last_seen_at=?,last_shown_launch_id=? WHERE announcement_id=?''',
      [now, now, context.launchId, id],
    );
    await queueAnnouncementEvent('announcement_seen', {
      'id': id, 'show_count': notice.state.showCount + 1,
    });
    return true;
  });

  Future<void> markAnnouncementRead(String id) =>
      _recordAnnouncementInteraction(id, 'announcement_read', 'read_at');

  Future<void> dismissAnnouncement(String id) =>
      _recordAnnouncementInteraction(id, 'announcement_dismissed', 'dismissed_at');

  Future<void> suppressAnnouncement(String id) =>
      _recordAnnouncementInteraction(
        id, 'announcement_dont_show_again', 'dont_show_again_at',
      );

  Future<void> announcementActionClicked(String id) =>
      _recordAnnouncementInteraction(id, 'announcement_action_clicked', null);

  Future<void> _recordAnnouncementInteraction(
    String id, String event, String? column,
  ) => db.transaction(() async {
    final notice = await db.one(
      'SELECT allow_dont_show_again,dismissible FROM announcements WHERE id=?',
      [Variable.withString(id)],
    );
    if (notice == null) return;
    if (column == 'dont_show_again_at' &&
        notice['allow_dont_show_again'] != 1) return;
    if (column == 'dismissed_at' && notice['dismissible'] != 1) return;
    await db.customStatement(
      'INSERT OR IGNORE INTO announcement_receipts (announcement_id) VALUES (?)',
      [id],
    );
    if (column != null) {
      final row = await db.one(
        'SELECT ' + column + ' FROM announcement_receipts WHERE announcement_id=?',
        [Variable.withString(id)],
      );
      if (row?[column] != null) return;
      final now = DateTime.now().toUtc().toIso8601String();
      await db.customStatement(
        'UPDATE announcement_receipts SET ' + column + '=? WHERE announcement_id=?',
        [now, id],
      );
    }
    await queueAnnouncementEvent(event, {'id': id});
  });
}

/// Replacing this with a PHP adapter changes content delivery, not UI or
/// receipt persistence. Reward claims stay disabled until verified remotely.
class CachedAnnouncementService implements AnnouncementService {
  const CachedAnnouncementService(this.repository);
  final LocalRepository repository;

  @override
  Future<void> refreshCache() async {}
  @override
  Future<List<InAppAnnouncement>> cached(AnnouncementContext context) =>
      repository.cachedAnnouncements(context);
  @override
  Future<InAppAnnouncement?> nextEligible(AnnouncementContext context) =>
      repository.nextAnnouncement(context);
  @override
  Future<bool> markSeen(String id, AnnouncementContext context) =>
      repository.markAnnouncementSeen(id, context);
  @override
  Future<void> markRead(String id) => repository.markAnnouncementRead(id);
  @override
  Future<void> dismiss(String id) => repository.dismissAnnouncement(id);
  @override
  Future<void> dontShowAgain(String id) => repository.suppressAnnouncement(id);
  @override
  Future<void> actionClicked(String id) =>
      repository.announcementActionClicked(id);
  @override
  Future<bool> claimReward(String id) async => false;
}
