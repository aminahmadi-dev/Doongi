import Flutter
import StoreKit
import UIKit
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
    let channel = FlutterMethodChannel(
      name: "app.doongi/billing",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    if #available(iOS 15.0, *) {
      let billing = StoreKitBilling()
      channel.setMethodCallHandler { call, result in
        Task { @MainActor in await billing.handle(call.method, result: result) }
      }
    } else {
      channel.setMethodCallHandler { _, result in result(["status": "unavailable"]) }
    }
  }
}

@available(iOS 15.0, *)
@MainActor
private final class StoreKitBilling {
  private let productID = "doongi_plus"
  private var busy = false

  func handle(_ method: String, result: FlutterResult) async {
    guard ["offer", "purchase", "restore"].contains(method) else {
      result(FlutterMethodNotImplemented)
      return
    }
    guard !busy else {
      result(["status": "unavailable"])
      return
    }
    busy = true
    defer { busy = false }
    do {
      if method == "restore" { try await AppStore.sync() }
      if await hasEntitlement() {
        result(["status": "active"])
        return
      }
      guard let product = try await Product.products(for: [productID]).first,
            product.type == .nonConsumable else {
        result(["status": "unavailable"])
        return
      }
      guard method == "purchase" else {
        result(["status": "free", "price": product.displayPrice])
        return
      }
      switch try await product.purchase() {
      case .success(.verified(let transaction)) where valid(transaction):
        await transaction.finish()
        result(["status": "active"])
      case .userCancelled:
        result(["status": "free", "price": product.displayPrice])
      case .pending:
        result(["status": "pending"])
      default:
        result(["status": "unavailable"])
      }
    } catch {
      result(["status": "unavailable"])
    }
  }

  private func hasEntitlement() async -> Bool {
    for await record in Transaction.currentEntitlements {
      if case .verified(let transaction) = record, valid(transaction) {
        await transaction.finish()
        return true
      }
    }
    return false
  }

  private func valid(_ transaction: Transaction) -> Bool {
    transaction.productID == productID && transaction.productType == .nonConsumable &&
      transaction.revocationDate == nil
  }
}

