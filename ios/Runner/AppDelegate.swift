import Flutter
import UIKit
import GoogleMaps

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if let rawKey = Bundle.main.object(forInfoDictionaryKey: "GMSApiKey") as? String {
      let apiKey = rawKey.trimmingCharacters(in: .whitespacesAndNewlines)
      if !apiKey.isEmpty {
        GMSServices.provideAPIKey(apiKey)
      } else {
        print("[BeepGo Driver] GMSApiKey is empty; set GOOGLE_MAPS_IOS_KEY in ios/Flutter/Secrets.xcconfig.")
      }
    } else {
      print("[BeepGo Driver] GMSApiKey missing from Info.plist; set GOOGLE_MAPS_IOS_KEY in ios/Flutter/Secrets.xcconfig.")
    }
    GeneratedPluginRegistrant.register(with: self)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
