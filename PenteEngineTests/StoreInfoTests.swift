import XCTest
@testable import penteLive

/// Spec 4 GET JSON, 7.1 StoreInfo parsing (missing / null / wrong-typed fields).
final class StoreInfoTests: XCTestCase {
    private let token = "6fa459ea-ee8a-3ca4-894e-db77e160355e"

    private func parse(_ json: String, user: String = "IOSTest") -> StoreInfo? {
        StoreInfo.parse(Data(json.utf8), username: user)
    }

    func testFullServerBody() throws {
        let info = try XCTUnwrap(parse(#"{"appAccountToken":"\#(token)","subscribedUntil":1791000000000,"hasActiveAppleSubscription":true,"vacationAllowed":false,"vacationDaysLeft":7,"products":["1YRNOADSORLIMITS","month_pass","vacation_10","vacation_30","vacation_60"]}"#))
        XCTAssertEqual(info.username, "iostest")
        XCTAssertEqual(info.appAccountToken, UUID(uuidString: token))
        XCTAssertEqual(info.subscribedUntil, Date(timeIntervalSince1970: 1_791_000_000))
        XCTAssertTrue(info.hasActiveAppleSubscription)
        XCTAssertEqual(info.vacationDaysLeft, 7)
        XCTAssertEqual(info.products, ["1YRNOADSORLIMITS", "month_pass", "vacation_10", "vacation_30", "vacation_60"])
    }

    func testNullAndMissingFieldsFallBack() throws {
        let info = try XCTUnwrap(parse(#"{"appAccountToken":"\#(token)","subscribedUntil":null,"products":null}"#))
        XCTAssertNil(info.subscribedUntil)
        XCTAssertFalse(info.hasActiveAppleSubscription)
        XCTAssertEqual(info.vacationDaysLeft, 0)
        XCTAssertEqual(info.products, [])
    }

    func testWrongTypedFieldsFallBack() throws {
        let info = try XCTUnwrap(parse(#"{"appAccountToken":"\#(token)","subscribedUntil":"1791000000000","hasActiveAppleSubscription":"true","vacationDaysLeft":"7","products":["month_pass",3,null,{"id":"x"},true]}"#))
        XCTAssertNil(info.subscribedUntil)
        XCTAssertFalse(info.hasActiveAppleSubscription)
        XCTAssertEqual(info.vacationDaysLeft, 0)
        XCTAssertEqual(info.products, ["month_pass"])
    }

    func testBooleansAreNotNumbersAndNumbersAreNotBooleans() throws {
        let info = try XCTUnwrap(parse(#"{"appAccountToken":"\#(token)","subscribedUntil":true,"hasActiveAppleSubscription":1,"vacationDaysLeft":false}"#))
        XCTAssertNil(info.subscribedUntil)
        XCTAssertFalse(info.hasActiveAppleSubscription)
        XCTAssertEqual(info.vacationDaysLeft, 0)
    }

    func testNegativeAndHugeVacationDaysAreClamped() {
        XCTAssertEqual(parse(#"{"appAccountToken":"\#(token)","vacationDaysLeft":-3}"#)?.vacationDaysLeft, 0)
        XCTAssertEqual(parse(#"{"appAccountToken":"\#(token)","vacationDaysLeft":1e300}"#)?.vacationDaysLeft, 100_000)
        XCTAssertEqual(parse(#"{"appAccountToken":"\#(token)","vacationDaysLeft":12.9}"#)?.vacationDaysLeft, 12)
    }

    func testNoUsableTokenIsNoInfo() {
        XCTAssertNil(parse("{}"))
        XCTAssertNil(parse(#"{"appAccountToken":null}"#))
        XCTAssertNil(parse(#"{"appAccountToken":"not-a-uuid"}"#))
        XCTAssertNil(parse(#"{"appAccountToken":42}"#))
        XCTAssertNil(parse("[]"))
        XCTAssertNil(parse("<html><body>Please log in</body></html>"))
        XCTAssertNil(parse(""))
    }

    func testVacationAllowedIsIgnored() {
        XCTAssertEqual(parse(#"{"appAccountToken":"\#(token)","vacationAllowed":false,"vacationDaysLeft":5}"#),
                       parse(#"{"appAccountToken":"\#(token)","vacationAllowed":true,"vacationDaysLeft":5}"#))
    }

    func testASubscriptionIsRead() throws {
        let info = try XCTUnwrap(parse(#"{"appAccountToken":"\#(token)","hasActiveAppleSubscription":true,"products":["1YRNOADSORLIMITS","tier2_yearly"],"tiers":["1YRNOADSORLIMITS","tier2_yearly"],"subscription":{"productId":"tier2_yearly","rank":2,"expires":1798000000000,"state":"active","willRenew":true,"renewsAs":"1YRNOADSORLIMITS"},"otherStore":"google_play"}"#))
        XCTAssertEqual(info.plan, .subscription(StoreSubscription(productID: "tier2_yearly", rank: 2, expires: Date(timeIntervalSince1970: 1_798_000_000),
            state: .active, willRenew: true, renewsAs: "1YRNOADSORLIMITS")))
        XCTAssertEqual(info.otherStore, "google_play")
        XCTAssertEqual(info.tiers, ["1YRNOADSORLIMITS", "tier2_yearly"])
    }

    func testAnOlderServerWithoutTheNewFields() throws {
        let info = try XCTUnwrap(parse(#"{"appAccountToken":"\#(token)","products":["month_pass","1YRNOADSORLIMITS"]}"#))
        XCTAssertEqual(info.plan, .noPlan)
        XCTAssertNil(info.otherStore)
        XCTAssertEqual(info.tiers, ["1YRNOADSORLIMITS"])
    }

    func testAnUnreadableSubscriptionIsNotNoSubscription() {
        for body in [#""subscription":"yes""#, #""subscription":{}"#, #""subscription":{"productId":"tier2_yearly"}"#,
                     #""subscription":{"productId":"","rank":1,"expires":1798000000000}"#, #""subscription":{"productId":"tier9","expires":1798000000000}"#,
                     #""subscription":{"productId":"tier2_yearly","expires":true}"#, #""subscription":null,"hasActiveAppleSubscription":true"#,
                     #""hasActiveAppleSubscription":true"#] {
            XCTAssertEqual(parse(#"{"appAccountToken":"\#(token)",\#(body)}"#)?.plan, .unreadable, body)
        }
        XCTAssertEqual(parse(#"{"appAccountToken":"\#(token)","subscription":null}"#)?.plan, .noPlan)
    }

    func testSubscriptionFieldsFallBack() throws {
        func read(_ fields: String) throws -> StoreSubscription {
            let info = parse(#"{"appAccountToken":"\#(token)","subscription":{"productId":"tier2_yearly","expires":1798000000000,\#(fields)}}"#)
            guard case .subscription(let subscription)? = info?.plan else { throw NSError(domain: "unreadable: \(fields)", code: 1) }
            return subscription
        }
        XCTAssertEqual(try read(#""state":"active""#).rank, 2, "the known tier's rank")
        XCTAssertEqual(try read(#""rank":5"#).rank, 5, "the server's rank wins")
        XCTAssertNil(try read(#""willRenew":null"#).willRenew)
        XCTAssertNil(try read(#""willRenew":1"#).willRenew)
        XCTAssertEqual(try read(#""willRenew":false"#).willRenew, false)
        for json in [#""tier2_yearly""#, #""""#, "3", "null"] {
            XCTAssertNil(try read(#""renewsAs":\#(json)"#).renewsAs, json)
        }
        for (json, state) in [(#""payment_problem""#, StoreSubscription.State.paymentProblem), (#""paused""#, .paused), (#""hibernating""#, .unknown), ("null", .unknown)] {
            XCTAssertEqual(try read(#""state":\#(json)"#).state, state)
        }
    }

    func testAnUnknownProductWithARankIsRead() {
        let info = parse(#"{"appAccountToken":"\#(token)","subscription":{"productId":"tier9","rank":9,"expires":1798000000000,"state":"active","willRenew":true}}"#)
        XCTAssertEqual(info?.plan, .subscription(StoreSubscription(productID: "tier9", rank: 9, expires: Date(timeIntervalSince1970: 1_798_000_000),
            state: .active, willRenew: true, renewsAs: nil)))
    }

    func testOtherStoreAndTiersFallBack() throws {
        func read(_ fields: String) throws -> StoreInfo {
            try XCTUnwrap(parse(#"{"appAccountToken":"\#(token)","products":["tier2_yearly","month_pass"],\#(fields)}"#), fields)
        }
        for json in ["null", "3", #""""#] {
            XCTAssertNil(try read(#""otherStore":\#(json)"#).otherStore, json)
        }
        XCTAssertEqual(try read(#""otherStore":"a_later_store""#).otherStore, "a_later_store")
        XCTAssertEqual(try read(#""tiers":["tier2_yearly",3,null,"tier9"]"#).tiers, ["tier2_yearly", "tier9"])
        XCTAssertEqual(try read(#""tiers":[]"#).tiers, [])
        XCTAssertEqual(try read(#""tiers":"tier2_yearly""#).tiers, ["tier2_yearly"])
    }
}

final class StoreTierTests: XCTestCase {
    func testTiersRunFromLowToHigh() {
        XCTAssertEqual(StoreTier.all.map(\.productID), ["1YRNOADSORLIMITS", "tier2_yearly"])
        XCTAssertEqual(StoreTier.all.map(\.rank), [1, 2])
        XCTAssertEqual(StoreTier.all.map(\.title), ["Supporter", "Patron"])
        XCTAssertEqual(StoreTier.patron.benefits, "Everything in Supporter, plus:\n\u{2022} An animated name")
        XCTAssertEqual(StoreTier.supporter.benefits.components(separatedBy: "\n").count, 8)
        XCTAssertEqual(StoreTier.with(productID: "tier2_yearly"), .patron)
        XCTAssertNil(StoreTier.with(productID: "month_pass"))
    }
    func testEveryTierIsQueried() {
        XCTAssertEqual(StoreProducts.all, ["1YRNOADSORLIMITS", "tier2_yearly", "month_pass", "vacation_10", "vacation_30", "vacation_60"])
    }
}
