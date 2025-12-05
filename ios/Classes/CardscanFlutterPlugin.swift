import Flutter
import UIKit

public class CardscanFlutterPlugin: NSObject, FlutterPlugin {
  private var result: FlutterResult?
  
  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "uz.programmer.cardscan_flutter", binaryMessenger: registrar.messenger())
    let instance = CardscanFlutterPlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "showCardScanner":
      if #available(iOS 11.2, *) {
        showCardScanner(call: call, result: result)
      } else {
        result(FlutterError(
          code: "NOT_SUPPORTED",
          message: "Card scanning requires iOS 11.2 or later",
          details: nil
        ))
      }
    case "getPlatformVersion":
      result("iOS " + UIDevice.current.systemVersion)
    default:
      result(FlutterMethodNotImplemented)
    }
  }
  
  @available(iOS 11.2, *)
  private func showCardScanner(call: FlutterMethodCall, result: @escaping FlutterResult) {
    // Store the result for later use
    self.result = result
    
    // Get arguments
    let args = call.arguments as? [String: Any]
    let enableEnterManually = args?["enableEnterManually"] as? Bool ?? true
    let logoPath = args?["logoPath"] as? String
    let contentText = args?["contentText"] as? String
    
    // Get the root view controller
    var viewController: UIViewController?
    
    if #available(iOS 13.0, *) {
      // For iOS 13+, use scene-based approach
      if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
         let window = windowScene.windows.first {
        viewController = window.rootViewController
      }
    } else {
      // For iOS 12 and below
      viewController = UIApplication.shared.delegate?.window??.rootViewController
    }
    
    guard let rootViewController = viewController else {
      result(FlutterError(
        code: "NO_ROOT_VIEW_CONTROLLER",
        message: "Could not find root view controller",
        details: nil
      ))
      return
    }
    
    // Find the topmost presented view controller
    var topViewController = rootViewController
    while let presented = topViewController.presentedViewController {
      topViewController = presented
    }
    
    // Use SimpleScanViewController - it's programmatic (no storyboard needed) and was working before
    // Check if CardScan is supported
    guard SimpleScanViewController.isCompatible() else {
      result(FlutterError(
        code: "NOT_SUPPORTED",
        message: "Card scanning is not supported on this device",
        details: nil
      ))
      return
    }
    
    // Create and configure the scan view controller
    let vc = SimpleScanViewController.createViewController()
    
    // Disable stats/analytics - don't send any data to external servers
    vc.sendScanStats = false
    
    let delegate = ScanDelegateImpl(plugin: self)
    vc.delegate = delegate
    
    // Store reference
    delegate.scanViewController = vc
    
    // Present the view controller
    DispatchQueue.main.async {
      topViewController.present(vc, animated: true)
    }
  }
  
  func handleScanResult(_ result: [String: Any]?) {
    if let result = result {
      self.result?(result)
    } else {
      self.result?(FlutterError(
        code: "USER_CANCELLED",
        message: "User cancelled the scan",
        details: nil
      ))
    }
    self.result = nil
  }
}

@available(iOS 11.2, *)
private class ScanDelegateImpl: NSObject, SimpleScanDelegate {
  weak var plugin: CardscanFlutterPlugin?
  var scanViewController: SimpleScanViewController?
  
  init(plugin: CardscanFlutterPlugin) {
    self.plugin = plugin
  }
  
  func userDidCancelSimple(_ scanViewController: SimpleScanViewController) {
    scanViewController.dismiss(animated: true) {
      self.plugin?.handleScanResult(nil)
    }
  }
  
  func userDidScanCardSimple(_ scanViewController: SimpleScanViewController, creditCard: CreditCard) {
    scanViewController.dismiss(animated: true) {
      // Return result to Flutter with only PAN (matching Android implementation)
      let resultData: [String: Any] = [
        "pan": creditCard.number
      ]
      self.plugin?.handleScanResult(resultData)
    }
  }
}
