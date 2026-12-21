import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'ad_free_access.dart';
import 'ios_release_config.dart';
import 'ios_ad_consent.dart';
import 'product_analytics.dart';

class RewardedAds {
  RewardedAds._();

  static final RewardedAds instance = RewardedAds._();

  RewardedAd? _loaded;
  DateTime? _loadedAt;
  InterstitialAd? _legionInterstitial;
  Future<void>? _initialization;
  int _rewardGeneration = -1;
  int _interstitialGeneration = -1;
  Future<void>? _loading;
  Future<void>? _legionLoading;
  Timer? _retryTimer;
  Timer? _legionRetryTimer;
  bool _busy = false;
  bool _legionShowing = false;
  DateTime? _lastRewardEarnedAt;
  static const minInterstitialGap = Duration(minutes: 12);
  static const _minSessionAge = Duration(minutes: 5);
  static const _firstCompletionsWithoutAds = 3;
  final DateTime _sessionStartedAt = DateTime.now();
  DateTime? _lastInterstitialAt;
  int _organicCompletions = 0;

  bool get canShowOrganicInterstitial {
    final now = DateTime.now();
    return !isPremium &&
        now.difference(_sessionStartedAt) >= _minSessionAge &&
        _organicCompletions >= _firstCompletionsWithoutAds &&
        (_lastInterstitialAt == null ||
            now.difference(_lastInterstitialAt!) >= minInterstitialGap) &&
        (_lastRewardEarnedAt == null ||
            now.difference(_lastRewardEarnedAt!) >= minInterstitialGap);
  }

  void recordOrganicCompletion() => _organicCompletions++;

  void recordRewardEarned() {
    _lastRewardEarnedAt = DateTime.now();
  }

  void recordExternalInterstitialShown() {
    _lastInterstitialAt = DateTime.now();
  }


  bool get isPremium => AdFreeAccess.active;

  bool get isSupported =>
      isPremium ||
      ((Platform.isAndroid || Platform.isIOS) && _unitId.isNotEmpty);

  bool get isReady => isPremium || (_loaded != null && !_busy && IosAdConsent.allowed && _rewardGeneration == IosAdConsent.generation);

  bool get isLegionInterstitialSupported =>
      !isPremium &&
      (Platform.isAndroid || Platform.isIOS) &&
      _legionInterstitialUnitId.isNotEmpty;

  bool get isLegionInterstitialReady =>
      _legionInterstitial != null && !_legionShowing && IosAdConsent.allowed && _interstitialGeneration == IosAdConsent.generation;

  String get _unitId {
    const android = String.fromEnvironment(
      'REWARDED_AD_UNIT_ANDROID',
      defaultValue: 'ca-app-pub-3419321137331797/5921028512',
    );

    if (Platform.isIOS) return IosReleaseConfig.rewarded;

    if (kReleaseMode) {
      return android;
    }

    return Platform.isAndroid
        ? 'ca-app-pub-3940256099942544/5224354917'
        : 'ca-app-pub-3940256099942544/1712485313';
  }

  String get _legionInterstitialUnitId {
    const android = String.fromEnvironment(
      'PAUSABOX_INTERSTITIAL_ANDROID_ID',
      defaultValue: 'ca-app-pub-3419321137331797/2050523117',
    );
    if (Platform.isIOS) return IosReleaseConfig.interstitial;

    if (kReleaseMode) {
      return android;
    }

    return Platform.isAndroid
        ? 'ca-app-pub-3940256099942544/1033173712'
        : 'ca-app-pub-3940256099942544/4411468910';
  }

  Future<void> _initialize() async {
    _initialization ??= MobileAds.instance.initialize().then<void>((_) {});

    try {
      await _initialization;
    } catch (_) {
      _initialization = null;
      rethrow;
    }
  }

  void _scheduleRetry() {
    _retryTimer?.cancel();
    _retryTimer = Timer(
      const Duration(seconds: 30),
      () => unawaited(preload()),
    );
  }

  void _scheduleLegionRetry() {
    _legionRetryTimer?.cancel();
    _legionRetryTimer = Timer(
      const Duration(seconds: 30),
      () => unawaited(preloadLegionInterstitial()),
    );
  }

  Future<void> preloadLegionInterstitial() {
    if (_interstitialGeneration != IosAdConsent.generation || isPremium) {
      final old = _legionInterstitial;
      _legionInterstitial = null;
      if (old != null) unawaited(old.dispose());
    }
    if (!isLegionInterstitialSupported ||
        _legionShowing ||
        _legionInterstitial != null) {
      return Future<void>.value();
    }

    return _legionLoading ??= _loadLegionInterstitial().whenComplete(() {
      _legionLoading = null;
    });
  }

  Future<void> _loadLegionInterstitial() async {
    _legionRetryTimer?.cancel();
    try {
      if (!await IosAdConsent.prepare() || isPremium) {
        if (!isPremium) _scheduleLegionRetry();
        return;
      }
      final generation = IosAdConsent.generation;
      await _initialize();
      final result = Completer<InterstitialAd?>();
      await InterstitialAd.load(
        adUnitId: _legionInterstitialUnitId,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            if (result.isCompleted) {
              unawaited(ad.dispose());
              return;
            }
            result.complete(ad);
          },
          onAdFailedToLoad: (error) {
            debugPrint('ADMOB LEGION LOAD ERROR: $error');
            if (!result.isCompleted) result.complete(null);
          },
        ),
      );

      final ad = await result.future.timeout(
        const Duration(seconds: 25),
        onTimeout: () {
          if (!result.isCompleted) result.complete(null);
          return null;
        },
      );
      if (ad == null) {
        _scheduleLegionRetry();
        return;
      }
      if (_legionInterstitial != null || isPremium || !IosAdConsent.allowed || generation != IosAdConsent.generation) {
        unawaited(ad.dispose());
        return;
      }
      _legionInterstitial = ad;
      _interstitialGeneration = generation;
      debugPrint('ADMOB LEGION: intersticial precargado');
    } catch (error) {
      debugPrint('ADMOB LEGION PRELOAD ERROR: $error');
      _scheduleLegionRetry();
    }
  }

  /// Muestra solo un anuncio ya precargado; nunca hace esperar por una carga.
  Future<bool> showLegionInterstitialIfReady() async {
    if (!canShowOrganicInterstitial) return false;
    if (!isLegionInterstitialSupported || _legionShowing) return false;
    final ad = _legionInterstitial;
    if (ad == null || !IosAdConsent.allowed || _interstitialGeneration != IosAdConsent.generation) {
      unawaited(preloadLegionInterstitial());
      return false;
    }

    _legionInterstitial = null;
    _legionShowing = true;
    final done = Completer<bool>();
    ad.fullScreenContentCallback = FullScreenContentCallback<InterstitialAd>(
      onAdDismissedFullScreenContent: (shownAd) {
        unawaited(shownAd.dispose());
        _legionShowing = false;
        if (!done.isCompleted) done.complete(true);
      },
      onAdFailedToShowFullScreenContent: (failedAd, error) {
        debugPrint('ADMOB LEGION SHOW ERROR: $error');
        unawaited(failedAd.dispose());
        _legionShowing = false;
        if (!done.isCompleted) done.complete(false);
      },
    );

    try {
      await ad.show();
      final shown = await done.future;
      if (shown) _lastInterstitialAt = DateTime.now();
      return shown;
    } catch (error) {
      debugPrint('ADMOB LEGION SHOW ERROR: $error');
      unawaited(ad.dispose());
      _legionShowing = false;
      return false;
    } finally {
      unawaited(preloadLegionInterstitial());
    }
  }

  /// Ritmo comun para juegos sin una politica propia: una pausa cada [interval]
  /// victorias. Un video recompensado reciente sustituye al intersticial.
  Future<bool> showInterstitialAfterCompletion(
    String game, {
    int interval = 4,
  }) async {
    final safeGame = game.toLowerCase().replaceAll(RegExp('[^a-z0-9_]+'), '_');
    unawaited(ProductAnalytics.instance.track('game_complete', game: safeGame));
    if (isPremium || interval < 1) return false;
    recordOrganicCompletion();
    final prefs = await SharedPreferences.getInstance();
    final key = 'pausabox_interstitial_completions_v1_$safeGame';
    final count = (prefs.getInt(key) ?? 0) + 1;
    await prefs.setInt(key, count);
    final rewardedAt = _lastRewardEarnedAt;
    if (rewardedAt != null &&
        DateTime.now().difference(rewardedAt) < minInterstitialGap) {
      return false;
    }
    if (count % (interval < 4 ? 4 : interval) != 0) return false;
    final shown = await showLegionInterstitialIfReady();
    unawaited(
      ProductAnalytics.instance.track(
        shown ? 'interstitial_shown' : 'interstitial_unavailable',
        game: safeGame,
      ),
    );
    return shown;
  }

  Future<void> preload() {
    if (isPremium) {
      final loaded = _loaded;
      _loaded = null;
      _loadedAt = null;
      if (loaded != null) unawaited(loaded.dispose());
      return Future<void>.value();
    }
    if (!isSupported || _busy) {
      return Future<void>.value();
    }

    if (_loaded != null && _loadedAt != null) {
      final age = DateTime.now().difference(_loadedAt!);

      if (age < const Duration(minutes: 55) && _rewardGeneration == IosAdConsent.generation) {
        return Future<void>.value();
      }

      unawaited(_loaded!.dispose());
      _loaded = null;
      _loadedAt = null;
    }

    return _loading ??= _load().whenComplete(() {
      _loading = null;
    });
  }

  Future<void> _load() async {
    _retryTimer?.cancel();

    try {
      if (!await IosAdConsent.prepare() || isPremium) {
        if (!isPremium) _scheduleRetry();
        return;
      }
      final generation = IosAdConsent.generation;
      await _initialize();

      final result = Completer<RewardedAd?>();

      await RewardedAd.load(
        adUnitId: _unitId,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            if (result.isCompleted) {
              unawaited(ad.dispose());
              return;
            }

            result.complete(ad);
          },
          onAdFailedToLoad: (error) {
            debugPrint('ADMOB LOAD ERROR: $error');

            if (!result.isCompleted) {
              result.complete(null);
            }
          },
        ),
      );

      final ad = await result.future.timeout(
        const Duration(seconds: 25),
        onTimeout: () {
          if (!result.isCompleted) {
            result.complete(null);
          }

          return null;
        },
      );

      if (ad == null) {
        _scheduleRetry();
        return;
      }

      if (isPremium || !IosAdConsent.allowed || generation != IosAdConsent.generation) {
        unawaited(ad.dispose());
        return;
      }
      _loaded = ad;
      _rewardGeneration = generation;
      _loadedAt = DateTime.now();

      debugPrint('ADMOB: anuncio precargado');
    } catch (error) {
      debugPrint('ADMOB PRELOAD ERROR: $error');
      _scheduleRetry();
    }
  }

  Future<bool> showRewarded() async {
    if (isPremium) return true;
    if (!isSupported || _busy) return false;

    final pending = preload();
    _busy = true;

    RewardedAd? current;

    try {
      await pending;

      if (isPremium) return true;
      if (!IosAdConsent.allowed || _rewardGeneration != IosAdConsent.generation) return false;
      current = _loaded;

      if (current == null) return false;

      _loaded = null;
      _loadedAt = null;

      final done = Completer<bool>();
      var earned = false;
      var dismissed = false;

      current.fullScreenContentCallback = FullScreenContentCallback<RewardedAd>(
        onAdDismissedFullScreenContent: (ad) {
          dismissed = true;
          unawaited(ad.dispose());

          Future<void>.delayed(const Duration(milliseconds: 350), () {
            if (!done.isCompleted) {
              done.complete(earned);
            }
          });
        },
        onAdFailedToShowFullScreenContent: (ad, error) {
          debugPrint('ADMOB SHOW ERROR: $error');
          unawaited(ad.dispose());

          if (!done.isCompleted) {
            done.complete(false);
          }
        },
      );

      await current.show(
        onUserEarnedReward: (_, reward) {
          earned = true;
          recordRewardEarned();
          unawaited(ProductAnalytics.instance.track('rewarded_completed'));

          if (dismissed && !done.isCompleted) {
            done.complete(true);
          }
        },
      );

      return await done.future;
    } catch (error) {
      debugPrint('ADMOB REWARD ERROR: $error');

      if (current != null) {
        unawaited(current.dispose());
      }

      return false;
    } finally {
      _busy = false;
      unawaited(preload());
    }
  }
}
