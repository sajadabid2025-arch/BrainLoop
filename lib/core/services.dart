import 'announcements.dart';

abstract class AuthService {
  Future<bool> signInWithGoogle();
}

abstract class SyncService {
  Future<void> syncPendingEvents();
  Future<void> backup();
  Future<void> restore();
}

abstract class RemoteConfigService {
  Future<AdPolicy> adPolicy();
}

abstract class AnnouncementService {
  Future<void> refreshCache();
  Future<List<InAppAnnouncement>> cached(AnnouncementContext context);
  Future<InAppAnnouncement?> nextEligible(AnnouncementContext context);
  Future<bool> markSeen(String id, AnnouncementContext context);
  Future<void> markRead(String id);
  Future<void> dismiss(String id);
  Future<void> dontShowAgain(String id);
  Future<void> actionClicked(String id);
  Future<bool> claimReward(String id);
}

abstract class LeaderboardService {
  Future<List<LeaderboardEntry>> globalScores(String gameId);
}

abstract class PurchaseVerificationService {
  Future<bool> verify(String platformReceipt);
}

abstract class AdVerificationService {
  Future<bool> verify(String rewardReference);
}

abstract class NotificationService {
  Future<void> scheduleLocalReminder(DateTime when);
}

abstract class RewardedAdService {
  Future<bool> get available;
  Future<bool> showRewarded(String placement);
}

class AdPolicy {
  const AdPolicy({
    this.rewardedDailyLimit = 5,
    this.rewardedDiamondAmount = 5,
    this.interstitialEnabled = false,
    this.minimumGamesBetweenInterstitials = 4,
    this.minimumMinutesBetweenInterstitials = 15,
    this.newUserGracePeriodDays = 3,
    this.removeAdsOwned = false,
  });
  final int rewardedDailyLimit,
      rewardedDiamondAmount,
      minimumGamesBetweenInterstitials;
  final int minimumMinutesBetweenInterstitials, newUserGracePeriodDays;
  final bool interstitialEnabled, removeAdsOwned;
}

class LeaderboardEntry {
  const LeaderboardEntry(this.name, this.score);
  final String name;
  final int score;
}

// These services make no network calls in phase 1. Disabled online actions are
// explicitly labelled in the UI; they never award unverified currency.
class OfflineServices
    implements
        AuthService,
        SyncService,
        RemoteConfigService,
        AnnouncementService,
        LeaderboardService,
        PurchaseVerificationService,
        AdVerificationService,
        NotificationService,
        RewardedAdService {
  @override
  Future<bool> signInWithGoogle() async => false;
  @override
  Future<void> syncPendingEvents() async {}
  @override
  Future<void> backup() async {}
  @override
  Future<void> restore() async {}
  @override
  Future<AdPolicy> adPolicy() async => const AdPolicy();
  @override
  Future<void> refreshCache() async {}
  @override
  Future<List<InAppAnnouncement>> cached(AnnouncementContext context) async => const [];
  @override
  Future<InAppAnnouncement?> nextEligible(AnnouncementContext context) async => null;
  @override
  Future<bool> markSeen(String id, AnnouncementContext context) async => false;
  @override
  Future<void> markRead(String id) async {}
  @override
  Future<void> dismiss(String id) async {}
  @override
  Future<void> dontShowAgain(String id) async {}
  @override
  Future<void> actionClicked(String id) async {}
  @override
  Future<bool> claimReward(String id) async => false;
  @override
  Future<List<LeaderboardEntry>> globalScores(String gameId) async => const [];
  @override
  Future<bool> verify(String reference) async => false;
  @override
  Future<bool> get available async => false;
  @override
  Future<bool> showRewarded(String placement) async => false;
  @override
  Future<void> scheduleLocalReminder(DateTime when) async {}
}
