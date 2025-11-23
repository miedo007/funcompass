import Flutter
import UIKit
import WidgetKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {

    let controller = window?.rootViewController as! FlutterViewController
    let widgetChannel = FlutterMethodChannel(name: "com.thescript.funcompass/widget",
                                              binaryMessenger: controller.binaryMessenger)

    widgetChannel.setMethodCallHandler { [weak self] (call, result) in
      if call.method == "updateWidget" {
        if let args = call.arguments as? [String: Any] {
          self?.updateWidgetData(args: args)
          result(true)
        } else {
          result(FlutterError(code: "INVALID_ARGS", message: "Invalid arguments", details: nil))
        }
      } else {
        result(FlutterMethodNotImplemented)
      }
    }

    GeneratedPluginRegistrant.register(with: self)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  private func updateWidgetData(args: [String: Any]) {
    let defaults = UserDefaults(suiteName: "group.com.thescript.funcompass")

    if let heading = args["heading"] as? Double {
      defaults?.set(heading, forKey: "compass_heading")
    }
    if let direction = args["direction"] as? String {
      defaults?.set(direction, forKey: "compass_direction")
    }
    if let skinId = args["skinId"] as? String {
      defaults?.set(skinId, forKey: "compass_skin_id")
    }
    if let bgRed = args["bgRed"] as? Double {
      defaults?.set(bgRed, forKey: "skin_bg_red")
    }
    if let bgGreen = args["bgGreen"] as? Double {
      defaults?.set(bgGreen, forKey: "skin_bg_green")
    }
    if let bgBlue = args["bgBlue"] as? Double {
      defaults?.set(bgBlue, forKey: "skin_bg_blue")
    }
    if let letterRed = args["letterRed"] as? Double {
      defaults?.set(letterRed, forKey: "skin_letter_red")
    }
    if let letterGreen = args["letterGreen"] as? Double {
      defaults?.set(letterGreen, forKey: "skin_letter_green")
    }
    if let letterBlue = args["letterBlue"] as? Double {
      defaults?.set(letterBlue, forKey: "skin_letter_blue")
    }
    if let ringRed = args["ringRed"] as? Double {
      defaults?.set(ringRed, forKey: "skin_ring_red")
    }
    if let ringGreen = args["ringGreen"] as? Double {
      defaults?.set(ringGreen, forKey: "skin_ring_green")
    }
    if let ringBlue = args["ringBlue"] as? Double {
      defaults?.set(ringBlue, forKey: "skin_ring_blue")
    }
    if let isPremium = args["isPremium"] as? Bool {
      defaults?.set(isPremium, forKey: "is_premium")
    }

    defaults?.synchronize()

    // Reload widget timelines
    if #available(iOS 14.0, *) {
      WidgetCenter.shared.reloadAllTimelines()
    }
  }
}
