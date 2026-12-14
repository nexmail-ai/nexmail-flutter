import Flutter
import NexmailPush
import UIKit
import UserNotifications

/// Passes calls between Dart and the iOS SDK. Flutter calls all of it on the
/// main thread.
public final class NexmailPushPlugin: NSObject, FlutterPlugin, FlutterSceneLifeCycleDelegate {
    private let channel: FlutterMethodChannel
    /// An app can run other engines in the background; only this one's end matters.
    private var listens = false

    private init(channel: FlutterMethodChannel) {
        self.channel = channel
    }

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: "ai.nexmail/push", binaryMessenger: registrar.messenger())
        let plugin = NexmailPushPlugin(channel: channel)
        registrar.addMethodCallDelegate(plugin, channel: channel)
        registrar.addApplicationDelegate(plugin)
        registrar.addSceneDelegate(plugin)
        MainActor.assumeIsolated {
            // Before Dart runs, so the tap that started the app is kept for it.
            Nexmail.attach()
        }
    }

    public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
        MainActor.assumeIsolated { if listens { listen(false) } }
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        MainActor.assumeIsolated { run(call, result) }
    }

    @MainActor
    private func run(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
        let arguments = call.arguments as? [String: Any] ?? [:]
        func text(_ name: String) -> String? { arguments[name] as? String }
        let properties = arguments["properties"] as? [String: Any] ?? [:]
        switch call.method {
        case "initialize":
            Nexmail.onError = { [weak channel] error in
                channel?.invokeMethod("error", arguments: Self.describe(error))
            }
            Nexmail.initialize(appKey: text("appKey") ?? "", clearsBadge: arguments["clearsBadge"] as? Bool ?? true)
        case "login":
            Nexmail.login(userId: text("userId") ?? "", signature: text("signature"), email: text("email"))
        case "logout":
            Nexmail.logout()
        case "identify":
            Nexmail.identify(firstName: text("firstName"), lastName: text("lastName"), properties: properties)
        case "track":
            Nexmail.track(text("name") ?? "", properties: properties, value: arguments["value"] as? Double)
        case "listen":
            listen(call.arguments as? Bool ?? false)
        case "requestPermission":
            Task { result(await Nexmail.requestPermission()) }
            return
        default:
            return result(FlutterMethodNotImplemented)
        }
        result(nil)
    }

    @MainActor
    private func listen(_ on: Bool) {
        listens = on
        guard on else { return Nexmail.onOpened(nil) }
        Nexmail.onOpened { [weak channel] notification in
            let data = try? JSONSerialization.data(withJSONObject: notification.data)
            channel?.invokeMethod("opened", arguments: [
                "messageId": notification.messageId,
                "url": notification.url,
                "data": data.flatMap { String(data: $0, encoding: .utf8) },
            ] as [String: Any?])
        }
    }

    private static func describe(_ error: NexmailError) -> [String: Any?] {
        switch error {
        case .invalidAppKey: return ["code": "invalid_app_key"]
        case .secretKeyInApp: return ["code": "secret_key_in_app"]
        case .invalidUserId: return ["code": "invalid_user_id"]
        case .invalidSignature: return ["code": "invalid_signature"]
        case .invalidProperties: return ["code": "invalid_properties"]
        case .eventRefused(let name, let code): return ["code": "event_refused", "event": name, "reason": code]
        case .refused(let code): return ["code": "refused", "reason": code]
        case .noPushToken: return ["code": "no_push_token"]
        }
    }

    // MARK: From iOS

    public func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        Nexmail.didRegister(deviceToken: deviceToken)
    }

    public func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        MainActor.assumeIsolated { Nexmail.didFailToRegister(error: error) }
    }

    /// With scenes, plugins can start too late for the notification center to give
    /// them the tap that started the app.
    public func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions?
    ) -> Bool {
        guard let tap = connectionOptions?.notificationResponse else { return false }
        return MainActor.assumeIsolated { Nexmail.handle(tap) }
    }
}
