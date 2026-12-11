import UIKit
import UserNotifications

/// X1: ask for notification permission in context (after the first TB invite is
/// sent or accepted, or a move is submitted), with a pre-prompt, instead of at launch.
/// If the user said no, home shows a throttled banner linking to Settings.
@objc final class NotificationPermission: NSObject {
    static let prePromptKey = "notificationPrePromptAskedAt"
    static let deniedBannerKey = "notificationDeniedBannerShownAt"
    static let reaskInterval: TimeInterval = 14 * 24 * 3600
    static let bannerInterval: TimeInterval = 7 * 24 * 3600

    static func shouldShowPrePrompt(status: UNAuthorizationStatus, lastAsked: Date?, now: Date) -> Bool {
        guard status == .notDetermined else { return false }
        guard let lastAsked else { return true }
        return now.timeIntervalSince(lastAsked) >= reaskInterval
    }

    static func shouldShowDeniedBanner(status: UNAuthorizationStatus, lastShown: Date?, now: Date) -> Bool {
        guard status == .denied else { return false }
        guard let lastShown else { return true }
        return now.timeIntervalSince(lastShown) >= bannerInterval
    }

    /// Call after a TB invitation is sent or accepted, or a move is submitted.
    /// Waits briefly so any pop/push transition finishes before presenting.
    @objc static func askInContext() {
        guard !AppDelegate.isRunningUnitTests() else { return }
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                let defaults = UserDefaults.standard
                guard shouldShowPrePrompt(status: settings.authorizationStatus,
                                          lastAsked: defaults.object(forKey: prePromptKey) as? Date,
                                          now: Date()),
                    let host = topPresenter()
                else { return }
                defaults.set(Date(), forKey: prePromptKey)
                let alert = UIAlertController(
                    title: NSLocalizedString("Get notified when it's your move?", comment: ""),
                    message: NSLocalizedString("pente.org can tell you when an opponent moves, invites you or sends you a message. You can change this any time in the Settings app.", comment: ""),
                    preferredStyle: .alert
                )
                alert.addAction(UIAlertAction(title: NSLocalizedString("Not now", comment: ""), style: .cancel))
                alert.addAction(UIAlertAction(title: NSLocalizedString("Notify me", comment: ""), style: .default) { _ in
                    requestSystemPermission()
                })
                host.present(alert, animated: true)
            }
        }
    }

    static func requestSystemPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            guard granted else { return }
            DispatchQueue.main.async { UIApplication.shared.registerForRemoteNotifications() }
        }
    }

    /// Calls back on the main queue with YES when home should show the
    /// "notifications are off" banner now (and records that it was shown).
    @objc static func checkDeniedBanner(_ completion: @escaping (Bool) -> Void) {
        guard !AppDelegate.isRunningUnitTests() else { completion(false); return }
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                let defaults = UserDefaults.standard
                let show = shouldShowDeniedBanner(status: settings.authorizationStatus,
                                                  lastShown: defaults.object(forKey: deniedBannerKey) as? Date,
                                                  now: Date())
                if show { defaults.set(Date(), forKey: deniedBannerKey) }
                completion(show)
            }
        }
    }

    private static func topPresenter() -> UIViewController? {
        var top: UIViewController? = AppDelegate.rootNavigationController()
        while let presented = top?.presentedViewController, !presented.isBeingDismissed {
            top = presented
        }
        return top?.viewIfLoaded?.window == nil ? nil : top
    }
}
