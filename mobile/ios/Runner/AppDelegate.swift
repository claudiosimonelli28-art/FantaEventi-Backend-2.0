import AVFoundation
import Flutter
import UIKit
import UniformTypeIdentifiers

private final class SoundPickerCoordinator: NSObject, UIDocumentPickerDelegate {
  let channelId: String
  let flutterResult: FlutterResult
  var onCleanup: (() -> Void)?

  init(channelId: String, flutterResult: @escaping FlutterResult) {
    self.channelId = channelId
    self.flutterResult = flutterResult
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    flutterResult(nil)
    onCleanup?()
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    guard let srcURL = urls.first else {
      flutterResult(nil)
      onCleanup?()
      return
    }

    let originalName = srcURL.lastPathComponent
    let chId = self.channelId

    DispatchQueue.global(qos: .userInitiated).async { [weak self] in
      let didAccess = srcURL.startAccessingSecurityScopedResource()
      defer {
        if didAccess {
          srcURL.stopAccessingSecurityScopedResource()
        }
      }

      do {
        guard let libDir = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first else {
          throw NSError(domain: "FantaSound", code: 1, userInfo: [NSLocalizedDescriptionKey: "Directory Library non disponibile"])
        }
        let soundsDir = libDir.appendingPathComponent("Sounds", isDirectory: true)
        try FileManager.default.createDirectory(at: soundsDir, withIntermediateDirectories: true)

        let safeCh = chId.replacingOccurrences(of: "[^a-zA-Z0-9_]", with: "_", options: .regularExpression)
        let prefix = "custom_\(safeCh)_"
        if let existingFiles = try? FileManager.default.contentsOfDirectory(at: soundsDir, includingPropertiesForKeys: nil) {
          for fileURL in existingFiles where fileURL.lastPathComponent.hasPrefix(prefix) {
            try? FileManager.default.removeItem(at: fileURL)
          }
        }

        let inputFile = try AVAudioFile(forReading: srcURL)
        let procFormat = inputFile.processingFormat
        let maxFrames = AVAudioFrameCount(min(Double(inputFile.length), procFormat.sampleRate * 29.0))
        guard maxFrames > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: procFormat, frameCapacity: maxFrames) else {
          throw NSError(domain: "FantaSound", code: 2, userInfo: [NSLocalizedDescriptionKey: "File audio vuoto o non supportato"])
        }
        try inputFile.read(into: buffer, frameCount: maxFrames)

        let ts = Int(Date().timeIntervalSince1970)
        let outFileName = "\(prefix)\(ts).caf"
        let destURL = soundsDir.appendingPathComponent(outFileName)

        let outSettings: [String: Any] = [
          AVFormatIDKey: kAudioFormatLinearPCM,
          AVSampleRateKey: procFormat.sampleRate,
          AVNumberOfChannelsKey: procFormat.channelCount,
          AVLinearPCMBitDepthKey: 16,
          AVLinearPCMIsBigEndianKey: false,
          AVLinearPCMIsFloatKey: false,
          AVLinearPCMIsNonInterleaved: false,
        ]

        let outFile = try AVAudioFile(
          forWriting: destURL,
          settings: outSettings,
          commonFormat: procFormat.commonFormat,
          interleaved: procFormat.isInterleaved
        )
        try outFile.write(from: buffer)

        DispatchQueue.main.async {
          self?.flutterResult([
            "fileName": outFileName,
            "displayName": originalName,
          ])
          self?.onCleanup?()
        }
      } catch {
        DispatchQueue.main.async {
          self?.flutterResult(
            FlutterError(code: "AUDIO_CONVERT_ERROR", message: error.localizedDescription, details: nil)
          )
          self?.onCleanup?()
        }
      }
    }
  }
}

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var activeSoundPicker: SoundPickerCoordinator?
  private var lastApnsTokenData: Data?
  private var lastApnsError: String?

  private func applyApnsTokenToFirebase(_ tokenData: Data) {
    #if DEBUG
      Messaging.messaging().setAPNSToken(tokenData, type: .sandbox)
    #else
      Messaging.messaging().setAPNSToken(tokenData, type: .prod)
    #endif
  }

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if FirebaseApp.app() == nil {
      FirebaseApp.configure()
    }
    // Obbligatorio su Flutter 3.41+ con ciclo di vita UIScene per agganciare il centro notifiche prima del termine del lancio
    FLTFirebaseMessagingPlugin.configureNotificationCenterDelegate()
    application.registerForRemoteNotifications()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func application(
    _ application: UIApplication,
    didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
  ) {
    lastApnsTokenData = deviceToken
    lastApnsError = nil
    applyApnsTokenToFirebase(deviceToken)
    super.application(application, didRegisterForRemoteNotificationsWithDeviceToken: deviceToken)
  }

  override func application(
    _ application: UIApplication,
    didFailToRegisterForRemoteNotificationsWithError error: Error
  ) {
    lastApnsError = error.localizedDescription
    super.application(application, didFailToRegisterForRemoteNotificationsWithError: error)
  }

  override func application(
    _ application: UIApplication,
    didReceiveRemoteNotification userInfo: [AnyHashable: Any],
    fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
  ) {
    Messaging.messaging().appDidReceiveMessage(userInfo)
    super.application(
      application,
      didReceiveRemoteNotification: userInfo,
      fetchCompletionHandler: completionHandler
    )
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let tokenData = lastApnsTokenData {
      applyApnsTokenToFirebase(tokenData)
    }

    let settingsChannel = FlutterMethodChannel(
      name: "com.fantaeventi.mobile/settings",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )

    settingsChannel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "registerAPNs":
        DispatchQueue.main.async {
          if let existing = self?.lastApnsTokenData {
            self?.applyApnsTokenToFirebase(existing)
          }
          UIApplication.shared.registerForRemoteNotifications()
          result(true)
        }

      case "getPushDiagnostics":
        let hasApns = self?.lastApnsTokenData != nil
        let errStr = self?.lastApnsError ?? ""
        result([
          "hasApnsToken": hasApns,
          "apnsError": errStr,
        ])

      case "openNotificationSettings":
        DispatchQueue.main.async {
          let urlStr: String
          if #available(iOS 16.0, *) {
            urlStr = UIApplication.openNotificationSettingsURLString
          } else {
            urlStr = UIApplication.openSettingsURLString
          }
          if let url = URL(string: urlStr) {
            UIApplication.shared.open(url, options: [:]) { ok in
              result(ok)
            }
          } else {
            result(false)
          }
        }

      case "pickCustomNotificationSound":
        let args = call.arguments as? [String: Any]
        let channelId = (args?["channelId"] as? String) ?? "fantaeventi_channel"
        DispatchQueue.main.async {
          guard let presenter = self?.topViewController() else {
            result(FlutterError(code: "NO_VIEW_CONTROLLER", message: "Schermata non disponibile", details: nil))
            return
          }
          let coordinator = SoundPickerCoordinator(channelId: channelId, flutterResult: result)
          coordinator.onCleanup = { [weak self] in
            self?.activeSoundPicker = nil
          }
          self?.activeSoundPicker = coordinator

          let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.audio], asCopy: true)
          picker.delegate = coordinator
          picker.allowsMultipleSelection = false
          presenter.present(picker, animated: true)
        }

      case "resetCustomNotificationSound":
        let args = call.arguments as? [String: Any]
        let channelId = (args?["channelId"] as? String) ?? "fantaeventi_channel"
        let safeCh = channelId.replacingOccurrences(of: "[^a-zA-Z0-9_]", with: "_", options: .regularExpression)
        let prefix = "custom_\(safeCh)_"
        if let libDir = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first {
          let soundsDir = libDir.appendingPathComponent("Sounds", isDirectory: true)
          if let files = try? FileManager.default.contentsOfDirectory(at: soundsDir, includingPropertiesForKeys: nil) {
            for f in files where f.lastPathComponent.hasPrefix(prefix) {
              try? FileManager.default.removeItem(at: f)
            }
          }
        }
        result(true)

      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func topViewController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let activeScene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first
    guard let root = activeScene?.windows.first(where: { $0.isKeyWindow })?.rootViewController
      ?? activeScene?.windows.first?.rootViewController else {
      return nil
    }
    var top = root
    while let presented = top.presentedViewController {
      top = presented
    }
    return top
  }
}
