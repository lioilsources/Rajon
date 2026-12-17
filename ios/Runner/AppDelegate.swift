import Flutter
import GameController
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
    observeGameControllers()
  }

  /// Game controllers (Prompts/07-PLAN-gamepad.md §3): Menu and Options always reach the app
  /// (pause and map). Home and Capture are never touched: they belong to the system and the
  /// controller maker's app.
  private func observeGameControllers() {
    NotificationCenter.default.addObserver(
      forName: .GCControllerDidConnect, object: nil, queue: .main
    ) { note in
      if let controller = note.object as? GCController {
        AppDelegate.receiveMenuButtons(controller)
      }
    }
    // Controllers connected before launch send no notification.
    for controller in GCController.controllers() {
      AppDelegate.receiveMenuButtons(controller)
    }
  }

  private static func receiveMenuButtons(_ controller: GCController) {
    guard #available(iOS 14.0, *), let pad = controller.extendedGamepad else { return }
    pad.buttonMenu.preferredSystemGestureState = .alwaysReceive
    pad.buttonOptions?.preferredSystemGestureState = .alwaysReceive
  }
}
