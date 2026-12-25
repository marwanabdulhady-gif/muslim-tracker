import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  // muslimtracker:// links (assistant proposals, and the Shortcuts
  // bank-message automation) arrive here and are handed to Dart on the
  // same channel Android uses for shared text. A link only proposes;
  // the app shows it for confirmation and never writes by itself.
  private var shareChannel: FlutterMethodChannel?
  private var pendingLink: String?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Show prayer / azkar reminders while the app is open (flutter_local_notifications)
    UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate
    GeneratedPluginRegistrant.register(with: self)
    if let controller = window?.rootViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(
        name: "muslim_leader/share", binaryMessenger: controller.binaryMessenger)
      shareChannel = channel
      channel.setMethodCallHandler { [weak self] call, result in
        if call.method == "initialSharedText" {
          result(self?.pendingLink)
          self?.pendingLink = nil
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
    }
    if let url = launchOptions?[.url] as? URL {
      pendingLink = url.absoluteString
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func application(
    _ app: UIApplication, open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    if let channel = shareChannel {
      channel.invokeMethod("sharedText", arguments: url.absoluteString)
    } else {
      pendingLink = url.absoluteString
    }
    return true
  }
}
