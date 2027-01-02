import Foundation

/// The account's App Store subscription, as the server sees it.
struct StoreSubscription: Equatable {
    enum State: Equatable { case active, paymentProblem, paused, unknown }

    let productID: String
    let rank: Int
    let expires: Date
    let state: State
    /// nil: unknown.
    let willRenew: Bool?
    /// nil when it renews as `productID`.
    let renewsAs: String?
}

enum StorePlan: Equatable {
    case noPlan
    case subscription(StoreSubscription)
    /// The server says there is one, but the app cannot read it: sell nothing.
    case unreadable
}

/// The GET /gameServer/appStorePurchase JSON of one pente.org account
/// (spec 4). `vacationAllowed` is ignored (D4); prices never come from here.
struct StoreInfo: Equatable {
    /// Lowercased pente.org username this info belongs to. Info for another
    /// username is never used (spec 5.1).
    let username: String
    let appAccountToken: UUID
    let subscribedUntil: Date?
    let hasActiveAppleSubscription: Bool
    let vacationDaysLeft: Int
    let products: [String]
    let plan: StorePlan
    /// The store of a subscription bought elsewhere, as sent: "google_play",
    /// "app_store", or a later store.
    let otherStore: String?
    /// Product ids of the tiers on sale, low to high.
    let tiers: [String]

    /// nil when the body is not a JSON object or has no valid
    /// `appAccountToken`: a purchase cannot be bound without one. Every other
    /// field falls back when missing, null or of the wrong type; a subscription
    /// that cannot be read becomes `.unreadable`, never `.noPlan`.
    static func parse(_ data: Data, username: String) -> StoreInfo? {
        guard let object = try? JSONSerialization.jsonObject(with: data),
              let json = object as? [String: Any],
              let tokenString = json["appAccountToken"] as? String,
              let token = UUID(uuidString: tokenString) else { return nil }
        let until = number(json["subscribedUntil"]).map { Date(timeIntervalSince1970: $0 / 1000) }
        let days = number(json["vacationDaysLeft"]).map { Int(min(max($0, 0), 100_000)) } ?? 0
        let products = (json["products"] as? [Any])?.compactMap { $0 as? String } ?? []
        let hasActive = bool(json["hasActiveAppleSubscription"]) ?? false
        // An older server sends no `tiers`: take the known ones it sells.
        let tiers = (json["tiers"] as? [Any])?.compactMap { $0 as? String }
            ?? products.filter { StoreTier.with(productID: $0) != nil }
        return StoreInfo(username: username.lowercased(),
                         appAccountToken: token,
                         subscribedUntil: until,
                         hasActiveAppleSubscription: hasActive,
                         vacationDaysLeft: days,
                         products: products,
                         plan: plan(json["subscription"], hasActive: hasActive),
                         otherStore: text(json["otherStore"]),
                         tiers: tiers)
    }

    private static func plan(_ value: Any?, hasActive: Bool) -> StorePlan {
        guard let value, !(value is NSNull) else { return hasActive ? .unreadable : .noPlan }
        guard let json = value as? [String: Any],
              let productID = text(json["productId"]),
              let expires = number(json["expires"]), expires > 0,
              let rank = number(json["rank"]).map({ Int(min(max($0, 0), 100_000)) })
              ?? StoreTier.with(productID: productID)?.rank else { return .unreadable }
        let renewsAs = text(json["renewsAs"])
        return .subscription(StoreSubscription(productID: productID,
                                               rank: rank,
                                               expires: Date(timeIntervalSince1970: expires / 1000),
                                               state: state(json["state"]),
                                               willRenew: bool(json["willRenew"]),
                                               renewsAs: renewsAs == productID ? nil : renewsAs))
    }

    private static func state(_ value: Any?) -> StoreSubscription.State {
        switch value as? String {
        case "active": return .active
        case "payment_problem": return .paymentProblem
        case "paused": return .paused
        default: return .unknown
        }
    }

    /// nil when the value is not a string or is empty.
    private static func text(_ value: Any?) -> String? {
        guard let text = value as? String, !text.isEmpty else { return nil }
        return text
    }

    private static func isBoolean(_ number: NSNumber) -> Bool {
        CFGetTypeID(number) == CFBooleanGetTypeID()
    }

    private static func number(_ value: Any?) -> Double? {
        guard let number = value as? NSNumber, !isBoolean(number) else { return nil }
        let double = number.doubleValue
        return double.isFinite ? double : nil
    }

    private static func bool(_ value: Any?) -> Bool? {
        guard let number = value as? NSNumber, isBoolean(number) else { return nil }
        return number.boolValue
    }
}
