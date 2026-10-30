import 'dart:async';

import 'package:brainloop/core/announcements.dart';
import 'package:brainloop/app/app.dart';
import 'package:brainloop/core/data/database.dart';
import 'package:brainloop/core/data/announcement_repository.dart';
import 'package:brainloop/core/data/repository.dart';
import 'package:brainloop/core/state.dart';
import 'package:brainloop/features/home/announcement_ui.dart';
import 'package:brainloop/features/home/home_page.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class DeferredAnnouncementService extends CachedAnnouncementService {
  DeferredAnnouncementService(super.repository);
  final refresh = Completer<void>();

  @override
  Future<void> refreshCache() => refresh.future;
}

InAppAnnouncement notice({
  String id = 'notice',
  DateTime? startsAt,
  DateTime? expiresAt,
  AnnouncementState state = const AnnouncementState(),
  bool showOnce = true,
  bool showOnEveryLaunch = false,
  int? maxShows,
  String targetPlatform = 'all',
  String? targetLanguage,
  String? minAppVersion,
  String? maxAppVersion,
  AnnouncementAudience audience = AnnouncementAudience.all,
  String? targetSegment,
}) => InAppAnnouncement(
  id: id,
  titles: const {'en': 'An update', 'fa': 'یک اطلاعیه'},
  bodies: const {'en': 'Read the details', 'fa': 'جزئیات را بخوانید'},
  startsAt: startsAt ?? DateTime.utc(2026, 1),
  createdAt: DateTime.utc(2026, 1),
  expiresAt: expiresAt,
  state: state,
  showOnce: showOnce,
  showOnEveryLaunch: showOnEveryLaunch,
  maxShows: maxShows,
  targetPlatform: targetPlatform,
  targetLanguage: targetLanguage,
  minAppVersion: minAppVersion,
  maxAppVersion: maxAppVersion,
  audience: audience,
  targetSegment: targetSegment,
  primaryButtonAction: '/games',
);

AnnouncementContext contextFor({
  String launchId = 'launch-1',
  String language = 'en',
  String platform = 'android',
  String appVersion = '0.1.0',
  bool signedIn = false,
  bool premium = false,
  String? segment,
}) => AnnouncementContext(
  now: DateTime.utc(2026, 9, 30),
  launchId: launchId,
  language: language,
  platform: platform,
  appVersion: appVersion,
  signedIn: signedIn,
  premium: premium,
  userSegment: segment,
);

void main() {
  test('show once, every launch, maximum shows and local statuses', () {
    final context = contextFor();
    expect(announcementEligible(notice(), context), isTrue);
    final seen = AnnouncementState(
      showCount: 1,
      firstSeenAt: context.now,
      lastSeenAt: context.now,
      lastShownLaunchId: 'launch-1',
    );
    expect(seen.status, AnnouncementStatus.seen);
    expect(announcementEligible(notice(state: seen), context), isFalse);
    expect(announcementEligible(notice(state: seen), contextFor(launchId: 'next')),
        isFalse);
    expect(announcementEligible(notice(
      state: seen, showOnce: false, showOnEveryLaunch: true, maxShows: 2,
    ), contextFor(launchId: 'next')), isTrue);
    expect(announcementEligible(notice(
      state: seen, showOnce: false, showOnEveryLaunch: true, maxShows: 1,
    ), contextFor(launchId: 'next')), isFalse);
    final blocked = AnnouncementState(
      showCount: 1, dontShowAgainAt: context.now,
    );
    expect(blocked.status, AnnouncementStatus.dontShowAgain);
    expect(announcementEligible(notice(
      state: blocked, showOnce: false, showOnEveryLaunch: true,
    ), contextFor(launchId: 'next')), isFalse);
    final dismissed = AnnouncementState(dismissedAt: context.now);
    expect(dismissed.status, AnnouncementStatus.dismissed);
    expect(announcementEligible(notice(
      state: dismissed, showOnce: false,
    ), contextFor(launchId: 'next')), isFalse);
  });

  test('expiration, language, platform, version, audience and segment', () {
    expect(announcementEligible(notice(
      startsAt: DateTime.utc(2026, 10),
    ), contextFor()), isFalse);
    expect(announcementEligible(notice(
      expiresAt: DateTime.utc(2026, 9, 30),
    ), contextFor()), isFalse);
    expect(announcementEligible(notice(targetPlatform: 'ios'), contextFor()),
        isFalse);
    expect(announcementEligible(notice(targetPlatform: 'android'), contextFor()),
        isTrue);
    expect(announcementEligible(notice(targetLanguage: 'fa'), contextFor()),
        isFalse);
    expect(announcementEligible(notice(targetLanguage: 'fa'),
        contextFor(language: 'fa')), isTrue);
    expect(announcementEligible(notice(minAppVersion: '0.2.0'), contextFor()),
        isFalse);
    expect(announcementEligible(notice(maxAppVersion: '0.0.9'), contextFor()),
        isFalse);
    expect(compareAppVersions('1.10.0', '1.9.9'), greaterThan(0));
    expect(announcementEligible(notice(audience: AnnouncementAudience.guests),
        contextFor(signedIn: true)), isFalse);
    expect(announcementEligible(notice(audience: AnnouncementAudience.signedIn),
        contextFor(signedIn: true)), isTrue);
    expect(announcementEligible(notice(audience: AnnouncementAudience.premium),
        contextFor(premium: false)), isFalse);
    expect(announcementEligible(notice(targetSegment: 'students'), contextFor()),
        isFalse);
    expect(announcementEligible(notice(targetSegment: 'students'),
        contextFor(segment: 'students')), isTrue);
  });

  test('malformed remote content and unsafe actions fail closed', () {
    final valid = <String, dynamic>{
      'id': 'remote_one',
      'title': {'en': 'News'},
      'message': {'en': 'Details'},
      'startAt': '2026-01-01T00:00:00Z',
      'createdAt': '2026-01-01T00:00:00Z',
      'primaryButtonAction': '/games',
    };
    expect(InAppAnnouncement.tryFromPayload(valid)?.id, 'remote_one');
    expect(InAppAnnouncement.tryFromPayload({
      ...valid, 'primaryButtonAction': 'javascript:bad',
    }), isNull);
    expect(InAppAnnouncement.tryFromPayload({
      ...valid, 'imageUrl': 'http://example.org/pixel.png',
    }), isNull);
    expect(InAppAnnouncement.tryFromPayload({...valid, 'title': []}), isNull);
    expect(InAppAnnouncement.tryFromPayload({
      ...valid, 'endAt': '2025-01-01T00:00:00Z',
    }), isNull);
    expect(InAppAnnouncement.tryFromPayload({
      ...valid, 'type': 'unknown',
    }), isNull);
  });

  testWidgets('announcement panel respects RTL and compact layout', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: Scaffold(
        body: Builder(builder: (context) => FilledButton(
          onPressed: () => showAnnouncementPanel(
            context, notice(), language: 'fa', reduceMotion: true,
          ),
          child: const Text('Open'),
        )),
      ),
    ));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('یک اطلاعیه'), findsOneWidget);
    expect(Directionality.of(tester.element(find.text('یک اطلاعیه'))),
        TextDirection.rtl);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('بخوان'));
    await tester.pumpAndSettle();
  });

  testWidgets('offline Home opens without a server or announcement', (tester) async {
    final db = BrainDatabase(NativeDatabase.memory());
    final repo = LocalRepository(db, 'offline-widget');
    addTearDown(() => db.close());
    await repo.initialize();
    await repo.setPreference('onboarding_done', 'true');
    final snapshot = await repo.snapshot();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        repositoryProvider.overrideWithValue(repo),
        initialSnapshotProvider.overrideWithValue(snapshot),
      ],
      child: const BrainApp(),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.text('Discover BrainLoop offline'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('late refresh cannot show a second automatic modal', (tester) async {
    final db = BrainDatabase(NativeDatabase.memory());
    final repo = LocalRepository(db, 'one-announcement-per-launch');
    addTearDown(() => db.close());
    await repo.initialize();
    await repo.setPreference('onboarding_done', 'true');
    final now = DateTime.now().toUtc();
    await repo.upsertAnnouncements([
      InAppAnnouncement(
        id: 'highest', titles: const {'en': 'First notice'},
        bodies: const {'en': 'First message'},
        startsAt: now.subtract(const Duration(days: 1)),
        createdAt: now, priority: 10,
      ),
      InAppAnnouncement(
        id: 'lower', titles: const {'en': 'Second notice'},
        bodies: const {'en': 'Second message'},
        startsAt: now.subtract(const Duration(days: 1)),
        createdAt: now, priority: 1,
      ),
    ]);
    final service = DeferredAnnouncementService(repo);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        repositoryProvider.overrideWithValue(repo),
        initialSnapshotProvider.overrideWithValue(await repo.snapshot()),
        announcementServiceProvider.overrideWithValue(service),
      ],
      child: const BrainApp(),
    ));
    await tester.pumpAndSettle();
    expect(find.text('First notice'), findsOneWidget);
    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();
    service.refresh.complete();
    await tester.pumpAndSettle();
    expect(find.text('Second notice'), findsNothing);
    expect((await db.one(
      "SELECT COUNT(*) AS n FROM announcement_receipts WHERE show_count>0",
    ))?['n'], 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
