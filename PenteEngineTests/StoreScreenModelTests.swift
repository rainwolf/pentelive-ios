import XCTest
@testable import penteLive

/// Spec 5.2 states and card rules, 7.1 Store state selection.
final class StoreScreenModelTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_791_000_000) // 2026-10-03 UTC
    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }
    private let prices = [
        StoreProductInfo(id: "1YRNOADSORLIMITS", displayPrice: "$9.99"),
        StoreProductInfo(id: "tier2_yearly", displayPrice: "$19.99"),
        StoreProductInfo(id: "month_pass", displayPrice: "$1.99"),
        StoreProductInfo(id: "vacation_10", displayPrice: "$0.99"),
        StoreProductInfo(id: "vacation_30", displayPrice: "$1.99"),
        StoreProductInfo(id: "vacation_60", displayPrice: "$2.99"),
    ]

    private func info(until: Date? = nil, owned: Bool = false, days: Int = 12,
                      products: [String] = ["1YRNOADSORLIMITS", "month_pass", "vacation_10", "vacation_30", "vacation_60"],
                      plan: StorePlan? = nil, otherStore: String? = nil,
                      tiers: [String] = ["1YRNOADSORLIMITS", "tier2_yearly"]) -> StoreInfo {
        StoreInfo(username: "iostest", appAccountToken: UUID(), subscribedUntil: until,
                  hasActiveAppleSubscription: owned, vacationDaysLeft: days, products: products,
                  plan: plan ?? (owned ? .unreadable : .noPlan), otherStore: otherStore, tiers: tiers)
    }

    private func make(loggedIn: Bool = true, info: StoreInfo?, infoFailed: Bool = false, productsLoaded: Bool = true,
                      products: [StoreProductInfo]? = nil, canMakePayments: Bool = true, busy: Bool = false,
                      at date: Date? = nil) -> StoreScreenModel {
        StoreScreenModel.make(loggedIn: loggedIn, info: info, infoFailed: infoFailed, productsLoaded: productsLoaded,
                              products: products ?? prices, canMakePayments: canMakePayments, busy: busy,
                              now: date ?? now, calendar: utc)
    }

    func testLoggedOut() {
        let model = make(loggedIn: false, info: nil)
        XCTAssertEqual(model.status, .loggedOut)
        XCTAssertEqual(model.status.message, "Log in to buy")
        XCTAssertEqual(model.tierCards, [])
        XCTAssertFalse(model.buyEnabled)
        XCTAssertFalse(model.restoreEnabled)
    }

    func testNotAllowedOnThisDevice() {
        let model = make(info: info(), canMakePayments: false)
        XCTAssertEqual(model.status, .notAllowed)
        XCTAssertEqual(model.status.message, "Purchases are not available on this device.")
        XCTAssertEqual(model.tierCards, [])
        XCTAssertTrue(model.restoreEnabled)
    }

    func testLoadingUntilBothTheGetAndTheProductQueryFinish() {
        XCTAssertEqual(make(info: nil).status, .loading)
        XCTAssertEqual(make(info: info(), productsLoaded: false).status, .loading)
        XCTAssertEqual(make(info: nil, infoFailed: true, productsLoaded: false).status, .loading)
        XCTAssertEqual(StoreScreenModel.Status.loading.message, "Loading…")
        XCTAssertFalse(make(info: nil).buyEnabled)
    }

    func testFailedOnlyWithoutEarlierInfo() {
        let failed = make(info: nil, infoFailed: true)
        XCTAssertEqual(failed.status, .failed)
        XCTAssertEqual(failed.status.message, "Could not load your pente.org account. Check your connection and try again.")
        XCTAssertEqual(make(info: info(), infoFailed: true).status, .ready)
    }

    func testUnavailableWhenNothingOfferedHasAPrice() {
        let message = "Purchases are not available right now. Please try again later."
        XCTAssertEqual(make(info: info(), products: []).status, .unavailable)
        XCTAssertEqual(make(info: info(products: [], tiers: [])).status, .unavailable)
        XCTAssertEqual(make(info: info(products: ["vacation_99"], tiers: [])).status, .unavailable)
        XCTAssertEqual(make(info: info(), products: []).status.message, message)
    }

    func testOnlyIdsTheGetListsAreOffered() {
        let model = make(info: info(products: ["month_pass", "vacation_30"], tiers: []))
        XCTAssertEqual(model.status, .ready)
        XCTAssertEqual(model.tierCards, [])
        XCTAssertEqual(model.monthPass, StoreScreenModel.MonthPass(price: "$1.99", showStartsLaterNote: false))
        XCTAssertEqual(model.vacation?.options, [StoreScreenModel.VacationOption(productID: "vacation_30", days: 30, price: "$1.99")])
    }

    func testReadyWithoutASubscription() {
        let model = make(info: info())
        XCTAssertEqual(model.status, .ready)
        XCTAssertNil(model.status.message)
        XCTAssertNil(model.subscribedUntil)
        assertCards(model.tierCards, (.subscribe, nil), (.subscribe, nil))
        XCTAssertEqual(model.monthPass, StoreScreenModel.MonthPass(price: "$1.99", showStartsLaterNote: false))
        XCTAssertEqual(model.vacation, StoreScreenModel.Vacation(daysLeft: 12, nextYear: 2027, options: [
            StoreScreenModel.VacationOption(productID: "vacation_10", days: 10, price: "$0.99"),
            StoreScreenModel.VacationOption(productID: "vacation_30", days: 30, price: "$1.99"),
            StoreScreenModel.VacationOption(productID: "vacation_60", days: 60, price: "$2.99"),
        ]))
        XCTAssertTrue(model.buyEnabled)
        XCTAssertTrue(model.restoreEnabled)
    }

    func testOwnedAppleSubscriptionHidesTheMonthPass() {
        let until = now.addingTimeInterval(100 * 86_400)
        let model = make(info: info(until: until, owned: true))
        XCTAssertEqual(model.subscribedUntil, until)
        assertCards(model.tierCards, (nil, .alreadySubscribed), (nil, .alreadySubscribed))
        XCTAssertNil(model.monthPass)
        XCTAssertNotNil(model.vacation)
    }

    func testAccessUntilTheFutureWithoutAnAppleSubscriptionWarnsAboutOverlap() {
        let until = now.addingTimeInterval(20 * 86_400)
        let model = make(info: info(until: until))
        XCTAssertEqual(model.subscribedUntil, until)
        assertCards(model.tierCards, (.subscribe, .overlap), (.subscribe, .overlap))
        XCTAssertEqual(model.monthPass, StoreScreenModel.MonthPass(price: "$1.99", showStartsLaterNote: true))
    }

    /// The server's year ends a day or two after the store's: one plan, one date.
    func testTheHeaderIsHiddenWhenThePlanIsTheOnlyPaidTime() {
        func header(daysAfter days: Double) -> Date? {
            make(info: info(until: end.addingTimeInterval(days * 86_400), plan: plan(.supporter))).subscribedUntil
        }
        XCTAssertNil(header(daysAfter: 0))
        XCTAssertNil(header(daysAfter: 2))
        XCTAssertNil(header(daysAfter: 3))
        XCTAssertEqual(header(daysAfter: 30), end.addingTimeInterval(30 * 86_400), "other paid time reaches further")
        XCTAssertEqual(make(info: info(until: end)).subscribedUntil, end, "no subscription")
    }

    func testPastAccessShowsNoHeaderAndNoNotes() {
        let model = make(info: info(until: now.addingTimeInterval(-86_400)))
        XCTAssertNil(model.subscribedUntil)
        assertCards(model.tierCards, (.subscribe, nil), (.subscribe, nil))
        XCTAssertEqual(model.monthPass?.showStartsLaterNote, false)
    }

    func testBusyDisablesBuyingAndRestoring() {
        let model = make(info: info(), busy: true)
        XCTAssertEqual(model.status, .ready)
        XCTAssertFalse(model.buyEnabled)
        XCTAssertFalse(model.restoreEnabled)
    }

    func testVacationsAreNeverGatedByASubscription() {
        XCTAssertEqual(make(info: info(until: now.addingTimeInterval(86_400), owned: true)).vacation?.options.count, 3)
    }

    func testNextYearOnNewYearsEve() {
        let newYearsEve = Date(timeIntervalSince1970: 1_798_758_000) // 2026-12-31 23:00 UTC
        XCTAssertEqual(make(info: info(), at: newYearsEve).vacation?.nextYear, 2027)
    }

    private typealias Model = StoreScreenModel
    private var end: Date { now.addingTimeInterval(200 * 86_400) }
    private func plan(_ tier: StoreTier, renews: Bool? = true, as next: String? = nil, state: StoreSubscription.State = .active) -> StorePlan {
        .subscription(StoreSubscription(productID: tier.productID, rank: tier.rank, expires: end, state: state, willRenew: renews, renewsAs: next))
    }
    /// Supporter's card, then Patron's.
    private func cards(_ plan: StorePlan, until: Date? = nil, otherStore: String? = nil) -> [Model.TierCard] {
        make(info: info(until: until, plan: plan, otherStore: otherStore)).tierCards
    }
    private func assertCards(_ cards: [Model.TierCard], _ supporter: (Model.TierAction?, Model.TierNote?),
                             _ patron: (Model.TierAction?, Model.TierNote?), line: UInt = #line) {
        XCTAssertEqual(cards, [Model.TierCard(tier: .supporter, price: "$9.99", action: supporter.0, note: supporter.1),
                               Model.TierCard(tier: .patron, price: "$19.99", action: patron.0, note: patron.1)], line: line)
    }

    func testEveryRowOfTheCardTable() {
        let supporterID = StoreTier.supporter.productID
        assertCards(cards(.noPlan), (.subscribe, nil), (.subscribe, nil))
        assertCards(cards(plan(.supporter)), (nil, .renews(end)), (.moveUp(from: .supporter), nil))
        assertCards(cards(plan(.supporter, renews: false)), (nil, .until(end)), (.moveUp(from: .supporter), nil))
        assertCards(cards(plan(.patron)), (.moveDown(from: .patron, keepUntil: end), nil), (nil, .renews(end)))
        assertCards(cards(plan(.patron, as: supporterID)), (nil, .startsOn(end)), (nil, .until(end)))
        assertCards(cards(plan(.patron, renews: false)), (nil, .useManage), (nil, .until(end)))
        for state in [StoreSubscription.State.paymentProblem, .paused] {
            assertCards(cards(plan(.supporter, state: state)), (nil, .fixPayment), (nil, .fixPayment))
        }
        assertCards(cards(.noPlan, until: end, otherStore: "google_play"), (nil, .otherStore("google_play")), (nil, .otherStore("google_play")))
        assertCards(cards(.noPlan, until: end), (.subscribe, .overlap), (.subscribe, .overlap))
    }

    func testAnUnknownRenewalIsNotCalledRenewingAndOffersNoMoveDown() {
        assertCards(cards(plan(.supporter, renews: nil)), (nil, .until(end)), (.moveUp(from: .supporter), nil))
        assertCards(cards(plan(.patron, renews: nil)), (nil, .useManage), (nil, .until(end)))
    }

    func testUnreadableAndUnknownStatesSellNothing() {
        assertCards(cards(.unreadable, until: end), (nil, .alreadySubscribed), (nil, .alreadySubscribed))
        assertCards(cards(plan(.supporter, state: .unknown)), (nil, .useManage), (nil, .useManage))
    }

    func testAPlanHereAndInTheOtherStoreSellsNothing() {
        assertCards(cards(plan(.supporter), otherStore: "google_play"), (nil, .renews(end)), (nil, .otherStore("google_play")))
    }

    func testATierThisVersionDoesNotKnow() {
        let third = StorePlan.subscription(StoreSubscription(productID: "tier3_yearly", rank: 3, expires: end, state: .active, willRenew: true, renewsAs: nil))
        assertCards(cards(third), (.moveDown(from: nil, keepUntil: end), nil), (.moveDown(from: nil, keepUntil: end), nil))
    }

    func testOnlyKnownTiersWithAPriceAreShown() {
        let withoutPatron = prices.filter { $0.id != "tier2_yearly" }
        XCTAssertEqual(make(info: info(), products: withoutPatron).tierCards.map(\.tier), [.supporter])
        XCTAssertEqual(make(info: info(tiers: ["1YRNOADSORLIMITS", "tier2_yearly", "tier3_yearly"])).tierCards.map(\.tier), [.supporter, .patron])
        XCTAssertEqual(make(info: info(tiers: ["1YRNOADSORLIMITS"])).tierCards.map(\.tier), [.supporter])
    }

    func testTheMonthPassIsOnlyForPlayersWithoutASubscription() {
        XCTAssertNotNil(make(info: info(until: end)).monthPass)
        XCTAssertNil(make(info: info(plan: plan(.patron, renews: false))).monthPass)
        XCTAssertNil(make(info: info(plan: plan(.supporter, state: .paymentProblem))).monthPass)
        XCTAssertNil(make(info: info(until: end, otherStore: "google_play")).monthPass)
        XCTAssertEqual(make(info: info(plan: plan(.patron))).vacation?.options.count, 3)
    }

    func testARenewalAsAnotherTierThatIsOffOrUnknown() {
        let supporterID = StoreTier.supporter.productID
        assertCards(cards(plan(.patron, renews: false, as: supporterID)), (nil, .useManage), (nil, .until(end)))
        assertCards(cards(plan(.patron, renews: nil, as: supporterID)), (nil, .startsOn(end)), (nil, .until(end)))
    }

    func testAnUnknownTierOfTheSameRankIsLeftToManage() {
        let other = StorePlan.subscription(StoreSubscription(productID: "tier1_monthly", rank: 1, expires: end, state: .active, willRenew: true, renewsAs: nil))
        assertCards(cards(other), (nil, .useManage), (.moveUp(from: nil), nil))
    }

    func testPastAccessIsNoOverlap() {
        assertCards(cards(.noPlan, until: now.addingTimeInterval(-86_400)), (.subscribe, nil), (.subscribe, nil))
    }

    func testTheCardsKeepTheServersOrder() {
        XCTAssertEqual(make(info: info(tiers: ["tier2_yearly", "1YRNOADSORLIMITS"])).tierCards.map(\.tier), [.patron, .supporter])
    }
}
