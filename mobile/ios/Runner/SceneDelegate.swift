import AppTrackingTransparency
import Flutter
import UIKit
import UserNotifications

class SceneDelegate: FlutterSceneDelegate {
  private var didRequestTracking = false

  override func sceneDidBecomeActive(_ scene: UIScene) {
    super.sceneDidBecomeActive(scene)
    // Azzera automaticamente il pallino numerico (badge) sull'icona della Home iPhone all'apertura dell'app
    if #available(iOS 16.0, *) {
      UNUserNotificationCenter.current().setBadgeCount(0) { _ in }
    } else {
      UIApplication.shared.applicationIconBadgeNumber = 0
    }
    guard !didRequestTracking else { return }
    didRequestTracking = true
    if #available(iOS 14.5, *) {
      DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
        ATTrackingManager.requestTrackingAuthorization { _ in }
      }
    }
  }
}
