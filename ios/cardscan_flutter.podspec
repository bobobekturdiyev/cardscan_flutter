#
# To learn more about a Podspec see http://guides.cocoapods.org/syntax/podspec.html.
# Run `pod lib lint cardscan_flutter.podspec` to validate before publishing.
#
Pod::Spec.new do |s|
  s.name             = 'cardscan_flutter'
  s.version          = '0.0.1'
  s.summary          = 'A new Flutter plugin project.'
  s.description      = <<-DESC
A new Flutter plugin project.
                       DESC
  s.homepage         = 'http://example.com'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Your Company' => 'email@example.com' }
  s.source           = { :path => '.' }
  # Include .mlmodel in source_files so Xcode compiles it and generates Swift classes
  # Xcode will automatically bundle the compiled .mlmodelc file
  s.source_files = 'Classes/**/*.swift', 'CardScan/Classes/**/*.swift', 'CardScan/CardScan.h', 'CardScan/Classes/**/*.mlmodel'
  s.public_header_files = 'CardScan/CardScan.h'
  # Include all resources - storyboard, assets, strings, etc.
  # Note: .mlmodel files are NOT in resources to avoid duplicate tasks - they're in source_files above
  s.resources = 'CardScan/Resources/**/*'
  s.preserve_paths = 'CardScan/Classes/**/*.mlmodel', 'CardScan/Resources/**/*'
  s.dependency 'Flutter'
  s.platform = :ios, '11.2'
  s.frameworks = 'CoreML', 'AVFoundation', 'UIKit'

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 
    'DEFINES_MODULE' => 'YES', 
    'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386',
    'SWIFT_VERSION' => '5.0'
  }
  s.swift_version = '5.0'

  # If your plugin requires a privacy manifest, for example if it uses any
  # required reason APIs, update the PrivacyInfo.xcprivacy file to describe your
  # plugin's privacy impact, and then uncomment this line. For more information,
  # see https://developer.apple.com/documentation/bundleresources/privacy_manifest_files
  # s.resource_bundles = {'cardscan_flutter_privacy' => ['Resources/PrivacyInfo.xcprivacy']}
end
