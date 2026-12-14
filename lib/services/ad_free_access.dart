import 'package:flutter/foundation.dart';

/// Derecho Premium verificado para la sesion actual.
///
/// No se restaura desde preferencias locales: solo [PremiumService] puede
/// activarlo despues de verificar con el servidor (Android) o StoreKit 2 (iOS).
class AdFreeAccess {
  AdFreeAccess._();

  static final ValueNotifier<bool> listenable = ValueNotifier<bool>(false);
  static DateTime? _expiresAt;

  static bool get active {
    final expiresAt = _expiresAt;
    final valid =
        listenable.value &&
        expiresAt != null &&
        expiresAt.isAfter(DateTime.now().toUtc());
    if (!valid && listenable.value) {
      listenable.value = false;
    }
    return valid;
  }

  static Future<bool> isActive() async => active;

  static void setVerified({
    required bool active,
    required DateTime? expiresAt,
  }) {
    _expiresAt = expiresAt?.toUtc();
    listenable.value =
        active &&
        _expiresAt != null &&
        _expiresAt!.isAfter(DateTime.now().toUtc());
  }

  static void clear() => setVerified(active: false, expiresAt: null);
}
