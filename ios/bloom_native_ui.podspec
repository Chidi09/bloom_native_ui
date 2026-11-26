Pod::Spec.new do |s|
  s.name             = 'bloom_native_ui'
  s.version          = '0.1.0'
  s.summary          = 'Open-source native SwiftUI (Liquid Glass) views for Flutter and Bloom.'
  s.homepage         = 'https://github.com/Chidi09/Bloom'
  s.license          = { :type => 'MIT', :file => '../LICENSE' }
  s.author           = { 'Bloom' => 'https://github.com/Chidi09/Bloom' }
  s.source           = { :path => '.' }
  s.source_files     = 'bloom_native_ui/Sources/bloom_native_ui/**/*.swift'
  s.resource_bundles = { 'bloom_native_ui_privacy' => ['bloom_native_ui/Sources/bloom_native_ui/PrivacyInfo.xcprivacy'] }
  s.dependency 'Flutter'
  s.platform         = :ios, '15.0'
  s.swift_version    = '5.0'
  s.weak_frameworks  = 'TipKit', 'Translation', 'ImagePlayground', 'RealityKit'
  s.frameworks       = 'SwiftUI', 'UIKit', 'WebKit', 'MapKit', 'AVKit', 'Photos', 'PhotosUI', 'UniformTypeIdentifiers', 'QuickLook', 'AVFoundation', 'Charts', 'ActivityKit', 'UserNotifications', 'WidgetKit', 'HealthKit', 'HealthKitUI', 'AppIntents', 'PDFKit', 'PencilKit', 'VisionKit', 'AuthenticationServices', 'StoreKit', 'PassKit', 'Contacts', 'ContactsUI', 'EventKit', 'EventKitUI', 'MessageUI', 'SafariServices', 'CoreLocation', 'LocalAuthentication', 'MediaPlayer', 'ReplayKit'
end
