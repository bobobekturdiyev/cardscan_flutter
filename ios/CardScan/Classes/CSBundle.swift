//
//  CardScan.swift
//  CardScan
//
//  Created by Jaime Park on 1/29/20.
//

import Foundation

@available(*, deprecated, message: "Replaced by stripe card scan. See https://github.com/stripe/stripe-ios/tree/master/StripeCardScan")
public class CSBundle {
    // If you change the bundle name make sure to set these before
    // initializing the library
    public static var bundleIdentifier = "com.getbouncer.CardScan"
    public static var cardScanBundle: Bundle?
    public static var namedBundle = "CardScan"
    public static var namedBundleExtension = "bundle"
    
    // Public for testing
    public static func bundle() -> Bundle? {
        if cardScanBundle != nil {
            return cardScanBundle
        }
        
        if let bundle = Bundle(identifier: bundleIdentifier) {
            return bundle
        }
        
        // as a fall back try getting a named bundle for cases when we deploy as source
        if let bundleUrl = Bundle(for: CSBundle.self).url(forResource: namedBundle, withExtension: namedBundleExtension),
           let bundle = Bundle(url: bundleUrl) {
            return bundle
        }
        
        // For CocoaPods: resources are placed in the main bundle
        // Check main bundle first (where CocoaPods resources end up)
        // Check for model file or storyboard to confirm resources are there
        if Bundle.main.url(forResource: "SSDOcr", withExtension: "mlmodel") != nil ||
           Bundle.main.url(forResource: "SSDOcr", withExtension: "mlmodelc") != nil ||
           Bundle.main.url(forResource: "CardScan", withExtension: "storyboard") != nil {
            return Bundle.main
        }
        
        // Fallback: check pod bundle
        let podBundle = Bundle(for: CSBundle.self)
        if podBundle.url(forResource: "SSDOcr", withExtension: "mlmodel") != nil ||
           podBundle.url(forResource: "SSDOcr", withExtension: "mlmodelc") != nil {
            return podBundle
        }
        
        // Last resort: return main bundle (CocoaPods resources should be here)
        return Bundle.main
    }
    
    static func compiledModel(forResource: String, withExtension: String) -> URL? {
        guard let bundle = bundle() else {
            print("CSBundle.bundle() returned nil")
            return nil
        }
        
        // Debug: print bundle path
        if let bundlePath = bundle.resourcePath {
            print("Looking for model in bundle: \(bundlePath)")
            if let contents = try? FileManager.default.contentsOfDirectory(atPath: bundlePath) {
                let modelFiles = contents.filter { $0.contains("mlmodel") }
                print("Found .mlmodel files in bundle: \(modelFiles)")
            }
        }
        
        // First try compiled model (.mlmodelc)
        if let modelcUrl = bundle.url(forResource: forResource, withExtension: withExtension) {
            print("Found compiled model: \(modelcUrl)")
            return modelcUrl
        }
        
        // Fallback to source model (.mlmodel) - CoreML can compile at runtime
        if let modelUrl = bundle.url(forResource: forResource, withExtension: "mlmodel") {
            print("Found source model: \(modelUrl)")
            return modelUrl
        }
        
        print("Could not find model \"\(forResource).\(withExtension)\" or \"\(forResource).mlmodel\" in bundle: \(bundle)")
        return nil
    }
}
