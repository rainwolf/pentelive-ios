import UIKit
import XCTest
@testable import penteLive

/// Spec 7.4: every Store state on this simulator, light and dark, as the app
/// presents it (pushed on iPhone, form sheet on iPad). Writes PNGs to
/// $STORE_SHOTS_DIR (pass TEST_RUNNER_STORE_SHOTS_DIR=<dir> to xcodebuild);
/// skipped without it, so the normal suite writes nothing.
@MainActor
final class StoreScreenshotTests: XCTestCase {
    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func model(info: StoreInfo? = StoreFixtures.info(), loggedIn: Bool = true, infoFailed: Bool = false,
                       productsLoaded: Bool = true, products: [StoreProductInfo] = StoreFixtures.allProducts,
                       canMakePayments: Bool = true, busy: Bool = false) -> StoreScreenModel {
        StoreScreenModel.make(loggedIn: loggedIn, info: info, infoFailed: infoFailed, productsLoaded: productsLoaded,
                              products: products, canMakePayments: canMakePayments, busy: busy,
                              now: StoreFixtures.fixedNow, calendar: utc)
    }

    private var states: [(String, StoreScreenModel)] {
        let future = StoreFixtures.fixedNow.addingTimeInterval(30 * 86_400)
        func plan(_ productID: String, state: StoreSubscription.State = .active, renews: Bool = true,
                  renewsAs: String? = nil) -> StoreScreenModel {
            let subscription = StoreSubscription(
                productID: productID, rank: StoreTier.with(productID: productID)?.rank ?? 0, expires: future,
                state: state, willRenew: renews, renewsAs: renewsAs)
            return model(info: StoreFixtures.info(subscribedUntil: state == .active ? future : nil, hasActive: true,
                                                  plan: .subscription(subscription)))
        }
        return [
            ("1-loading", model(info: nil, productsLoaded: false)),
            ("2-logged-out", model(loggedIn: false)),
            ("3-could-not-load", model(info: nil, infoFailed: true)),
            ("4-not-allowed", model(canMakePayments: false)),
            ("5-unavailable", model(products: [])),
            ("6-nothing", model()),
            ("7-supporter-renews", plan(StoreProducts.yearly)),
            ("8-supporter-ends", plan(StoreProducts.yearly, renews: false)),
            ("9-patron-renews", plan(StoreProducts.patron)),
            ("10-patron-moving-down", plan(StoreProducts.patron, renewsAs: StoreProducts.yearly)),
            ("11-patron-ends", plan(StoreProducts.patron, renews: false)),
            ("12-payment-problem", plan(StoreProducts.yearly, state: .paymentProblem)),
            ("13-other-store", model(info: StoreFixtures.info(subscribedUntil: future, otherStore: "google_play"))),
            ("14-other-paid-time", model(info: StoreFixtures.info(subscribedUntil: future))),
            ("15-busy", model(busy: true)),
        ]
    }

    private static let patronCard = "store.tier.\(StoreProducts.patron)"
    private static let largeTextStates = ["6-nothing", "7-supporter-renews", "9-patron-renews"]

    func testEveryStoreStateInLightAndDark() throws {
        guard let directory = ProcessInfo.processInfo.environment["STORE_SHOTS_DIR"] else {
            throw XCTSkip("Set TEST_RUNNER_STORE_SHOTS_DIR to write the Store screenshots")
        }
        try FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
        let device = UIDevice.current.userInterfaceIdiom == .pad ? "ipad" : "iphone"
        var written = 0
        for style in [UIUserInterfaceStyle.light, .dark] {
            let suffix = style == .dark ? "dark" : "light"
            for (name, state) in states {
                for largeText in Self.largeTextStates.contains(name) ? [false, true] : [false] {
                    let file = "\(device)-\(name)\(largeText ? "-large-text" : "")-\(suffix)"
                    try write(try shoot(state, style: style, largeText: largeText), file, directory)
                    written += 1
                    guard !state.tierCards.isEmpty else { continue }
                    try write(try shoot(state, style: style, largeText: largeText, scrolledTo: Self.patronCard),
                              file + "-patron", directory)
                    written += 1
                }
            }
        }
        XCTAssertEqual(written, 62)
    }

    func testNameEffectWithoutPatron() throws {
        guard let directory = ProcessInfo.processInfo.environment["STORE_SHOTS_DIR"] else {
            throw XCTSkip("Set TEST_RUNNER_STORE_SHOTS_DIR to write the Store screenshots")
        }
        try FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
        let device = UIDevice.current.userInterfaceIdiom == .pad ? "ipad" : "iphone"
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let player = PentePlayer()
        player.playerName = "iostest"
        player.canChooseNameEffect = false
        for style in [UIUserInterfaceStyle.light, .dark] {
            let window = UIWindow(windowScene: scene)
            window.overrideUserInterfaceStyle = style
            let root = UINavigationController(rootViewController: UIViewController())
            window.rootViewController = root
            window.makeKeyAndVisible()
            root.pushViewController(NameEffectViewController(player: player), animated: false)
            // The effects play once when the rows appear: let them end.
            RunLoop.main.run(until: Date().addingTimeInterval(3))
            try write(snapshot(window), "\(device)-name-effect-\(style == .dark ? "dark" : "light")", directory)
            window.isHidden = true
        }
    }

    private func write(_ image: UIImage, _ name: String, _ directory: String) throws {
        let data = try XCTUnwrap(image.pngData())
        try data.write(to: URL(fileURLWithPath: directory).appendingPathComponent(name + ".png"))
        let attachment = XCTAttachment(image: image)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func snapshot(_ window: UIWindow) -> UIImage {
        window.layoutIfNeeded()
        return UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
    }

    private func view(_ identifier: String, in root: UIView) -> UIView? {
        if root.accessibilityIdentifier == identifier { return root }
        return root.subviews.lazy.compactMap { self.view(identifier, in: $0) }.first
    }

    /// Brings the top of the view to the top of the screen, or as far up as the
    /// content goes.
    private func scroll(_ store: StoreViewController, to identifier: String) throws {
        let target = try XCTUnwrap(view(identifier, in: store.view), identifier)
        let scrollView = try XCTUnwrap(store.view.subviews.compactMap { $0 as? UIScrollView }.first)
        let inset = scrollView.adjustedContentInset
        let top = target.convert(target.bounds, to: scrollView).minY - inset.top - 8
        let lowest = scrollView.contentSize.height + inset.bottom - scrollView.bounds.height
        scrollView.setContentOffset(CGPoint(x: 0, y: max(-inset.top, min(top, lowest))), animated: false)
    }

    private func shoot(_ state: StoreScreenModel, style: UIUserInterfaceStyle, largeText: Bool,
                       scrolledTo identifier: String? = nil) throws -> UIImage {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.overrideUserInterfaceStyle = style
        if largeText, #available(iOS 17.0, *) {
            window.traitOverrides.preferredContentSizeCategory = .accessibilityExtraLarge
        }
        let harness = StoreHarness()
        let store = StoreViewController(service: harness.service)
        store.modelOverride = state
        let games = UIViewController()
        games.view.backgroundColor = .systemBackground
        games.title = "home"
        let root = UINavigationController(rootViewController: games)
        window.rootViewController = root
        window.makeKeyAndVisible()

        if UIDevice.current.userInterfaceIdiom == .pad {
            store.navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .done, target: nil, action: nil)
            let sheet = UINavigationController(rootViewController: store)
            sheet.modalPresentationStyle = .formSheet
            let presented = expectation(description: "form sheet presented")
            root.present(sheet, animated: false) { presented.fulfill() }
            wait(for: [presented], timeout: 5)
        } else {
            root.pushViewController(store, animated: false)
        }
        RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        window.layoutIfNeeded()
        if let identifier {
            try scroll(store, to: identifier)
            RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        }
        let image = snapshot(window)
        root.dismiss(animated: false)
        window.isHidden = true
        return image
    }
}
