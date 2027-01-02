import UIKit
import XCTest
@testable import penteLive

private extension UIView {
    func storeFind<T: UIView>(_ identifier: String, as type: T.Type) -> T? {
        if accessibilityIdentifier == identifier, let view = self as? T { return view }
        for subview in subviews {
            if let found = subview.storeFind(identifier, as: type) { return found }
        }
        return nil
    }

    func storeAll<T: UIView>(_ type: T.Type) -> [T] {
        ((self as? T).map { [$0] } ?? []) + subviews.flatMap { $0.storeAll(type) }
    }
}

/// Spec 5.2: every Store state drawn with the spec's copy, the taps, the
/// presentation, Dynamic Type.
@MainActor
final class StoreViewControllerTests: XCTestCase {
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

    private func store(_ model: StoreScreenModel?, _ harness: StoreHarness? = nil) -> StoreViewController {
        let h = harness ?? StoreHarness()
        let store = StoreViewController(service: h.service)
        store.modelOverride = model
        store.loadViewIfNeeded()
        store.render()
        return store
    }

    private func label(_ store: StoreViewController, _ id: String) -> UILabel? {
        store.view.storeFind(id, as: UILabel.self)
    }

    private func button(_ store: StoreViewController, _ id: String) -> UIButton? {
        store.view.storeFind(id, as: UIButton.self)
    }

    /// Not hidden itself and no hidden ancestor up to the Store's view.
    private func shown(_ view: UIView?, in store: StoreViewController) -> Bool {
        var current = view
        while let candidate = current, candidate !== store.view {
            if candidate.isHidden { return false }
            current = candidate.superview
        }
        return view != nil
    }

    private let future = StoreFixtures.fixedNow.addingTimeInterval(30 * 86_400)
    private func plan(_ tier: StoreTier, renewsAs: String? = nil) -> StoreInfo {
        StoreFixtures.info(subscribedUntil: future, hasActive: true, plan: .subscription(StoreSubscription(
            productID: tier.productID, rank: tier.rank, expires: future, state: .active, willRenew: true, renewsAs: renewsAs)))
    }
    private var day: String { DateFormatter.localizedString(from: future, dateStyle: .medium, timeStyle: .none) }

    func testStatusStatesShowOnlyTheirMessage() {
        let cases: [(StoreScreenModel, String)] = [
            (model(info: nil, productsLoaded: false), "Loading…"),
            (model(loggedIn: false), "Log in to buy"),
            (model(info: nil, infoFailed: true), "Could not load your pente.org account. Check your connection and try again."),
            (model(canMakePayments: false), "Purchases are not available on this device."),
            (model(products: []), "Purchases are not available right now. Please try again later."),
        ]
        for (state, text) in cases {
            let s = store(state)
            XCTAssertEqual(label(s, "store.status")?.text, text)
            XCTAssertTrue(shown(label(s, "store.status"), in: s), text)
            XCTAssertFalse(shown(s.view.storeFind("store.tiers", as: UIView.self), in: s), text)
            XCTAssertFalse(shown(label(s, "store.disclosure"), in: s), text)
            XCTAssertFalse(shown(button(s, "store.privacy"), in: s), text)
            XCTAssertFalse(shown(s.view.storeFind("store.month", as: UIView.self), in: s), text)
            XCTAssertFalse(shown(s.view.storeFind("store.vacation", as: UIView.self), in: s), text)
            XCTAssertTrue(shown(button(s, "store.manage"), in: s), "Manage subscription is always visible")
            XCTAssertEqual(button(s, "store.manage")?.isEnabled, true)
        }
    }

    func testRestoreIsHiddenLoggedOutAndWorksWithoutPayments() {
        let loggedOut = store(model(loggedIn: false))
        XCTAssertFalse(shown(button(loggedOut, "store.restore"), in: loggedOut))
        let notAllowed = store(model(canMakePayments: false))
        XCTAssertTrue(shown(button(notAllowed, "store.restore"), in: notAllowed))
        XCTAssertEqual(button(notAllowed, "store.restore")?.isEnabled, true)
        XCTAssertEqual(button(notAllowed, "store.restore")?.configuration?.title, "Restore purchases")
        XCTAssertEqual(button(notAllowed, "store.manage")?.configuration?.title, "Manage subscription")
    }

    func testReadyCardsUseTheSpecCopy() {
        let s = store(model())
        XCTAssertFalse(shown(label(s, "store.status"), in: s))
        XCTAssertFalse(shown(label(s, "store.subscribedUntil"), in: s))
        XCTAssertEqual(label(s, "store.tier.1YRNOADSORLIMITS.title")?.text, "Supporter")
        XCTAssertEqual(label(s, "store.tier.1YRNOADSORLIMITS.price")?.text, "$9.99 / year")
        XCTAssertEqual(label(s, "store.tier.1YRNOADSORLIMITS.benefits")?.text,
                       "\u{2022} Accept public invitations without limits\n\u{2022} Follow as many players as you like\n\u{2022} Request undo in turn-based games\n\u{2022} Keep private notes on your games\n\u{2022} Hide your games from public view\n\u{2022} Alert friends and followers when you want to play live\n\u{2022} Set your name colour and avatar\n\u{2022} Search the game database")
        XCTAssertEqual(label(s, "store.tier.tier2_yearly.title")?.text, "Patron")
        XCTAssertEqual(label(s, "store.tier.tier2_yearly.price")?.text, "$19.99 / year")
        XCTAssertEqual(label(s, "store.tier.tier2_yearly.benefits")?.text,
                       "Everything in Supporter, plus:\n\u{2022} An animated name")
        for id in ["1YRNOADSORLIMITS", "tier2_yearly"] {
            XCTAssertEqual(button(s, "store.tier.\(id).button")?.configuration?.title, "Subscribe")
            XCTAssertEqual(button(s, "store.tier.\(id).button")?.isEnabled, true)
            XCTAssertFalse(shown(label(s, "store.tier.\(id).note"), in: s))
            XCTAssertFalse(shown(label(s, "store.tier.\(id).detail"), in: s))
        }
        XCTAssertEqual(label(s, "store.disclosure")?.text, StoreViewController.disclosureText)
        XCTAssertTrue(shown(label(s, "store.disclosure"), in: s))
        XCTAssertTrue(shown(button(s, "store.privacy"), in: s))
        XCTAssertEqual(button(s, "store.privacy")?.configuration?.title, "Privacy Policy")
        XCTAssertEqual(button(s, "store.eula")?.configuration?.title, "Terms of Use (EULA)")

        XCTAssertEqual(label(s, "store.month.title")?.text, "1 month pass")
        XCTAssertEqual(label(s, "store.month.detail")?.text, "31 days of all Supporter features. Does not renew.")
        XCTAssertEqual(button(s, "store.month.buy")?.configuration?.title, "Buy 1 month: $1.99")
        XCTAssertFalse(shown(label(s, "store.month.note"), in: s))

        XCTAssertEqual(label(s, "store.vacation.title")?.text, "Extra vacation days (no subscription required)")
        XCTAssertEqual(label(s, "store.vacation.daysLeft")?.text, "You have 12 vacation days left")
        XCTAssertEqual(label(s, "store.vacation.note")?.text, "These vacation days do not roll over to 2027.")
        XCTAssertEqual(button(s, "store.vacation.vacation_10")?.configuration?.title, "Extra vacation days (10): $0.99")
        XCTAssertEqual(button(s, "store.vacation.vacation_30")?.configuration?.title, "Extra vacation days (30): $1.99")
        XCTAssertEqual(button(s, "store.vacation.vacation_60")?.configuration?.title, "Extra vacation days (60): $2.99")
        XCTAssertTrue(shown(button(s, "store.restore"), in: s))
    }

    func testOwnedSubscriptionHidesTheMonthPass() {
        let s = store(model(info: plan(.supporter)))
        XCTAssertFalse(shown(label(s, "store.subscribedUntil"), in: s), "the card says the date")
        XCTAssertFalse(shown(s.view.storeFind("store.month", as: UIView.self), in: s))
        XCTAssertTrue(shown(s.view.storeFind("store.vacation", as: UIView.self), in: s), "D4: never gated")
    }

    func testAnUnreadableSubscriptionShowsNoBuyButton() {
        let s = store(model(info: StoreFixtures.info(subscribedUntil: future, hasActive: true)))
        for id in ["1YRNOADSORLIMITS", "tier2_yearly"] {
            XCTAssertFalse(shown(button(s, "store.tier.\(id).button"), in: s))
            XCTAssertEqual(label(s, "store.tier.\(id).note")?.text,
                           "You already have a subscription. Use Manage subscription below.")
            XCTAssertEqual(label(s, "store.tier.\(id).note")?.textColor, .secondaryLabel)
        }
    }

    func testWithoutATierCardTheDisclosureIsHidden() {
        let s = store(model(info: StoreFixtures.info(tiers: [])))
        XCTAssertTrue(shown(s.view.storeFind("store.month", as: UIView.self), in: s))
        XCTAssertFalse(shown(s.view.storeFind("store.tiers", as: UIView.self), in: s))
        XCTAssertFalse(shown(label(s, "store.disclosure"), in: s))
        XCTAssertFalse(shown(button(s, "store.eula"), in: s))
    }

    func testAccessFromElsewhereShowsTheOverlapWarningAndThePassNote() {
        let s = store(model(info: StoreFixtures.info(subscribedUntil: future, hasActive: false)))
        XCTAssertTrue(shown(label(s, "store.tier.1YRNOADSORLIMITS.note"), in: s))
        XCTAssertEqual(label(s, "store.tier.1YRNOADSORLIMITS.note")?.textColor, .systemOrange)
        XCTAssertEqual(label(s, "store.tier.1YRNOADSORLIMITS.note")?.text,
                       "You already have access until the date above. A new subscription starts now and runs alongside your current access; it is not added on after it.")
        XCTAssertEqual(button(s, "store.tier.1YRNOADSORLIMITS.button")?.isEnabled, true)
        XCTAssertTrue(shown(label(s, "store.month.note"), in: s))
        XCTAssertEqual(label(s, "store.month.note")?.text, "Your pass starts when your current access ends.")
        XCTAssertEqual(label(s, "store.subscribedUntil")?.text, StoreViewController.subscribedUntilText(future))
        XCTAssertTrue(shown(label(s, "store.subscribedUntil"), in: s))
    }

    func testBusyDisablesEveryBuyButtonAndRestore() {
        let s = store(model(busy: true))
        XCTAssertEqual(button(s, "store.tier.1YRNOADSORLIMITS.button")?.isEnabled, false)
        XCTAssertEqual(button(s, "store.month.buy")?.isEnabled, false)
        XCTAssertEqual(button(s, "store.vacation.vacation_10")?.isEnabled, false)
        XCTAssertEqual(button(s, "store.restore")?.isEnabled, false)
        XCTAssertEqual(button(s, "store.manage")?.isEnabled, true)
    }

    func testSubscribeTapBuysTheYearlyWithTheFreshToken() async {
        let h = StoreHarness()
        await h.loadBoth()
        let s = store(nil, h)
        XCTAssertEqual(s.renderedModel?.status, .ready)
        button(s, "store.tier.1YRNOADSORLIMITS.button")?.sendActions(for: .touchUpInside)
        await waitFor { h.source.purchasedProducts == [StoreProducts.yearly] }
        XCTAssertEqual(h.source.purchaseTokens, [StoreFixtures.tokenA])
    }

    func testMonthAndVacationTapsBuyThatProduct() async {
        let h = StoreHarness()
        await h.loadBoth()
        let s = store(nil, h)
        button(s, "store.month.buy")?.sendActions(for: .touchUpInside)
        await waitFor { h.source.purchasedProducts == [StoreProducts.monthPass] && !h.service.isBusy }
        button(s, "store.vacation.vacation_30")?.sendActions(for: .touchUpInside)
        await waitFor { h.source.purchasedProducts == [StoreProducts.monthPass, "vacation_30"] }
    }

    func testRestoreTapRestores() async {
        let h = StoreHarness()
        await h.loadBoth()
        let s = store(nil, h)
        button(s, "store.restore")?.sendActions(for: .touchUpInside)
        await waitFor { h.messages.shown == [.noPurchasesToRestore] }
        XCTAssertEqual(h.source.syncCalls, 1)
    }

    func testPrivacyAndEulaLinksPushTheWebPage() {
        let s = store(model())
        let nav = UINavigationController(rootViewController: s)
        button(s, "store.privacy")?.sendActions(for: .touchUpInside)
        XCTAssertTrue(nav.topViewController is PenteWebViewController)
        nav.popToRootViewController(animated: false)
        button(s, "store.eula")?.sendActions(for: .touchUpInside)
        XCTAssertTrue(nav.topViewController is PenteWebViewController)
        XCTAssertEqual(StoreViewController.privacyPolicyAddress, "https://www.pente.org/help/helpWindow.jsp?file=privacyPolicy")
        XCTAssertEqual(StoreViewController.eulaAddress, "https://www.pente.org/help/helpWindow.jsp?file=eula")
    }

    func testIPhonePushesAndIPadPresentsAFormSheet() {
        XCTAssertEqual(StoreViewController.presentation(idiom: .phone, hasNavigationController: true), .push)
        XCTAssertEqual(StoreViewController.presentation(idiom: .pad, hasNavigationController: true), .formSheet)
        XCTAssertEqual(StoreViewController.presentation(idiom: .phone, hasNavigationController: false), .formSheet)
    }

    func testAppearingLoadsInfoAndProducts() async {
        let h = StoreHarness()
        let s = store(nil, h)
        XCTAssertEqual(s.renderedModel?.status, .loading)
        s.beginAppearanceTransition(true, animated: false)
        s.endAppearanceTransition()
        await waitFor { h.server.fetches == ["iostest"] && h.service.productsLoaded }
        await waitFor { s.renderedModel?.status == .ready }
        XCTAssertEqual(s.title, "Store")
    }

    func testASupporterCanMoveUp() {
        let s = store(model(info: plan(.supporter)))
        XCTAssertEqual(label(s, "store.tier.1YRNOADSORLIMITS.note")?.text, "Your plan, renews on \(day)")
        XCTAssertFalse(shown(button(s, "store.tier.1YRNOADSORLIMITS.button"), in: s))
        XCTAssertEqual(button(s, "store.tier.tier2_yearly.button")?.configuration?.title, "Move up to Patron")
        XCTAssertEqual(label(s, "store.tier.tier2_yearly.detail")?.text, "Patron starts now. Apple charges the yearly price and refunds the unused part of Supporter.")
    }

    func testAPatronCanMoveDownAndSeesThePlannedChange() {
        let s = store(model(info: plan(.patron)))
        XCTAssertEqual(button(s, "store.tier.1YRNOADSORLIMITS.button")?.configuration?.title, "Move down at renewal")
        XCTAssertEqual(label(s, "store.tier.1YRNOADSORLIMITS.detail")?.text, "You keep Patron until \(day). Then Supporter starts.")
        s.modelOverride = model(info: plan(.patron, renewsAs: StoreProducts.yearly))
        XCTAssertEqual(label(s, "store.tier.1YRNOADSORLIMITS.note")?.text, "Starts on \(day)")
        XCTAssertEqual(label(s, "store.tier.tier2_yearly.note")?.text, "Your plan until \(day)")
        XCTAssertFalse(shown(button(s, "store.tier.1YRNOADSORLIMITS.button"), in: s))
    }

    func testNoteTexts() {
        for (note, text) in [(StoreScreenModel.TierNote.otherStore("google_play"), "You subscribe through Google Play. Change it there."),
                             (.otherStore("app_store"), "You subscribe through App Store. Change it there."),
                             (.otherStore("paypal"), "You subscribe through another store. Change it there."),
                             (.fixPayment, "Fix the payment in the App Store: use Manage subscription below."),
                             (.useManage, "To change your plan, use Manage subscription below."),
                             (.alreadySubscribed, "You already have a subscription. Use Manage subscription below.")] {
            XCTAssertEqual(StoreViewController.noteText(note), text)
        }
        XCTAssertEqual(StoreViewController.actionDetail(.moveDown(from: nil, keepUntil: future), tier: .supporter),
                       "You keep your current plan until \(day). Then Supporter starts.")
        XCTAssertEqual(StoreViewController.actionDetail(.moveUp(from: nil), tier: .patron),
                       "Patron starts now. Apple charges the yearly price and refunds the unused part of your current plan.")
    }

    /// A change notification between touch down and touch up must not drop the tap.
    func testCardsAreRebuiltOnlyWhenTheyChange() {
        let s = store(model())
        let before = button(s, "store.tier.tier2_yearly.button")
        s.modelOverride = model(busy: true)
        XCTAssertTrue(before === button(s, "store.tier.tier2_yearly.button"))
        XCTAssertEqual(before?.isEnabled, false)
        s.modelOverride = model(info: plan(.supporter))
        XCTAssertFalse(before === button(s, "store.tier.tier2_yearly.button"))
    }

    func testPatronTapBuysPatron() async {
        let h = StoreHarness()
        await h.loadBoth()
        let s = store(nil, h)
        button(s, "store.tier.tier2_yearly.button")?.sendActions(for: .touchUpInside)
        await waitFor { h.source.purchasedProducts == ["tier2_yearly"] }
    }

    func testEveryLabelFollowsDynamicType() {
        let s = store(model(info: StoreFixtures.info(subscribedUntil: future)))
        let labels = s.view.storeAll(UILabel.self).filter { $0.accessibilityIdentifier?.hasPrefix("store.") == true }
        XCTAssertGreaterThanOrEqual(labels.count, 14)
        for label in labels {
            XCTAssertTrue(label.adjustsFontForContentSizeCategory, label.accessibilityIdentifier ?? "")
            XCTAssertEqual(label.numberOfLines, 0, label.accessibilityIdentifier ?? "")
        }
    }

    func testSubscribedUntilUsesTheMediumDate() {
        let date = StoreFixtures.fixedNow
        XCTAssertEqual(StoreViewController.subscribedUntilText(date),
                       "Subscribed until " + DateFormatter.localizedString(from: date, dateStyle: .medium, timeStyle: .none))
    }
}

@MainActor
final class StoreTextsTests: XCTestCase {
    func strings(_ language: String, settings: Bool = false) throws -> Bundle {
        let root = settings ? try XCTUnwrap(Bundle.main.url(forResource: "Settings", withExtension: "bundle")) : Bundle.main.bundleURL
        return try XCTUnwrap(Bundle(url: root.appendingPathComponent("\(language).lproj")))
    }
    func testEveryStoreTextHasChinese() throws {
        let zh = try strings("zh-Hans")
        func chinese(_ key: String) -> String { zh.localizedString(forKey: key, value: "MISSING", table: nil) }
        XCTAssertEqual(chinese("Supporter"), "支持者")
        XCTAssertEqual(chinese("Patron"), "赞助人")
        let statuses: [StoreScreenModel.Status] = [.loading, .loggedOut, .failed, .notAllowed, .unavailable]
        let messages: [StoreMessage] = [.thankYou, .shared, .purchaseFailed, .inactive, .saved, .pending, .couldNotReach,
                                        .noPurchasesToRestore, .upToDate, .restoreFailed, .planChanged, .notOnThisAppleAccount]
        let plain: [String] = statuses.compactMap(\.message) + messages.map(\.text) + [StoreViewController.disclosureText]
        let keys = plain + StoreTier.all.map(\.benefits) + [.useManage, .fixPayment, .overlap, .alreadySubscribed].map(StoreViewController.noteText)
            + [
                "Store",
                "Subscribed until %@",
                "Privacy Policy",
                "Terms of Use (EULA)",
                "1 month pass",
                "Buy 1 month: %@",
                "Your pass starts when your current access ends.",
                "Extra vacation days (no subscription required)",
                "You have %ld vacation days left",
                "Extra vacation days (%ld): %@",
                "These vacation days do not roll over to %ld.",
                "Restore purchases",
                "%@ / year",
                "Subscribe",
                "Move up to %@",
                "Move down at renewal",
                "%1$@ starts now. Apple charges the yearly price and refunds the unused part of %2$@.",
                "You keep %1$@ until %2$@. Then %3$@ starts.",
                "your current plan",
                "Your plan, renews on %@",
                "Your plan until %@",
                "Starts on %@",
                "You subscribe through %@. Change it there.",
                "another store",
                "Manage subscription",
                "%1$@ starts on %2$@.",
                "%@ starts when your current plan ends.",
                "The Apple Account on this device already has %@. If it is yours, use Restore purchases.",
                "31 days of all Supporter features. Does not renew.",
                "Animated names come with Patron. Tap one to see it.",
                "See Patron in the Store",
                "Request undo is a feature available to Supporters only.",
                "Supporter feature",
                "Broadcasting to followers or friends is only available to Supporters",
                "Only Supporters can follow more than 5 players.",
                "Private notes are for Supporters.",
            ]
        for key in keys {
            let text = chinese(key)
            XCTAssertNotEqual(text, "MISSING", key)
            XCTAssertNotEqual(text, key, key)
            // A lost placeholder prints garbage or crashes String(format:).
            for placeholder in ["%@", "%ld", "%1$@", "%2$@", "%3$@"] {
                XCTAssertEqual(text.components(separatedBy: placeholder).count, key.components(separatedBy: placeholder).count, key)
            }
        }
        // The message names the button as the button reads.
        let restore = chinese("The Apple Account on this device already has %@. If it is yours, use Restore purchases.")
        XCTAssertTrue(restore.contains("“\(chinese("Restore purchases"))”"), restore)
        XCTAssertFalse(restore.contains("Restore purchases"), restore)
        // The four long sentences, found by how they end.
        let table = try XCTUnwrap(NSDictionary(contentsOf: zh.bundleURL.appendingPathComponent("Localizable.strings")) as? [String: String])
        for end in ["Notes are a Supporter feature.", "Supporters can accept public invitations without limits.",
                    "This feature is for Supporters only", "in their first two months only."] {
            let text = try XCTUnwrap(table.first { $0.key.hasSuffix(end) }?.value, end)
            XCTAssertTrue(text.contains("支持者"), end)
        }
    }
    func testTheSettingsFooterIsTranslatedUnderItsNewKey() throws {
        let key = "Changing your name color and uploading an avatar are Supporter features"
        let url = try XCTUnwrap(Bundle.main.url(forResource: "MoreSettings", withExtension: "plist", subdirectory: "Settings.bundle"))
        let rows = try XCTUnwrap(NSDictionary(contentsOf: url)?["PreferenceSpecifiers"] as? [[String: Any]])
        XCTAssertTrue(rows.contains { $0["FooterText"] as? String == key })
        for table in ["MoreSettings", "Root"] {
            XCTAssertEqual(try strings("en", settings: true).localizedString(forKey: key, value: "MISSING", table: table), key)
            XCTAssertEqual(try strings("zh-CN", settings: true).localizedString(forKey: key, value: "MISSING", table: table), "更改名称颜色和上传头像是支持者专属功能")
        }
    }
}
