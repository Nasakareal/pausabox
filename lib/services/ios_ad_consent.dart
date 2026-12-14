import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'ios_release_config.dart';
import 'premium_service.dart';
import 'ad_free_access.dart';

class IosAdConsent {
  static Future<bool>? _session;
  static bool _allowed = false;
  static bool _running = false;
  static bool _privacyOpen = false;
  static DateTime? _lastAttempt;
  static int generation = 0;
  static bool get allowed => !IosReleaseConfig.isIOS || _allowed;
  static Future<bool> prepare() {
    if (!IosReleaseConfig.isIOS) return Future.value(true);
    if (AdFreeAccess.active) return Future.value(false);
    if (_privacyOpen) return Future.value(false);
    if (!_running && !_allowed && _lastAttempt != null && DateTime.now().difference(_lastAttempt!) >= const Duration(minutes: 1)) {
      _session = null;
    }
    return _session ??= _prepare().whenComplete(() { _running = false; });
  }

  static Future<bool> _prepare() async {
    _running = true;
    try {
      await WidgetsBinding.instance.endOfFrame;
      await PremiumService.instance.initialEntitlement;
      _lastAttempt = DateTime.now();
      if (AdFreeAccess.active) {
        _session = null;
        return false;
      }
      final update = Completer<bool>();
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () { if (!update.isCompleted) update.complete(true); },
        (error) { if (!update.isCompleted) update.complete(false); },
      );
      final updated = await update.future.timeout(const Duration(seconds: 15), onTimeout: () => false);
      if (updated) {
        final form = Completer<void>();
        ConsentForm.loadAndShowConsentFormIfRequired((error) {
          if (!form.isCompleted) form.complete();
        });
        await form.future;
      }
      _allowed = await ConsentInformation.instance.canRequestAds();
    } catch (error) {
      debugPrint('iOS UMP: $error');
      _allowed = false;
    }
    return _allowed;
  }

  static Future<String> privacyOptions() async {
    if (!IosReleaseConfig.isIOS) return 'No disponible.';
    if (_privacyOpen) return 'Las opciones ya están abiertas.';
    await prepare();
    try {
      final status = await ConsentInformation.instance.getPrivacyOptionsRequirementStatus();
      if (status != PrivacyOptionsRequirementStatus.required) {
        return 'No hay opciones de consentimiento adicionales disponibles.';
      }
      _privacyOpen = true;
      _allowed = false;
      generation++;
      final done = Completer<String>();
      ConsentForm.showPrivacyOptionsForm((error) {
        if (!done.isCompleted) done.complete(error == null ? 'Preferencias guardadas.' : 'No se pudieron abrir las opciones.');
      });
      return await done.future;
    } catch (_) {
      return 'No se pudieron abrir las opciones de privacidad.';
    } finally {
      try {
        _allowed = await ConsentInformation.instance.canRequestAds();
      } catch (_) { _allowed = false; }
      _privacyOpen = false;
      _session = _allowed ? Future.value(true) : null;
    }
  }
}
