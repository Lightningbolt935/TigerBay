import AuthenticationServices
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, ASWebAuthenticationPresentationContextProviding {
  private var currentAuthSession: ASWebAuthenticationSession?
  private var authChannel: FlutterMethodChannel?

  /// Bridges UIScene-managed windows (FlutterSceneDelegate) so plugins like
  /// flutter_stripe always resolve a non-nil rootViewController on iOS, iPadOS,
  /// and macOS ("Designed for iPad").
  override var window: UIWindow? {
    get {
      if let existingWindow = super.window {
        return existingWindow
      }
      if #available(iOS 13.0, *) {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        if let keyWindow = scenes.flatMap({ $0.windows }).first(where: { $0.isKeyWindow }) {
          return keyWindow
        }
        if let firstWindow = scenes.flatMap({ $0.windows }).first {
          return firstWindow
        }
      }
      return nil
    }
    set {
      super.window = newValue
    }
  }

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    let controller = window?.rootViewController as? FlutterViewController
    if let messenger = controller?.binaryMessenger {
      setupAuthChannel(messenger: messenger)
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    return super.application(app, open: url, options: options)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let messenger = engineBridge.pluginRegistry.registrar(forPlugin: "TigerBayAuthSession")?.messenger() {
      setupAuthChannel(messenger: messenger)
    }
  }

  private func setupAuthChannel(messenger: FlutterBinaryMessenger) {
    guard authChannel == nil else { return }
    let channel = FlutterMethodChannel(name: "io.tigerbay.app/auth_session", binaryMessenger: messenger)
    channel.setMethodCallHandler({ [weak self] (call: FlutterMethodCall, result: @escaping FlutterResult) -> Void in
      guard let self = self else { return }
      if call.method == "authenticate" {
        guard let args = call.arguments as? [String: Any],
              let urlString = args["url"] as? String,
              let url = URL(string: urlString),
              let scheme = args["callbackUrlScheme"] as? String else {
          result(FlutterError(code: "INVALID_ARGS", message: "Missing url or callbackUrlScheme", details: nil))
          return
        }

        self.currentAuthSession?.cancel()
        let session = ASWebAuthenticationSession(url: url, callbackURLScheme: scheme) { [weak self] callbackURL, error in
          self?.currentAuthSession = nil
          if let error = error {
            let nsError = error as NSError
            if nsError.domain == ASWebAuthenticationSessionErrorDomain &&
               nsError.code == ASWebAuthenticationSessionError.canceledLogin.rawValue {
              result(FlutterError(code: "CANCELED", message: "User canceled authentication", details: nil))
            } else {
              result(FlutterError(code: "AUTH_ERROR", message: error.localizedDescription, details: nil))
            }
            return
          }
          if let callbackURL = callbackURL {
            result(callbackURL.absoluteString)
          } else {
            result(FlutterError(code: "NO_URL", message: "No callback URL received", details: nil))
          }
        }
        session.presentationContextProvider = self
        session.prefersEphemeralWebBrowserSession = false
        self.currentAuthSession = session
        session.start()
      } else if call.method == "cancel" {
        self.currentAuthSession?.cancel()
        self.currentAuthSession = nil
        result(nil)
      } else {
        result(FlutterMethodNotImplemented)
      }
    })
    self.authChannel = channel
  }

  func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
    if let window = self.window {
      return window
    }
    return ASPresentationAnchor()
  }
}