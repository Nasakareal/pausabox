import Flutter
import UIKit
import StoreKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(name: "pausabox/ios", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "premiumEntitlement":
        guard let productId = call.arguments as? String, !productId.isEmpty else {
          result(FlutterError(code: "INVALID_PRODUCT", message: nil, details: nil))
          return
        }
        Task { @MainActor in
          var latest: Date?
          var needsGraceCheck = false
          for await verification in Transaction.currentEntitlements {
            guard case .verified(let transaction) = verification,
                  transaction.productID == productId,
                  transaction.productType == .autoRenewable,
                  transaction.revocationDate == nil,
                  !transaction.isUpgraded,
                  let expiration = transaction.expirationDate else { continue }
            if expiration <= Date() { needsGraceCheck = true }
            if expiration > Date(), latest == nil || expiration > latest! {
              latest = expiration
            }
          }
          if latest == nil, needsGraceCheck, let products = try? await Product.products(for: [productId]),
             let subscription = products.first?.subscription,
             let statuses = try? await subscription.status {
            for status in statuses where status.state == .inGracePeriod {
              guard case .verified(let transaction) = status.transaction,
                    case .verified(let renewal) = status.renewalInfo,
                    transaction.productID == productId,
                    transaction.revocationDate == nil,
                    !transaction.isUpgraded,
                    let expiry = renewal.gracePeriodExpirationDate,
                    expiry > Date() else { continue }
              if latest == nil || expiry > latest! { latest = expiry }
            }
          }
          result(latest.map { Int64($0.timeIntervalSince1970 * 1000) })
        }
      case "openLink":
        guard let raw = call.arguments as? String, let url = URL(string: raw),
              url.scheme == "https", url.host != nil else {
          result(false)
          return
        }
        DispatchQueue.main.async { UIApplication.shared.open(url, options: [:], completionHandler: { result($0) }) }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
