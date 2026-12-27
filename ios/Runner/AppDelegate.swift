import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    describePhone(to: engineBridge.applicationRegistrar.messenger())
  }

  /// Tells the game how strong this phone is, so that it can choose a graphics quality.
  private func describePhone(to messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "badminton/phone", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "power" else { return result(FlutterMethodNotImplemented) }
      let bytesPerMb: UInt64 = 1024 * 1024
      result(["memoryMb": Int(ProcessInfo.processInfo.physicalMemory / bytesPerMb)])
    }
  }
}
