import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'announcements.dart';
import 'catalog.dart';
import 'data/announcement_repository.dart';
import 'data/repository.dart';
import 'services.dart';
import 'mobile_integrations.dart';
import 'localization/strings.dart' show loadLanguage;

final repositoryProvider = Provider<LocalRepository>(
  (ref) => throw StateError('Repository not initialized'),
);
final initialSnapshotProvider = Provider<AppSnapshot>(
  (ref) => throw StateError('Snapshot not initialized'),
);
final offlineServicesProvider = Provider<OfflineServices>(
  (ref) => OfflineServices(),
);
final mobileAdsProvider = Provider<BrainMobileAds>((ref) => BrainMobileAds());
final googleAuthProvider = Provider<BrainGoogleAuth>((ref) => BrainGoogleAuth());
final statisticsProvider = FutureProvider<StatisticsSummary>(
  (ref) => ref.read(repositoryProvider).statistics(),
);
final announcementServiceProvider = Provider<AnnouncementService>(
  (ref) => CachedAnnouncementService(ref.read(repositoryProvider)),
);
final announcementLaunchIdProvider = Provider<String>(
  (ref) => const Uuid().v4(),
);
// Shared across Home remounts: at most one automatic announcement per launch.
final announcementAutoShownProvider = StateProvider<bool>((ref) => false);

AnnouncementContext currentAnnouncementContext(WidgetRef ref) {
  final state = ref.read(appProvider);
  return AnnouncementContext(
    now: DateTime.now().toUtc(),
    launchId: ref.read(announcementLaunchIdProvider),
    language: state.language,
    platform: defaultTargetPlatform.name.toLowerCase(),
    appVersion: const String.fromEnvironment(
      'BRAINLOOP_APP_VERSION', defaultValue: '0.1.0',
    ),
    signedIn: state.preferences['google_subject'] != null,
    premium: state.preferences['premium_owned'] == 'true',
  );
}

// The repository reloads only changed domains. These projections preserve
// identity for unrelated mutations, so consumers can subscribe narrowly.
final profileStateProvider = Provider<Map<String, dynamic>>(
  (ref) => ref.watch(appProvider.select((state) => state.profile)),
);
final walletStateProvider = Provider<Map<String, dynamic>>(
  (ref) => ref.watch(appProvider.select((state) => state.balances)),
);
final settingsStateProvider = Provider<Map<String, dynamic>>(
  (ref) => ref.watch(appProvider.select((state) => state.preferences)),
);
final streakStateProvider = Provider<Map<String, dynamic>>(
  (ref) => ref.watch(appProvider.select((state) => state.streak)),
);
final missionStateProvider = Provider<List<Map<String, dynamic>>>(
  (ref) => ref.watch(appProvider.select((state) => state.missionRows)),
);
final achievementStateProvider = Provider<Set<String>>(
  (ref) => ref.watch(appProvider.select((state) => state.unlocked)),
);
final inventoryStateProvider = Provider<List<Map<String, dynamic>>>(
  (ref) => ref.watch(appProvider.select((state) => state.owned)),
);
final gameRecordsStateProvider = Provider<List<Map<String, dynamic>>>(
  (ref) => ref.watch(appProvider.select((state) => state.sessions)),
);
final dailyChallengeStateProvider = Provider<Map<String, dynamic>>(
  (ref) => ref.watch(appProvider.select((state) => state.daily)),
);
final sessionPageProvider =
    FutureProvider.family<List<Map<String, dynamic>>, int>(
      (ref, page) =>
          ref.read(repositoryProvider).sessionsPage(offset: page * 30),
    );

final appProvider = StateNotifierProvider<AppController, AppSnapshot>(
  (ref) => AppController(
    ref.read(repositoryProvider),
    ref.read(initialSnapshotProvider),
    () {
      ref.invalidate(statisticsProvider);
      ref.invalidate(sessionPageProvider);
    },
  ),
);

class AppController extends StateNotifier<AppSnapshot> {
  AppController(this.repository, AppSnapshot initial, this.invalidateStatistics)
    : super(initial);
  final LocalRepository repository;
  final void Function() invalidateStatistics;
  Future<void> _lastRefresh = Future<void>.value();

  Future<void> _enqueue(Future<AppSnapshot> Function() load) {
    final operation = _lastRefresh.then((_) async {
      final fresh = await load();
      if (mounted) state = fresh;
    });
    // A failed read must not permanently block later refreshes. The caller
    // still receives the original error and can present a friendly message.
    _lastRefresh = operation.catchError((Object _, StackTrace __) {});
    return operation;
  }

  Future<void> refresh() => _enqueue(repository.snapshot);

  Future<void> refreshDomains(Set<AppDomain> domains) =>
      _enqueue(() => repository.refreshDomains(state, domains));

  Future<bool> grantAdReward(String impressionId, String placement,
      String currency, int amount) async {
    final granted = await repository.claimVerifiedAdReward(
      impressionId: impressionId, placement: placement,
      currency: currency, amount: amount);
    if (granted) await refreshDomains({AppDomain.wallet});
    return granted;
  }

  Future<void> claimLogin() async {
    await repository.claimLogin();
    await refreshDomains({AppDomain.wallet, AppDomain.loginClaim});
  }

  Future<void> buyHint(String gameId) async {
    await repository.buyHint(gameId);
    await refreshDomains({AppDomain.wallet});
  }

  Future<void> buyStreakFreeze() async {
    await repository.buyStreakFreeze();
    await refreshDomains({AppDomain.wallet, AppDomain.streak});
  }

  Future<void> claimMission(MissionSpec spec) async {
    await repository.claimMission(spec);
    await refreshDomains({AppDomain.wallet, AppDomain.missions});
  }

  Future<void> finishOnboarding(String language, String character) async {
    await repository.finishOnboarding(language, character);
    await refreshDomains({
      AppDomain.profile,
      AppDomain.settings,
      AppDomain.inventory,
    });
  }

  Future<void> rename(String value) async {
    await repository.rename(value);
    await refreshDomains({AppDomain.profile});
  }

  Future<void> language(String value) async {
    await loadLanguage(value);
    await repository.setLanguage(value);
    await refreshDomains({AppDomain.profile});
  }

  Future<void> preference(String key, String value) async {
    await repository.setPreference(key, value);
    await refreshDomains({AppDomain.settings});
  }

  Future<void> purchaseItem(Cosmetic item) async {
    await repository.purchase(item);
    await refreshDomains({
      AppDomain.wallet,
      AppDomain.inventory,
      AppDomain.achievements,
    });
  }

  Future<void> equipItem(Cosmetic item) async {
    await repository.equip(item);
    await refreshDomains({
      AppDomain.inventory,
      AppDomain.profile,
      AppDomain.settings,
    });
  }

  Future<void> favorite(String id) async {
    await repository.favorite(id);
    await refreshDomains({AppDomain.inventory});
  }

  Future<void> toggleGameFavorite(String id) async {
    final values = (state.preferences['game_favorites'] as String? ?? '')
        .split(',')
        .where((e) => e.isNotEmpty)
        .toSet();
    if (!values.add(id)) values.remove(id);
    await repository.setPreference('game_favorites', values.join(','));
    await refreshDomains({AppDomain.settings});
  }

  Future<void> record(GameResult result) async {
    await repository.complete(result);
    invalidateStatistics();
    await refreshDomains({
      AppDomain.profile,
      AppDomain.wallet,
      AppDomain.inventory,
      AppDomain.missions,
      AppDomain.achievements,
      AppDomain.activity,
      AppDomain.streak,
      AppDomain.daily,
      AppDomain.records,
    });
  }
}
