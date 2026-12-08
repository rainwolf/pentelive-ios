@testable import penteLive
import UserNotifications
import XCTest

final class NotificationPermissionTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    func testPrePromptOnlyWhenNotDetermined() {
        XCTAssertTrue(NotificationPermission.shouldShowPrePrompt(status: .notDetermined, lastAsked: nil, now: now))
        XCTAssertFalse(NotificationPermission.shouldShowPrePrompt(status: .authorized, lastAsked: nil, now: now))
        XCTAssertFalse(NotificationPermission.shouldShowPrePrompt(status: .denied, lastAsked: nil, now: now))
        XCTAssertFalse(NotificationPermission.shouldShowPrePrompt(status: .provisional, lastAsked: nil, now: now))
    }

    func testPrePromptWaitsAfterNotNow() {
        let oneDayAgo = now.addingTimeInterval(-24 * 3600)
        let fifteenDaysAgo = now.addingTimeInterval(-15 * 24 * 3600)
        XCTAssertFalse(NotificationPermission.shouldShowPrePrompt(status: .notDetermined, lastAsked: oneDayAgo, now: now))
        XCTAssertTrue(NotificationPermission.shouldShowPrePrompt(status: .notDetermined, lastAsked: fifteenDaysAgo, now: now))
    }

    func testDeniedBannerOnlyWhenDeniedAndThrottled() {
        XCTAssertTrue(NotificationPermission.shouldShowDeniedBanner(status: .denied, lastShown: nil, now: now))
        XCTAssertFalse(NotificationPermission.shouldShowDeniedBanner(status: .authorized, lastShown: nil, now: now))
        XCTAssertFalse(NotificationPermission.shouldShowDeniedBanner(status: .notDetermined, lastShown: nil, now: now))
        XCTAssertFalse(NotificationPermission.shouldShowDeniedBanner(status: .denied, lastShown: now.addingTimeInterval(-3600), now: now))
        XCTAssertTrue(NotificationPermission.shouldShowDeniedBanner(status: .denied, lastShown: now.addingTimeInterval(-8 * 24 * 3600), now: now))
    }
}
