import XCTest
@testable import penteLive

/// Spec 5.1 session gating, per-username StoreInfo, fresh GET in buy,
/// unverified still posted, serial queue and in-flight set; 5.3 messages on
/// the explicit buy.
@MainActor
final class StoreServiceBuyTests: XCTestCase {
    private let yearly = StoreProducts.yearly

    func testBuyFetchesAFreshTokenAndPurchasesWithIt() async {
        let h = StoreHarness()
        await h.service.loadInfo()
        XCTAssertEqual(h.service.info?.appAccountToken, StoreFixtures.tokenA)
        h.server.infoResults = [.info(StoreFixtures.info(token: StoreFixtures.tokenB))]
        h.source.purchaseOutcome = .transaction(StoreFixtures.transaction(1))
        await h.service.buy(productID: yearly, scene: nil)
        XCTAssertEqual(h.source.purchaseTokens, [StoreFixtures.tokenB])
        XCTAssertEqual(h.source.purchasedProducts, [yearly])
        XCTAssertEqual(h.server.fetches.first, "iostest")
    }

    func testFailedGetStartsNoPurchase() async {
        let h = StoreHarness()
        h.server.defaultInfo = .failed
        await h.service.buy(productID: yearly, scene: nil)
        XCTAssertEqual(h.source.purchasedProducts, [])
        XCTAssertEqual(h.server.posted, [])
        XCTAssertEqual(h.messages.shown, [.couldNotReach])
    }

    func testLostSessionOnTheGetStartsNoPurchaseAndLogsInAgain() async {
        let h = StoreHarness()
        h.server.defaultInfo = .sessionLost
        await h.service.buy(productID: yearly, scene: nil)
        XCTAssertEqual(h.source.purchasedProducts, [])
        XCTAssertEqual(h.host.sessionLostCount, 1)
        XCTAssertEqual(h.messages.shown, [.couldNotReach])
    }

    func testNotLoggedInBuysAndFetchesNothing() async {
        let h = StoreHarness()
        h.host.username = nil
        await h.service.buy(productID: yearly, scene: nil)
        XCTAssertEqual(h.server.fetches, [])
        XCTAssertEqual(h.source.purchasedProducts, [])
        XCTAssertEqual(h.messages.shown, [])
    }

    func testSuccessThanksFinishesRefreshesTheDashboardAndReloadsInfo() async {
        let h = StoreHarness()
        h.source.purchaseOutcome = .transaction(StoreFixtures.transaction(1))
        await h.service.buy(productID: yearly, scene: nil)
        XCTAssertEqual(h.server.posted, ["jws-1"])
        XCTAssertEqual(h.source.finished, [1])
        XCTAssertEqual(h.messages.shown, [.thankYou])
        XCTAssertEqual(h.host.entitlementChanges, 1)
        XCTAssertEqual(h.server.fetches.count, 2, "the buy's fresh GET, then the reload after success")
        XCTAssertFalse(h.service.isBusy)
    }

    func testRenewalAndKnownOnTheBuyAlsoThank() async {
        for reply in [StoreReply.renewal, .known] {
            let h = StoreHarness()
            h.server.defaultReply = reply
            h.source.purchaseOutcome = .transaction(StoreFixtures.transaction(1))
            await h.service.buy(productID: yearly, scene: nil)
            XCTAssertEqual(h.messages.shown, [.thankYou], "\(reply)")
        }
    }

    func testEveryOtherReplyOnTheBuy() async {
        let cases: [(StoreReply, StoreMessage, Bool)] = [
            (.shared, .shared, true),
            (.invalidReceipt, .purchaseFailed, true),
            (.inactive, .inactive, true),
            (.retryLater, .saved, false),
            (.noReply, .saved, false),
        ]
        for (reply, message, finishes) in cases {
            let h = StoreHarness()
            h.server.defaultReply = reply
            h.source.purchaseOutcome = .transaction(StoreFixtures.transaction(1))
            await h.service.buy(productID: yearly, scene: nil)
            XCTAssertEqual(h.messages.shown, [message], "\(reply)")
            XCTAssertEqual(h.source.finished, finishes ? [1] : [], "\(reply)")
            XCTAssertEqual(h.source.unfinishedTransactions.map(\.id), finishes ? [] : [1], "\(reply)")
        }
    }

    func testUnverifiedTransactionIsStillPosted() async {
        let h = StoreHarness()
        h.source.purchaseOutcome = .transaction(StoreFixtures.transaction(1, verified: false))
        await h.service.buy(productID: yearly, scene: nil)
        XCTAssertEqual(h.server.posted, ["jws-1"])
        XCTAssertEqual(h.source.finished, [1])
    }

    func testCancelledPendingAndFailedPurchases() async {
        let cases: [(PurchaseOutcome, [StoreMessage])] = [
            (.cancelled, []),
            (.pending, [.pending]),
            (.failed, [.purchaseFailed]),
        ]
        for (outcome, messages) in cases {
            let h = StoreHarness()
            h.source.purchaseOutcome = outcome
            await h.service.buy(productID: "vacation_10", scene: nil)
            XCTAssertEqual(h.messages.shown, messages, "\(outcome)")
            XCTAssertEqual(h.server.posted, [], "\(outcome)")
        }
    }

    func testSessionLostBeforeThePostLeavesTheTransactionUnfinished() async {
        let h = StoreHarness()
        h.source.purchaseOutcome = .transaction(StoreFixtures.transaction(1))
        h.source.onPurchase = { h.host.username = nil }
        await h.service.buy(productID: yearly, scene: nil)
        XCTAssertEqual(h.server.posted, [])
        XCTAssertEqual(h.source.finished, [])
        XCTAssertEqual(h.source.unfinishedTransactions.map(\.id), [1])
        XCTAssertEqual(h.messages.shown, [.saved])
    }

    func test401OnThePostKeepsItUnfinishedAndLogsInAgain() async {
        let h = StoreHarness()
        h.server.defaultReply = .sessionLost
        h.source.purchaseOutcome = .transaction(StoreFixtures.transaction(1))
        await h.service.buy(productID: yearly, scene: nil)
        XCTAssertEqual(h.source.finished, [])
        XCTAssertEqual(h.host.sessionLostCount, 1)
        XCTAssertEqual(h.messages.shown, [.saved])
        XCTAssertEqual(h.clock.scheduled, [], "a lost session waits for the post-login resync, not the timer")
    }

    func testInfoIsKeyedToTheUsername() async {
        let h = StoreHarness()
        await h.service.loadInfo()
        XCTAssertEqual(h.service.info?.username, "iostest")
        h.host.username = "graviton"
        XCTAssertNil(h.service.info)
        h.host.username = "iostest"
        XCTAssertNotNil(h.service.info)
    }

    func testInfoIsClearedOnLogoutAndOnLogin() async {
        let h = StoreHarness()
        await h.service.loadInfo()
        h.service.sessionDidChange(loggedIn: false)
        XCTAssertNil(h.service.info)
        await h.service.loadInfo()
        XCTAssertNotNil(h.service.info)
        h.service.sessionDidChange(loggedIn: true)
        XCTAssertNil(h.service.info)
    }

    func testAnswerForAPreviousUserIsDropped() async {
        let h = StoreHarness()
        h.server.onFetch = { h.host.username = "graviton" }
        await h.service.loadInfo()
        XCTAssertNil(h.service.info)
        XCTAssertFalse(h.service.infoFailed)
        h.host.username = "iostest"
        XCTAssertNil(h.service.info, "the answer fetched for iostest was dropped, not stored")
    }

    func testBuyDropsAGetAnsweredAfterAnAccountSwitch() async {
        let h = StoreHarness()
        h.source.purchaseOutcome = .transaction(StoreFixtures.transaction(1))
        h.server.onFetch = { h.host.username = "graviton" }
        await h.service.buy(productID: yearly, scene: nil)
        XCTAssertEqual(h.source.purchasedProducts, [])
        XCTAssertEqual(h.server.posted, [])
    }

    func testFailedGetKeepsEarlierInfoOfTheSameUser() async {
        let h = StoreHarness()
        await h.loadBoth()
        h.server.defaultInfo = .failed
        await h.service.loadInfo()
        XCTAssertNotNil(h.service.info)
        XCTAssertTrue(h.service.infoFailed)
        XCTAssertEqual(h.service.screenModel().status, .ready)
    }

    func testFailedGetWithoutInfoIsCouldNotLoad() async {
        let h = StoreHarness()
        h.server.defaultInfo = .failed
        await h.loadBoth()
        XCTAssertEqual(h.service.screenModel().status, .failed)
    }

    func testOnePostAtATime() async {
        let h = StoreHarness()
        h.source.unfinishedTransactions = [StoreFixtures.transaction(1), StoreFixtures.transaction(2)]
        h.server.holdPosts = true
        let resync = Task { await h.service.performResync(explicit: false) }
        await waitFor { h.server.heldCount == 1 }
        XCTAssertEqual(h.server.posted, ["jws-1"])
        h.server.releasePosts()
        await resync.value
        XCTAssertEqual(h.server.posted, ["jws-1", "jws-2"])
        XCTAssertEqual(h.server.maxConcurrentPosts, 1)
    }

    func testABuyJoinsTheResyncPostingTheSameTransaction() async {
        let h = StoreHarness()
        let transaction = StoreFixtures.transaction(1)
        h.source.unfinishedTransactions = [transaction]
        h.server.holdPosts = true
        let resync = Task { await h.service.performResync(explicit: false) }
        await waitFor { h.server.heldCount == 1 }
        h.source.purchaseOutcome = .transaction(transaction)
        let buy = Task { await h.service.buy(productID: self.yearly, scene: nil) }
        await waitFor { h.source.purchasedProducts.count == 1 }
        try? await Task.sleep(nanoseconds: 50_000_000)
        h.server.releasePosts()
        await resync.value
        await buy.value
        XCTAssertEqual(h.server.posted, ["jws-1"])
        XCTAssertEqual(h.source.finished, [1])
        XCTAssertEqual(h.messages.shown, [.thankYou])
    }

    /// A's buy waits behind A's sweep POST; A logs out and B logs in before
    /// it runs. Nothing is posted under B's session, A's purchase stays
    /// unfinished and silent, A's sweep is not marked done; A's next login
    /// posts it.
    func testAQueuedPostIsNotSentUnderTheNextAccount() async {
        let h = StoreHarness()
        let migrated = { h.defaults.stringArray(forKey: StoreService.migratedAccountsKey) ?? [] }
        h.source.unfinishedTransactions = [StoreFixtures.transaction(1)]
        h.server.holdPosts = true
        h.service.sessionDidChange(loggedIn: true) // A's post-login resync with the sweep
        await waitFor { h.server.heldCount == 1 }
        h.source.purchaseOutcome = .transaction(StoreFixtures.transaction(2, product: "vacation_10"))
        let buy = Task { await h.service.buy(productID: "vacation_10", scene: nil) }
        await waitFor { h.source.purchasedProducts.count == 1 }
        try? await Task.sleep(nanoseconds: 50_000_000)

        h.host.username = nil
        h.service.sessionDidChange(loggedIn: false)
        h.host.username = "graviton"
        h.server.releasePosts()
        await buy.value
        await h.service.idle()

        XCTAssertEqual(h.server.posted, ["jws-1"], "nothing posted under B's session")
        XCTAssertEqual(h.source.finished, [1])
        XCTAssertEqual(h.source.unfinishedTransactions.map(\.id), [2], "A's purchase stays unfinished")
        XCTAssertEqual(h.messages.shown, [])
        XCTAssertFalse(migrated().contains("iostest"), "A's sweep is not marked done")
        XCTAssertEqual(h.host.entitlementChanges, 0)
        XCTAssertEqual(h.host.sessionLostCount, 0)

        h.host.username = nil
        h.service.sessionDidChange(loggedIn: false)
        h.host.username = "iostest"
        h.service.sessionDidChange(loggedIn: true)
        await waitFor { h.server.posted.count == 2 }
        await h.service.idle()
        XCTAssertEqual(h.server.posted, ["jws-1", "jws-2"])
        XCTAssertEqual(h.source.finished, [1, 2])
        XCTAssertTrue(migrated().contains("iostest"))
        XCTAssertEqual(h.messages.shown, [], "the post-login resync is silent")
    }

    func testManageSubscriptionsUsesStoreKitThenTheURL() async throws {
        let h = StoreHarness()
        var opened: [URL] = []
        h.service.openURL = { opened.append($0) }
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        await h.service.manageSubscriptions(in: scene)
        XCTAssertEqual(h.source.manageCalls, 1)
        XCTAssertEqual(opened, [], "StoreKit showed the sheet")
        h.source.manageResult = false
        await h.service.manageSubscriptions(in: scene)
        XCTAssertEqual(h.source.manageCalls, 2)
        XCTAssertEqual(opened, [StoreService.manageSubscriptionsURL], "fallback after StoreKit failed")
        await h.service.manageSubscriptions(in: nil)
        XCTAssertEqual(h.source.manageCalls, 2, "no scene: straight to the URL")
        XCTAssertEqual(opened.count, 2)
        XCTAssertEqual(StoreService.manageSubscriptionsURL.absoluteString,
                       "https://buy.itunes.apple.com/WebObjects/MZFinance.woa/wa/manageSubscriptions")
    }

    // MARK: - Moving between tiers

    private let end = StoreFixtures.fixedNow.addingTimeInterval(200 * 86_400)

    private func info(_ tier: StoreTier, renewsAs: String? = nil) -> StoreInfoResult {
        .info(StoreFixtures.info(subscribedUntil: end, hasActive: true, plan: .subscription(StoreSubscription(
            productID: tier.productID, rank: tier.rank, expires: end, state: .active, willRenew: true, renewsAs: renewsAs))))
    }

    func testMovingUpBuysPatronAndThanks() async {
        let h = StoreHarness()
        h.server.defaultInfo = info(.supporter)
        await h.service.loadInfo()
        h.source.entitlements = [StoreFixtures.transaction(1)]
        h.source.purchaseOutcome = .transaction(StoreFixtures.transaction(2, product: "tier2_yearly"))
        await h.service.buy(productID: "tier2_yearly", scene: nil)
        XCTAssertEqual(h.source.purchasedProducts, ["tier2_yearly"])
        XCTAssertEqual(h.source.purchaseTokens, [StoreFixtures.tokenA])
        XCTAssertEqual(h.server.posted, ["jws-2"])
        XCTAssertEqual(h.messages.shown, [.thankYou])
    }

    /// StoreKit hands back the running Patron transaction for a move down to Supporter.
    private func moveDown(_ reply: StoreReply) async -> StoreHarness {
        let h = StoreHarness()
        h.server.infoResults = [info(.patron), info(.patron, renewsAs: yearly)]   // buy's GET, then the reload
        h.server.defaultReply = reply
        h.source.entitlements = [StoreFixtures.transaction(1, product: "tier2_yearly")]
        h.source.purchaseOutcome = .transaction(StoreFixtures.transaction(1, product: "tier2_yearly"))
        await h.service.buy(productID: yearly, scene: nil)
        XCTAssertEqual(h.server.posted, ["jws-1"], "sent to the server first")
        XCTAssertEqual(h.server.fetches.count, 2, "reloaded once, answered or not")
        guard case .subscription(let plan)? = h.service.info?.plan else { XCTFail("no plan"); return h }
        XCTAssertEqual(plan.renewsAs, yearly)
        return h
    }

    func testADeferredMoveDownSaysWhenItStarts() async {
        let h = await moveDown(.known)
        XCTAssertEqual(h.source.finished, [1])
        XCTAssertEqual(h.messages.shown, [.startsLater(title: "Supporter", on: end)])
    }

    func testADeferredMoveDownWithoutAnAnswerStillSaysWhen() async {
        for reply in [StoreReply.noReply, .retryLater] {
            let h = await moveDown(reply)
            XCTAssertEqual(h.source.finished, [], "\(reply)")
            XCTAssertEqual(h.messages.shown, [.startsLater(title: "Supporter", on: end)], "\(reply)")
        }
    }

    func testADeferredMoveDownOfAnotherAccountsPlanSaysSo() async {
        let h = await moveDown(.shared)
        XCTAssertEqual(h.messages.shown, [.shared])
    }

    func testADeferredMoveDownIsSilentAfterAnAccountSwitchDuringTheReload() async {
        let h = StoreHarness()
        h.server.defaultInfo = info(.patron)
        h.server.defaultReply = .noReply
        h.server.onFetch = { if h.server.fetches.count == 2 { h.host.username = "graviton" } }
        h.source.entitlements = [StoreFixtures.transaction(1, product: "tier2_yearly")]
        h.source.purchaseOutcome = .transaction(StoreFixtures.transaction(1, product: "tier2_yearly"))
        await h.service.buy(productID: yearly, scene: nil)
        XCTAssertEqual(h.server.posted, ["jws-1"])
        XCTAssertEqual(h.messages.shown, [])
    }

    func testAStaleScreenStartsNoPurchase() async {
        let google = StoreInfoResult.info(StoreFixtures.info(subscribedUntil: end, otherStore: "google_play"))
        for (shown, fresh, product) in [(StoreInfoResult.info(StoreFixtures.info()), google, "tier2_yearly"),
                                        (.info(StoreFixtures.info()), info(.supporter), "tier2_yearly"), (info(.patron), info(.patron, renewsAs: yearly), yearly)] {
            let h = StoreHarness()
            h.server.defaultInfo = shown
            await h.service.loadInfo()
            h.server.defaultInfo = fresh
            await h.service.buy(productID: product, scene: nil)
            XCTAssertEqual(h.source.purchasedProducts, [])
            XCTAssertEqual(h.messages.shown, [.planChanged])
            XCTAssertFalse(h.service.isBusy)
        }
    }

    /// The plan belongs to another Apple Account: Apple would sell a second subscription.
    func testAMoveWithoutThePlanOnThisAppleAccountBuysNothing() async {
        for (current, product) in [(StoreTier.supporter, "tier2_yearly"), (.patron, yearly)] {
            for entitlements in [[], [StoreFixtures.transaction(1, product: product)],
                                 [StoreFixtures.transaction(1, product: current.productID, revoked: true)]] {
                let h = StoreHarness()
                h.server.defaultInfo = info(current)
                h.source.entitlements = entitlements
                await h.service.buy(productID: product, scene: nil)
                XCTAssertEqual(h.source.purchasedProducts, [], product)
                XCTAssertEqual(h.messages.shown, [.notOnThisAppleAccount], product)
                XCTAssertFalse(h.service.isBusy)
            }
        }
        XCTAssertEqual(StoreMessage.notOnThisAppleAccount.text,
                       "This subscription was not found for the Apple Account on this device. Change it on the device where you bought it.")
    }

    func testAMoveStopsAfterAnAccountSwitchDuringTheEntitlementRead() async {
        for entitlements in [[], [StoreFixtures.transaction(1)]] {
            let h = StoreHarness()
            h.server.defaultInfo = info(.supporter)
            h.source.entitlements = entitlements
            h.source.onEntitlements = { h.host.username = "graviton" }
            await h.service.buy(productID: "tier2_yearly", scene: nil)
            XCTAssertEqual(h.source.purchasedProducts, [])
            XCTAssertEqual(h.messages.shown, [])
        }
    }

    /// Apple would take a lower tier as a move down of the plan another pente.org account uses.
    func testSubscribingBelowTheAppleAccountsTierBuysNothing() async {
        let h = StoreHarness()
        h.source.entitlements = [StoreFixtures.transaction(1, product: "tier2_yearly")]
        await h.service.buy(productID: yearly, scene: nil)
        XCTAssertEqual(h.source.purchasedProducts, [])
        XCTAssertEqual(h.messages.shown, [.appleAccountHas(title: "Patron")])
        XCTAssertFalse(h.service.isBusy)
        XCTAssertEqual(StoreMessage.appleAccountHas(title: "Patron").text,
                       "The Apple Account on this device already has Patron. If it is yours, use Restore purchases.")
    }

    func testSubscribingAtOrAboveTheAppleAccountsTierStillBuys() async {
        for (held, product) in [(StoreFixtures.transaction(1), yearly), (StoreFixtures.transaction(1), "tier2_yearly"),
                                (StoreFixtures.transaction(1, product: "tier2_yearly"), "tier2_yearly"),
                                (StoreFixtures.transaction(1, product: "tier2_yearly", revoked: true), yearly)] {
            let h = StoreHarness()
            h.source.entitlements = [held]
            await h.service.buy(productID: product, scene: nil)
            XCTAssertEqual(h.source.purchasedProducts, [product])
            XCTAssertEqual(h.messages.shown, [])
        }
    }

    private func scene() throws -> UIWindowScene {
        try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
    }

    func testManageSendsTheEntitlementThenReloads() async throws {
        let h = StoreHarness()
        h.server.defaultReply = .known
        h.source.entitlements = [StoreFixtures.transaction(1, product: "tier2_yearly")]
        await h.service.manageSubscriptions(in: try scene())
        XCTAssertEqual(h.server.posted, ["jws-1"])
        XCTAssertEqual(h.server.fetches.count, 1, "one reload, after the POST")
        XCTAssertEqual(h.messages.shown, [])
    }

    func testManageReloadsAlsoWithoutAnEntitlementOrAnAnswer() async throws {
        for entitlements in [[], [StoreFixtures.transaction(1)]] {
            let h = StoreHarness()
            h.server.defaultReply = .noReply
            h.source.entitlements = entitlements
            await h.service.manageSubscriptions(in: try scene())
            XCTAssertEqual(h.server.fetches.count, 1)
            XCTAssertEqual(h.messages.shown, [])
        }
    }

    func testManageSendsNothingForAnotherAccount() async throws {
        let h = StoreHarness()
        h.source.entitlements = [StoreFixtures.transaction(1)]
        h.source.onManage = { h.host.username = "graviton" }
        await h.service.manageSubscriptions(in: try scene())
        XCTAssertEqual(h.server.posted, [])
        XCTAssertEqual(h.server.fetches, [])
    }
}
