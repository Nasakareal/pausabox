import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import 'ad_free_access.dart';
import 'ios_release_config.dart';

enum PremiumStoreState {
  loading,
  available,
  productMissing,
  storeUnavailable,
  error,
}

class PremiumService extends ChangeNotifier {
  PremiumService._();

  static final PremiumService instance = PremiumService._();

  static const String productId = 'pausabox_premium';
  String get storeProductId => IosReleaseConfig.isIOS ? IosReleaseConfig.productId : productId;
  String get storeName => IosReleaseConfig.isIOS ? 'App Store' : 'Google Play';
  final Completer<void> _initialEntitlement = Completer<void>();
  Future<void> get initialEntitlement => IosReleaseConfig.isIOS ? _initialEntitlement.future : Future.value();

  Future<bool>? _iosEntitlementCheck;
  static const String basePlanId = 'mensual';
  static const String _verificationUrl = String.fromEnvironment(
    'PREMIUM_VERIFICATION_URL',
  );

  InAppPurchase get _store => InAppPurchase.instance;
  bool get _supportsPurchases => !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android || IosReleaseConfig.isIOS);
  StreamSubscription<List<PurchaseDetails>>? _purchaseSubscription;
  Future<void>? _initialization;
  ProductDetails? _product;
  DateTime? _lastRefresh;
  bool _busy = false;
  PremiumStoreState _state = PremiumStoreState.loading;
  String _message = 'Consultando la tienda…';

  bool get active => AdFreeAccess.active;
  bool get busy => _busy;
  bool get canPurchase =>
      _state == PremiumStoreState.available && _product != null && !_busy;
  bool get verificationConfigured => IosReleaseConfig.isIOS ? IosReleaseConfig.legalConfigured : _verificationUrl.isNotEmpty;
  PremiumStoreState get state => _state;
  String get message => _message;
  String? get price => _product?.price;

  Future<void> initialize() => _initialization ??= _initialize();

  Future<void> _initialize() async {
    AdFreeAccess.clear();
    if (!_supportsPurchases) {
      _state = PremiumStoreState.storeUnavailable;
      _message = 'Premium está disponible en Android y iOS.';
      notifyListeners();
      return;
    }
    try {
      _purchaseSubscription ??= _store.purchaseStream.listen(
      _handlePurchaseUpdates,
      onError: (Object error) {
        _busy = false;
        _message = 'No se pudieron recibir las compras: $error';
        notifyListeners();
      },
    );
    } catch (error) {
      debugPrint('Purchase stream: $error');
    }
    if (IosReleaseConfig.isIOS) {
      try {
        await _refreshIosEntitlement();
      } finally {
        if (!_initialEntitlement.isCompleted) _initialEntitlement.complete();
      }
      Timer.periodic(const Duration(minutes: 2), (_) {
        unawaited(_refreshIosEntitlement());
      });
      await _loadProduct();
    } else {
      await _loadProduct();
      await restore(silent: true);
    }
  }

  Future<void> _loadProduct() async {
    _state = PremiumStoreState.loading;
    _message = 'Consultando $storeName…';
    notifyListeners();
    try {
      if (!await _store.isAvailable()) {
        _state = PremiumStoreState.storeUnavailable;
        _message =
            '$storeName no está disponible en este dispositivo.';
        notifyListeners();
        return;
      }

      final response = await _store.queryProductDetails({storeProductId}).timeout(const Duration(seconds: 20));
      if (response.error != null) {
        _state = PremiumStoreState.error;
        _message =
            '$storeName no pudo consultar Premium: '
            '${response.error!.message}';
        notifyListeners();
        return;
      }

      _product = _selectMonthlyPlan(response.productDetails);
      if (_product == null) {
        _state = PremiumStoreState.productMissing;
        _message =
            IosReleaseConfig.isIOS
                ? 'La suscripción aún no está disponible en App Store.'
                : 'El producto “$productId” o su plan base “$basePlanId” todavía no está disponible en Google Play Console.';
      } else {
        _state = PremiumStoreState.available;
        _message = active
            ? 'Tu suscripción Premium está activa.'
            : 'Premium disponible por ${_product!.price} al mes.';
      }
      notifyListeners();
    } catch (error) {
      _state = PremiumStoreState.error;
      _message = 'No se pudo consultar Premium: $error';
      notifyListeners();
    }
  }

  ProductDetails? _selectMonthlyPlan(List<ProductDetails> products) {
    if (defaultTargetPlatform != TargetPlatform.android) {
      for (final product in products) {
        if (product.id == storeProductId) return product;
      }
      return null;
    }

    GooglePlayProductDetails? fallback;
    for (final product in products.whereType<GooglePlayProductDetails>()) {
      if (product.id != productId || product.subscriptionIndex == null) {
        continue;
      }
      final offers = product.productDetails.subscriptionOfferDetails;
      final offer = offers?[product.subscriptionIndex!];
      if (offer?.basePlanId != basePlanId) continue;
      fallback ??= product;
      if (offer?.offerId == null) return product;
    }
    return fallback;
  }

  Future<void> purchase() async {
    await initialize();
    final product = _product;
    if (product == null || _busy) return;
    if (!verificationConfigured) {
      _message = IosReleaseConfig.isIOS ? 'Premium aún no está disponible.' : 'Configura PREMIUM_VERIFICATION_URL antes de aceptar pagos.';
      notifyListeners();
      return;
    }

    _busy = true;
    _message = 'Abriendo $storeName…';
    notifyListeners();
    try {
      final PurchaseParam parameter;
      if (product is GooglePlayProductDetails) {
        parameter = GooglePlayPurchaseParam(
          productDetails: product,
          offerToken: product.offerToken,
        );
      } else {
        parameter = PurchaseParam(productDetails: product);
      }
      final started = await _store.buyNonConsumable(purchaseParam: parameter);
      if (!started) {
        _busy = false;
        _message = '$storeName no pudo iniciar la compra.';
        notifyListeners();
      }
    } catch (error) {
      _busy = false;
      _message = 'No se pudo iniciar la compra: $error';
      notifyListeners();
    }
  }

  Future<void> restore({bool silent = false}) async {
    if (!_supportsPurchases) return;
    if (!silent) {
      _busy = true;
      _message = 'Restaurando compras…';
      notifyListeners();
    }
    try {
      if (IosReleaseConfig.isIOS && silent) {
        await _refreshIosEntitlement();
        _lastRefresh = DateTime.now();
      } else if (await _store.isAvailable()) {
        await _store.restorePurchases();
        if (IosReleaseConfig.isIOS) await _refreshIosEntitlement();
        _lastRefresh = DateTime.now();
        if (!silent) _message = active ? 'Tu suscripción Premium está activa.' : 'Restauración solicitada a $storeName.';
      } else if (!silent) {
        _message = '$storeName no está disponible.';
      }
    } catch (error) {
      if (!silent) _message = 'No se pudo restaurar: $error';
    } finally {
      if (!silent) {
        _busy = false;
        notifyListeners();
      }
    }
  }

  Future<void> refresh() async {
    await initialize();
    if (!_supportsPurchases) return;
    if (IosReleaseConfig.isIOS) {
      await _refreshIosEntitlement();
    }
    final last = _lastRefresh;
    if (last != null &&
        DateTime.now().difference(last) < const Duration(minutes: 5)) {
      return;
    }
    await _loadProduct();
    await restore(silent: true);
  }

  Future<void> _handlePurchaseUpdates(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      if (purchase.productID != storeProductId) continue;
      switch (purchase.status) {
        case PurchaseStatus.pending:
          _busy = true;
          _message = 'La compra está pendiente en $storeName.';
          notifyListeners();
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          await _verifyAndDeliver(purchase);
        case PurchaseStatus.error:
          _busy = false;
          _message = purchase.error?.message ?? 'La compra no se completó.';
          notifyListeners();
        case PurchaseStatus.canceled:
          _busy = false;
          _message = 'Compra cancelada. No se realizó ningún cargo.';
          notifyListeners();
      }
    }
  }

  Future<void> _verifyAndDeliver(PurchaseDetails purchase) async {
    _busy = true;
    _message = 'Verificando la suscripción de forma segura…';
    notifyListeners();
    try {
      if (IosReleaseConfig.isIOS) {
        await _iosEntitlementCheck;
        final verified = await _refreshIosEntitlement();
        if (!verified) {
          _message = 'No se pudo comprobar la suscripción en App Store. Intenta restaurar.';
          return;
        }
        if (purchase.pendingCompletePurchase && (active || purchase.status == PurchaseStatus.restored)) await _store.completePurchase(purchase);
        _message = active ? 'PausaBox Premium está activo. Todos los anuncios se quitaron.' : 'No hay una suscripción vigente.';
        return;
      }
      final entitlement = await _verifyWithServer(purchase);
      AdFreeAccess.setVerified(
        active: entitlement.active,
        expiresAt: entitlement.expiresAt,
      );
      if (!entitlement.active) {
        throw StateError('La suscripción no está activa o ya venció.');
      }
      if (purchase.pendingCompletePurchase) {
        await _store.completePurchase(purchase);
      }
      _message =
          'PausaBox Premium está activo. Todos los anuncios se quitaron.';
    } catch (error) {
      if (!IosReleaseConfig.isIOS) AdFreeAccess.clear();
      _message = 'No se pudo verificar Premium: $error';
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> _refreshIosEntitlement() {
    return _iosEntitlementCheck ??= _readIosEntitlement().whenComplete(() {
      _iosEntitlementCheck = null;
    });
  }

  Future<bool> _readIosEntitlement() async {
    try {
      final millis = await IosReleaseConfig.channel.invokeMethod<int>('premiumEntitlement', storeProductId).timeout(const Duration(seconds: 12));
      final expiresAt = millis == null ? null : DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true);
      final wasActive = active;
      AdFreeAccess.setVerified(active: expiresAt != null, expiresAt: expiresAt);
      if (wasActive != active) notifyListeners();
      return true;
    } catch (error) {
      debugPrint('StoreKit entitlement: $error');
      return false;
    }
  }

  Future<_VerifiedEntitlement> _verifyWithServer(
    PurchaseDetails purchase,
  ) async {
    if (!verificationConfigured) {
      throw const FormatException(
        'el servidor de verificación no está configurado',
      );
    }
    final response = await http
        .post(
          Uri.parse(_verificationUrl),
          headers: const {'content-type': 'application/json'},
          body: jsonEncode({
            'productId': productId,
            'basePlanId': basePlanId,
            'purchaseId': purchase.purchaseID,
            'transactionDate': purchase.transactionDate,
            'source': purchase.verificationData.source,
            'verificationData':
                purchase.verificationData.serverVerificationData,
          }),
        )
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw StateError('el servidor respondió ${response.statusCode}');
    }
    final payload = jsonDecode(response.body);
    if (payload is! Map<String, dynamic> ||
        payload['productId'] != productId ||
        payload['basePlanId'] != basePlanId) {
      throw const FormatException('respuesta de verificación inválida');
    }
    final expiresAt = DateTime.tryParse(payload['expiresAt'] as String? ?? '');
    final active =
        payload['active'] == true &&
        expiresAt != null &&
        expiresAt.toUtc().isAfter(DateTime.now().toUtc());
    return _VerifiedEntitlement(active, expiresAt?.toUtc());
  }
}

class _VerifiedEntitlement {
  const _VerifiedEntitlement(this.active, this.expiresAt);
  final bool active;
  final DateTime? expiresAt;
}
