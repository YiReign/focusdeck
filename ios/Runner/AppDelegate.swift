import AudioToolbox
import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let stages = ["focus", "rest"]

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(
      name: "focusdeck/timer", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return result(FlutterMethodNotImplemented) }
      let center = UNUserNotificationCenter.current()
      switch call.method {
      case "requestPermission":
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in
          DispatchQueue.main.async { result(nil) }
        }
        return
      case "cancel":
        center.removePendingNotificationRequests(withIdentifiers: self.stages)
      case "schedule":
        center.removePendingNotificationRequests(withIdentifiers: self.stages)
        if let args = call.arguments as? [String: Any] {
          for stage in self.stages {
            guard let end = args[stage] as? NSNumber,
              let message = args[stage + "Message"] as? String else { continue }
            let delay = end.doubleValue / 1000 - Date().timeIntervalSince1970
            guard delay > 0 else { continue }
            let content = UNMutableNotificationContent()
            content.title = "FocusDeck"
            content.body = message
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
            center.add(UNNotificationRequest(identifier: stage, content: content, trigger: trigger))
          }
        }
      case "elapsed":
        // iOS suppresses local notification presentation in the foreground.
        // System feedback also works when notifications were declined.
        if UIApplication.shared.applicationState == .active {
          AudioServicesPlaySystemSound(1007)
          AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
        }
      default:
        return result(FlutterMethodNotImplemented)
      }
      result(nil)
    }
  }
}
