import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../../services/ad_free_access.dart';
import '../../services/ios_release_config.dart';
import '../../services/ios_ad_consent.dart';

class MarblesRewardedAds extends ChangeNotifier {
  static const _androidProductionId = String.fromEnvironment(
    'CANICAS_REWARDED_ANDROID_ID',
    defaultValue: 'ca-app-pub-3419321137331797/5921028512',
  );
  static const _iosProductionId = String.fromEnvironment(
    'CANICAS_REWARDED_IOS_ID',
  );
  static const _androidTestId = 'ca-app-pub-3940256099942544/5224354917';

  RewardedAd? _loaded;
  bool _loading = false;
  bool _showing = false;
  bool _disposed = false;
  int _generation = -1;

  String? get _unitId {
    if (kIsWeb) return null;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return kReleaseMode
            ? (_androidProductionId.isEmpty ? null : _androidProductionId)
            : _androidTestId;
      case TargetPlatform.iOS:
        final id = kReleaseMode && !IosReleaseConfig.testAds && _iosProductionId.isNotEmpty ? _iosProductionId : IosReleaseConfig.rewarded;
        return id.isEmpty ? null : id;
      default:
        return null;
    }
  }

  bool get configured => AdFreeAccess.active || _unitId != null;
  bool get ready => AdFreeAccess.active || (_loaded != null && !_showing && IosAdConsent.allowed && _generation == IosAdConsent.generation);
  bool get busy => _loading || _showing;

  void preload() {
    if (AdFreeAccess.active) return;
    if (_generation != IosAdConsent.generation) {
      final old = _loaded;
      _loaded = null;
      if (old != null) unawaited(old.dispose());
    }
    if (_disposed || _loading || _showing || _loaded != null) return;
    final id = _unitId;
    if (id == null) return;
    _loading = true;
    notifyListeners();
    unawaited(_load(id));
  }

  Future<void> _load(String adUnitId) async {
    try {
      if (!await IosAdConsent.prepare() || AdFreeAccess.active) {
        if (!_disposed) { _loading = false; notifyListeners(); }
        return;
      }
      final generation = IosAdConsent.generation;
      await MobileAds.instance.initialize();
      if (_disposed) return;
      await RewardedAd.load(
        adUnitId: adUnitId,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            if (_disposed) {
              unawaited(ad.dispose());
              return;
            }
            if (AdFreeAccess.active || !IosAdConsent.allowed || generation != IosAdConsent.generation) {
              unawaited(ad.dispose());
              _loading = false;
              notifyListeners();
              return;
            }
            _loaded = ad;
            _generation = generation;
            _loading = false;
            notifyListeners();
          },
          onAdFailedToLoad: (error) {
            if (_disposed) return;
            debugPrint('CANICAS ADS: sin anuncio: $error');
            _loading = false;
            notifyListeners();
          },
        ),
      );
    } catch (error) {
      if (_disposed) return;
      debugPrint('CANICAS ADS: inicializacion: $error');
      _loading = false;
      notifyListeners();
    }
  }

  Future<bool> watch() async {
    if (AdFreeAccess.active) return true;
    if (_disposed || !ready || _loaded == null) { preload(); return false; }
    final ad = _loaded!;
    _loaded = null;
    _showing = true;
    notifyListeners();
    final result = Completer<bool>();
    var earned = false;
    var closed = false;
    var dismissed = false;

    void finish(bool rewarded) {
      if (closed) return;
      closed = true;
      _showing = false;
      if (!result.isCompleted) result.complete(rewarded);
      if (!_disposed) {
        notifyListeners();
        preload();
      }
    }

    ad.fullScreenContentCallback = FullScreenContentCallback<RewardedAd>(
      onAdDismissedFullScreenContent: (ad) {
        dismissed = true;
        unawaited(ad.dispose());
        Future<void>.delayed(const Duration(milliseconds: 350), () {
          finish(earned);
        });
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('CANICAS ADS: no se pudo mostrar: $error');
        unawaited(ad.dispose());
        finish(false);
      },
    );
    try {
      await ad.show(
        onUserEarnedReward: (ad, reward) {
          earned = true;
          if (dismissed) finish(true);
        },
      );
    } catch (error) {
      debugPrint('CANICAS ADS: fallo al abrir: $error');
      unawaited(ad.dispose());
      finish(false);
    }
    return result.future;
  }

  @override
  void dispose() {
    _disposed = true;
    final ad = _loaded;
    _loaded = null;
    if (ad != null) unawaited(ad.dispose());
    super.dispose();
  }
}
