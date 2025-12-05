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
    
    // IMPORTANT: Disable stats/analytics FIRST - before any other configuration
    // This prevents any data from being sent to external servers
    vc.sendScanStats = false
    
    // Configure modal presentation
    if UIDevice.current.userInterfaceIdiom == .pad {
      vc.modalPresentationStyle = .formSheet
    } else {
      vc.modalPresentationStyle = .fullScreen
    }
    
    // OPTIMIZATION: Enable torch/flash for better metallic/embossed card detection
    // Torch creates shadows that make embossed numbers more visible
    // Using moderate level (0.6) - not too bright, but enough to improve contrast
    vc.torchLevel = 0.6
    
    // Customize UI - hide skip button
    vc.allowSkip = false  // Always hide "Enter Card manually" button
    vc.stringDataSource = CustomStringsDataSource(contentText: contentText)
    
    // Custom UI properties
    // Set back button to use arrow icon instead of text
    vc.hideBackButtonImage = false
    var backArrowImage: UIImage?
    
    if #available(iOS 13.0, *) {
      // Use SF Symbol if available (iOS 13+)
      if let systemImage = UIImage(systemName: "chevron.left") {
        backArrowImage = systemImage.withTintColor(.white, renderingMode: .alwaysOriginal)
      }
    }
    
    // Fallback to bundle image if SF Symbol not available
    if backArrowImage == nil {
      backArrowImage = UIImage(named: "back_arrow_white")
    }
    
    if let image = backArrowImage {
      vc.backButtonImage = image
    }
    vc.backButtonColor = UIColor.white
    vc.cornerColor = UIColor.systemGreen
    vc.torchButtonImage = ScanViewController.cameraImage()
    vc.torchButtonSize = CGSize(width: 44, height: 44)
    
    // Create and set delegate BEFORE view loads to ensure it's available
    // Store delegate as property to prevent deallocation
    let delegate = ScanDelegateImpl(plugin: self)
    self.scanDelegate = delegate
    vc.scanDelegate = delegate
    delegate.scanViewController = vc
    
    // Store customization parameters - will customize before view appears
    let uiCustomizer = UICustomizer(scanViewController: vc, logoPath: logoPath, contentText: contentText)
    
    // Present the view controller
    DispatchQueue.main.async {
      topViewController.present(vc, animated: true)
      // Customize UI immediately - if view is loaded, customize now
      // Otherwise it will retry in customizeUI method
      uiCustomizer.customizeUI()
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

// UI Customizer to modify UI without changing core logic
@available(iOS 11.2, *)
private class UICustomizer {
  private weak var scanViewController: ScanViewController?
  private let logoPath: String?
  private let contentText: String?
  private var logoImageView: UIImageView?
  
  init(scanViewController: ScanViewController, logoPath: String?, contentText: String?) {
    self.scanViewController = scanViewController
    self.logoPath = logoPath
    self.contentText = contentText
  }
  
  func customizeUI() {
    guard let vc = scanViewController, vc.isViewLoaded else {
      // Retry after a very short delay if view not loaded yet
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
        self.customizeUI()
      }
      return
    }
    
    // 1. Hide skip button (Enter Card manually) - do this first
    vc.skipButton.isHidden = true
    
    // 2. Hide scan card label and replace with logo if logoPath provided
    if let logoPath = logoPath, !logoPath.isEmpty {
      if let image = loadImage(from: logoPath) {
        // Hide the label immediately
        vc.scanCardLabel.isHidden = true
        
        // Create and add logo image view
        let imageView = UIImageView(image: image)
        imageView.contentMode = .scaleAspectFit
        imageView.translatesAutoresizingMaskIntoConstraints = false
        vc.view.addSubview(imageView)
        
        // Position it where scanCardLabel was, with bottom padding
        NSLayoutConstraint.activate([
          imageView.centerXAnchor.constraint(equalTo: vc.scanCardLabel.centerXAnchor),
          imageView.bottomAnchor.constraint(equalTo: vc.scanCardLabel.bottomAnchor, constant: -16), // 16pt bottom padding
          imageView.widthAnchor.constraint(lessThanOrEqualToConstant: 200),
          imageView.heightAnchor.constraint(lessThanOrEqualToConstant: 60)
        ])
        
        logoImageView = imageView
      } else {
        // Hide scan card label if logo failed to load
        vc.scanCardLabel.isHidden = true
      }
    } else {
      // Hide scan card label if no logo
      vc.scanCardLabel.isHidden = true
    }
    
    // 3. Update position card text with contentText if provided
    if let contentText = contentText, !contentText.isEmpty {
      vc.positionCardLabel.text = contentText
    } else {
      // Hide if no content text provided
      vc.positionCardLabel.isHidden = true
    }
    
    // 4. Back button image is already set in main code, but ensure text is hidden
    vc.backButton.setTitle("", for: .normal)
  }
  
  private func loadImage(from path: String) -> UIImage? {
    // Try loading from file path
    if FileManager.default.fileExists(atPath: path) {
      return UIImage(contentsOfFile: path)
    }
    // Try loading from bundle
    return UIImage(named: path)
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
    // Return empty string if logo will be shown (to prevent flash of text)
    return ""
  }
  
  func positionCard() -> String {
    // Return contentText if provided, otherwise empty (will be set in customizeUI)
    return contentText ?? ""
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
