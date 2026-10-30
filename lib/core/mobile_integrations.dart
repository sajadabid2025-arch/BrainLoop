import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'services.dart';

/// Intentionally user-initiated. Ads never delay the launch path or gameplay.
/// All ad units remain Google's documented test IDs in debug mode.
/// A production build without an explicit unit ID does not load ads.
class BrainMobileAds implements RewardedAdService {
  BrainMobileAds();
  static const _androidRewardedTest =
      'ca-app-pub-3940256099942544/5224354917';
  static const _iosRewardedTest =
      'ca-app-pub-3940256099942544/1712485313';
  static const _androidInterstitialTest =
      'ca-app-pub-3940256099942544/1033173712';
  static const _iosInterstitialTest =
      'ca-app-pub-3940256099942544/4411468910';

  static const _releaseRewarded = String.fromEnvironment('BRAINLOOP_REWARDED_UNIT');
  static const _releaseInterstitial = String.fromEnvironment('BRAINLOOP_INTERSTITIAL_UNIT');
  bool _loading = false;
  Future<void>? _initialization;
  int completedGamesSinceAd = 0;
  DateTime? lastInterstitial;
  DateTime? firstPlayAt;

  bool get _supported => !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);
  String? _unit({required bool rewarded}) {
    if (!_supported) return null;
    if (kDebugMode) {
      if (defaultTargetPlatform == TargetPlatform.android) return rewarded ? _androidRewardedTest : _androidInterstitialTest;
      return rewarded ? _iosRewardedTest : _iosInterstitialTest;
    }
    final id = rewarded ? _releaseRewarded : _releaseInterstitial;
    return id.startsWith('ca-app-pub-') && !id.startsWith('ca-app-pub-3940256099942544/')
      ? id : null;
  }

  Future<void> _ready() => _initialization ??= MobileAds.instance
    .initialize().then((_) {}).catchError((Object _) {});

  @override
  Future<bool> get available async => _unit(rewarded: true) != null;

  @override
  Future<bool> showRewarded(String placement) async {
    final unit = _unit(rewarded: true);
    if (unit == null || _loading) return false;
    _loading = true;
    try {
      await _ready();
      final completed = Completer<bool>();
      await RewardedAd.load(
        adUnitId: unit,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            var earned = false;
            ad.fullScreenContentCallback = FullScreenContentCallback(
              onAdDismissedFullScreenContent: (ad) {
                ad.dispose();
                if (!completed.isCompleted) completed.complete(earned);
              },
              onAdFailedToShowFullScreenContent: (ad, error) {
                ad.dispose();
                if (!completed.isCompleted) completed.complete(false);
              },
            );
            try {
              ad.show(onUserEarnedReward: (_, reward) {
                // This is the ONLY callback that authorizes an ad reward.
                earned = true;
              });
            } catch (_) {
              ad.dispose();
              if (!completed.isCompleted) completed.complete(false);
            }
          },
          onAdFailedToLoad: (_) {
            if (!completed.isCompleted) completed.complete(false);
          },
        ),
      );
      return await completed.future;
    } catch (_) {
      return false;
    } finally {
      _loading = false;
    }
  }

  /// Call only after completed games, never at app startup or inside play.
  /// Disabled by default until publisher activates AdPolicy.
  Future<void> maybeShowInterstitial(AdPolicy policy,
      {required int gamesPlayed, required DateTime firstPlay}) async {
    if (!policy.interstitialEnabled || policy.removeAdsOwned) return;
    final unit = _unit(rewarded: false);
    if (unit == null) return;
    final now = DateTime.now();
    if (now.difference(firstPlay).inDays < policy.newUserGracePeriodDays ||
        completedGamesSinceAd < policy.minimumGamesBetweenInterstitials ||
        (lastInterstitial != null && now.difference(lastInterstitial!).inMinutes
          < policy.minimumMinutesBetweenInterstitials)) return;
    try {
      await _ready();
      await InterstitialAd.load(
        adUnitId: unit, request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            ad.fullScreenContentCallback = FullScreenContentCallback(
              onAdDismissedFullScreenContent: (ad) => ad.dispose(),
              onAdFailedToShowFullScreenContent: (ad, error) => ad.dispose(),
            );
            completedGamesSinceAd = 0;
            lastInterstitial = now;
            ad.show();
          },
          onAdFailedToLoad: (_) {},
        ),
      );
    } catch (_) {
      // A failed ad is invisible to offline gameplay.
    }
  }
}

/// A Google link is NOT a cloud backup; the guest SQLite data is untouched.
/// Client configuration and Android SHA fingerprints are required by Google.
class BrainGoogleAuth implements AuthService {
  Future<void>? _initialized;
  String? linkedSubject;
  String? linkedEmail;
  @override
  Future<bool> signInWithGoogle() async {
    if (kIsWeb || !(defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS)) {
      return false;
    }
    try {
      const serverId = String.fromEnvironment('BRAINLOOP_GOOGLE_SERVER_CLIENT_ID');
      _initialized ??= GoogleSignIn.instance.initialize(
        serverClientId: serverId.isEmpty ? null : serverId,
      );
      await _initialized;
      if (!GoogleSignIn.instance.supportsAuthenticate()) return false;
      final account = await GoogleSignIn.instance.authenticate();
      linkedSubject = account.id;
      linkedEmail = account.email;
      return true;
    } catch (_) {
      return false;
    }
  }
}
