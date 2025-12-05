import Flutter
import UIKit

public class CardscanFlutterPlugin: NSObject, FlutterPlugin {
  private var result: FlutterResult?
  private var scanDelegate: ScanDelegateImpl?
  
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
    
    // Configure CSBundle to use the bundle containing CardScan resources
    // This must be done before creating ScanViewController
    if CSBundle.cardScanBundle == nil {
      // In Flutter plugins, resources from podspec s.resources are copied to Bundle.main
      // However, sometimes they might be in the framework bundle
      // Try multiple locations to find the storyboard
      
      var foundBundle: Bundle? = nil
      
      // 1. Try main bundle first (most common for Flutter plugins with s.resources)
      if Bundle.main.path(forResource: "CardScan", ofType: "storyboard") != nil {
        foundBundle = Bundle.main
        print("CardScan: Found storyboard in Bundle.main")
      }
      // 2. Try plugin bundle (framework bundle)
      else if let pluginBundle = Bundle(identifier: "com.getbouncer.CardScan") {
        if pluginBundle.path(forResource: "CardScan", ofType: "storyboard") != nil {
          foundBundle = pluginBundle
          print("CardScan: Found storyboard in CardScan framework bundle")
        }
      }
      // 3. Try bundle containing CSBundle class
      else {
        let classBundle = Bundle(for: CSBundle.self)
        if classBundle.path(forResource: "CardScan", ofType: "storyboard") != nil {
          foundBundle = classBundle
          print("CardScan: Found storyboard in CSBundle class bundle")
        } else {
          // Last resort: use class bundle anyway
          foundBundle = classBundle
          print("CardScan: Using CSBundle class bundle as fallback")
        }
      }
      
      CSBundle.cardScanBundle = foundBundle ?? Bundle.main
      
      // Verify the bundle was set correctly
      if let bundle = CSBundle.cardScanBundle, bundle.path(forResource: "CardScan", ofType: "storyboard") == nil {
        print("CardScan WARNING: Storyboard not found in configured bundle: \(bundle.bundlePath)")
      }
    }
    
    // Use ScanViewController with custom UI (like the example)
    // Check if CardScan is supported
    guard ScanViewController.isCompatible() else {
      result(FlutterError(
        code: "NOT_SUPPORTED",
        message: "Card scanning is not supported on this device",
        details: nil
      ))
      return
    }
    
    // Create ScanViewController with delegate
    guard let vc = ScanViewController.createViewController(withDelegate: nil) else {
      result(FlutterError(
        code: "INIT_FAILED",
        message: "Failed to create scan view controller. Bundle not found.",
        details: nil
      ))
      return
    }
    
    // Configure modal presentation
    if UIDevice.current.userInterfaceIdiom == .pad {
      vc.modalPresentationStyle = .formSheet
    } else {
      vc.modalPresentationStyle = .fullScreen
    }
    
    // Disable stats/analytics - don't send any data to external servers
    vc.sendScanStats = false
    
    // Customize UI like the example
    vc.allowSkip = enableEnterManually
    vc.stringDataSource = CustomStringsDataSource(contentText: contentText)
    
    // Custom UI properties (matching the example style)
    vc.hideBackButtonImage = true
    vc.backButtonImageToTextDelta = 8.0
    vc.cornerColor = UIColor.systemGreen
    vc.torchButtonImage = ScanViewController.cameraImage()
    vc.torchButtonSize = CGSize(width: 44, height: 44)
    
    // Create and set delegate BEFORE view loads to ensure it's available
    // Store delegate as property to prevent deallocation
    let delegate = ScanDelegateImpl(plugin: self)
    self.scanDelegate = delegate
    vc.scanDelegate = delegate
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
    // Clear delegate reference after scan completes
    self.scanDelegate = nil
  }
}

// Custom strings data source for UI customization
@available(iOS 11.2, *)
private class CustomStringsDataSource: NSObject, FullScanStringsDataSource {
  private let contentText: String?
  
  init(contentText: String?) {
    self.contentText = contentText
  }
  
  func scanCard() -> String {
    return contentText ?? "Scan Card"
  }
  
  func positionCard() -> String {
    return "Position your card in the frame so the card number is visible"
  }
  
  func backButton() -> String {
    return "Back"
  }
  
  func skipButton() -> String {
    return "Enter card manually"
  }
  
  func denyPermissionTitle() -> String {
    return "Need camera access"
  }
  
  func denyPermissionMessage() -> String {
    return "Please enable camera access in your settings to scan your card"
  }
  
  func denyPermissionButton() -> String {
    return "OK"
  }
}

// ScanDelegate implementation (matching the example)
@available(iOS 11.2, *)
private class ScanDelegateImpl: NSObject, ScanDelegate {
  weak var plugin: CardscanFlutterPlugin?
  var scanViewController: ScanViewController?
  
  init(plugin: CardscanFlutterPlugin) {
    self.plugin = plugin
  }
  
  func userDidCancel(_ scanViewController: ScanViewController) {
    print("userDidCancel called - dismissing scanner")
    scanViewController.dismiss(animated: true) {
      print("Scanner dismissed - returning cancelled result")
      self.plugin?.handleScanResult(nil)
    }
  }
  
  func userDidScanCard(_ scanViewController: ScanViewController, creditCard: CreditCard) {
    // Ensure we have a valid number
    let pan = creditCard.number.trimmingCharacters(in: .whitespacesAndNewlines)
    
    scanViewController.dismiss(animated: true) {
      // Return result to Flutter with only PAN (matching Android implementation)
      // Format: Map<String, Any> with "pan" key
      let resultData: [String: Any] = [
        "pan": pan
      ]
      print("Returning PAN to Flutter: \(pan)")
      self.plugin?.handleScanResult(resultData)
    }
  }
  
  func userDidSkip(_ scanViewController: ScanViewController) {
    print("userDidSkip called - dismissing scanner")
    scanViewController.dismiss(animated: true) {
      print("Scanner dismissed - returning cancelled result")
      self.plugin?.handleScanResult(nil)
    }
  }
  
  @objc func userDidScanQrCode(_ scanViewController: ScanViewController, payload: String) {
    // QR code scanning not used in this implementation
    print("QR code scanned: \(payload)")
  }
}
