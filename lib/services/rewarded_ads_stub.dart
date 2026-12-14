import 'ad_free_access.dart';

class RewardedAds {
  RewardedAds._();

  static final RewardedAds instance = RewardedAds._();

  bool get isPremium => AdFreeAccess.active;

  bool get isSupported => isPremium;

  bool get isReady => isPremium;

  bool get isLegionInterstitialSupported => false;

  bool get isLegionInterstitialReady => false;

  Future<void> preload() async {}

  Future<void> preloadLegionInterstitial() async {}

  Future<bool> showRewarded() async => isPremium;

  Future<bool> showLegionInterstitialIfReady() async => false;

  Future<bool> showInterstitialAfterCompletion(
    String game, {
    int interval = 2,
  }) async => false;
}
