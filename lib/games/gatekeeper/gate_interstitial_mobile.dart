import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../../services/ad_free_access.dart';
import '../../services/ios_release_config.dart';
import '../../services/ios_ad_consent.dart';

class GateInterstitial {
  GateInterstitial._();
  static final GateInterstitial instance = GateInterstitial._();

  InterstitialAd? _ad;
  bool _loading = false;
  bool _showing = false;
  int _generation = -1;

  String get _unitId {
    const android = String.fromEnvironment(
      'GATE_INTERSTITIAL_ANDROID',
      defaultValue: 'ca-app-pub-3419321137331797/2050523117',
    );
    if (Platform.isIOS) {
      const specific = String.fromEnvironment('GATE_INTERSTITIAL_IOS');
      return kReleaseMode && !IosReleaseConfig.testAds && specific.isNotEmpty ? specific : IosReleaseConfig.interstitial;
    }
    if (kReleaseMode) return android;
    return Platform.isAndroid
        ? 'ca-app-pub-3940256099942544/1033173712'
        : 'ca-app-pub-3940256099942544/4411468910';
  }

  bool get _supported => Platform.isAndroid || Platform.isIOS;
  bool get isReady => _ad != null && !_showing && IosAdConsent.allowed && _generation == IosAdConsent.generation;

  Future<void> preload() async {
    if (AdFreeAccess.active) {
      dispose();
      return;
    }
    if (_generation != IosAdConsent.generation) dispose();
    if (!_supported || _unitId.isEmpty || _loading || _showing || _ad != null) {
      return;
    }
    _loading = true;
    try {
      if (!await IosAdConsent.prepare() || AdFreeAccess.active) return;
      final generation = IosAdConsent.generation;
      await MobileAds.instance.initialize();
      final loaded = Completer<InterstitialAd?>();
      await InterstitialAd.load(
        adUnitId: _unitId,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            if (!loaded.isCompleted) { loaded.complete(ad); } else { unawaited(ad.dispose()); }
          },
          onAdFailedToLoad: (_) {
            if (!loaded.isCompleted) loaded.complete(null);
          },
        ),
      );
      final ad = await loaded.future.timeout(
        const Duration(seconds: 20),
        onTimeout: () { if (!loaded.isCompleted) loaded.complete(null); return null; },
      );
      if (ad != null) {
        if (_ad != null || AdFreeAccess.active || !IosAdConsent.allowed || generation != IosAdConsent.generation) {
          ad.dispose();
        } else {
          _ad = ad;
          _generation = generation;
        }
      }
    } catch (_) {
    } finally {
      _loading = false;
    }
  }

  Future<bool> showIfReady() async {
    if (AdFreeAccess.active) return false;
    final ad = _ad;
    if (!isReady || ad == null) { unawaited(preload()); return false; }
    _showing = true;
    _ad = null;
    final done = Completer<bool>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (value) {
        value.dispose();
        _showing = false;
        if (!done.isCompleted) done.complete(true);
      },
      onAdFailedToShowFullScreenContent: (value, _) {
        value.dispose();
        _showing = false;
        if (!done.isCompleted) done.complete(false);
      },
    );
    try {
      await ad.show();
      return await done.future.timeout(
        const Duration(seconds: 90),
        onTimeout: () => false,
      );
    } catch (_) {
      ad.dispose();
      return false;
    } finally {
      _showing = false;
    }
  }

  void dispose() {
    _ad?.dispose();
    _ad = null;
  }
}
