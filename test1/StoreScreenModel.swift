import Foundation

/// What the Store screen shows, decided from the service's state alone
/// (spec 5.2), so every state is unit-tested without UIKit.
struct StoreScreenModel: Equatable {
    enum Status: Equatable {
        case loading
        case loggedOut
        case failed
        case notAllowed
        case unavailable
        case ready

        /// The status line, or nil when the cards are shown.
        var message: String? {
            switch self {
            case .loading:
                return NSLocalizedString("Loading…", comment: "")
            case .loggedOut:
                return NSLocalizedString("Log in to buy", comment: "")
            case .failed:
                return NSLocalizedString("Could not load your pente.org account. Check your connection and try again.", comment: "")
            case .notAllowed:
                return NSLocalizedString("Purchases are not available on this device.", comment: "")
            case .unavailable:
                return NSLocalizedString("Purchases are not available right now. Please try again later.", comment: "")
            case .ready:
                return nil
            }
        }
    }

    enum TierAction: Equatable {
        case subscribe
        /// From nil: a tier this app version does not know.
        case moveUp(from: StoreTier?)
        case moveDown(from: StoreTier?, keepUntil: Date)
    }

    enum TierNote: Equatable {
        case renews(Date), until(Date), startsOn(Date)
        case useManage, fixPayment, otherStore(String), overlap, alreadySubscribed
    }

    struct TierCard: Equatable {
        let tier: StoreTier
        let price: String
        let action: TierAction?
        let note: TierNote?
    }

    struct MonthPass: Equatable {
        let price: String
        let showStartsLaterNote: Bool
    }

    struct VacationOption: Equatable {
        let productID: String
        let days: Int
        let price: String
    }

    struct Vacation: Equatable {
        let daysLeft: Int
        let nextYear: Int
        let options: [VacationOption]
    }

    let status: Status
    /// Header "Subscribed until <medium date>", only when in the future and not
    /// just the plan's own end, which its card shows.
    let subscribedUntil: Date?
    /// In the server's order, low to high.
    let tierCards: [TierCard]
    let monthPass: MonthPass?
    let vacation: Vacation?
    /// Buy buttons work only when ready and no buy or restore is running.
    let buyEnabled: Bool
    let restoreEnabled: Bool

    static func make(loggedIn: Bool, info: StoreInfo?, infoFailed: Bool, productsLoaded: Bool,
                     products: [StoreProductInfo], canMakePayments: Bool, busy: Bool, now: Date,
                     calendar: Calendar = .current) -> StoreScreenModel {
        func only(_ status: Status, subscribedUntil: Date? = nil) -> StoreScreenModel {
            StoreScreenModel(status: status, subscribedUntil: subscribedUntil, tierCards: [], monthPass: nil,
                             vacation: nil, buyEnabled: false, restoreEnabled: loggedIn && !busy)
        }
        guard loggedIn else { return only(.loggedOut) }
        guard canMakePayments else { return only(.notAllowed) }
        if !productsLoaded || (info == nil && !infoFailed) { return only(.loading) }
        guard let info = info else { return only(.failed) }

        let future = info.subscribedUntil.flatMap { $0 > now ? $0 : nil }
        let header = planIsAllPaidTime(info) ? nil : future
        let offered = Set(info.products + info.tiers)
        var prices: [String: String] = [:]
        for product in products where offered.contains(product.id) {
            prices[product.id] = product.displayPrice
        }
        guard !prices.isEmpty else { return only(.unavailable, subscribedUntil: header) }

        let tierCards = info.tiers.compactMap { id -> TierCard? in
            guard let tier = StoreTier.with(productID: id), let price = prices[id] else { return nil }
            let state = tierState(tier, info: info, now: now)
            return TierCard(tier: tier, price: price, action: state.action, note: state.note)
        }
        let sellsMonthPass = info.plan == .noPlan && info.otherStore == nil
        let monthPass = sellsMonthPass ? prices[StoreProducts.monthPass].map {
            MonthPass(price: $0, showStartsLaterNote: future != nil)
        } : nil
        let options = StoreProducts.vacations.compactMap { id -> VacationOption? in
            guard let price = prices[id], let days = StoreProducts.vacationDays[id] else { return nil }
            return VacationOption(productID: id, days: days, price: price)
        }
        let vacation = options.isEmpty ? nil : Vacation(daysLeft: info.vacationDaysLeft,
                                                        nextYear: calendar.component(.year, from: now) + 1,
                                                        options: options)
        return StoreScreenModel(status: .ready, subscribedUntil: header, tierCards: tierCards,
                                monthPass: monthPass, vacation: vacation, buyEnabled: !busy, restoreEnabled: !busy)
    }

    /// True when no paid time reaches past the App Store plan. The server ends a
    /// year 1 day after the store does, 2 days around a leap day.
    private static func planIsAllPaidTime(_ info: StoreInfo) -> Bool {
        guard case .subscription(let plan) = info.plan, let until = info.subscribedUntil else { return false }
        return until <= plan.expires.addingTimeInterval(3 * 86_400)
    }

    /// What one tier's card offers and says. The first rule that fits wins:
    /// whenever the app is not sure, it sells nothing.
    static func tierState(_ tier: StoreTier, info: StoreInfo, now: Date) -> (action: TierAction?, note: TierNote?) {
        let plan: StoreSubscription?
        switch info.plan {
        case .unreadable: return (nil, .alreadySubscribed)
        case .noPlan: plan = nil
        case .subscription(let subscription): plan = subscription
        }
        if let plan {
            switch plan.state {
            case .paymentProblem, .paused: return (nil, .fixPayment)
            case .unknown: return (nil, .useManage)
            case .active: break
            }
            if tier.productID == plan.productID {
                let renews = plan.willRenew == true && plan.renewsAs == nil
                return (nil, renews ? .renews(plan.expires) : .until(plan.expires))
            }
        }
        if let store = info.otherStore { return (nil, .otherStore(store)) }
        guard let plan else {
            let overlaps = info.subscribedUntil.map { $0 > now } ?? false
            return (.subscribe, overlaps ? .overlap : nil)
        }
        if plan.willRenew != false && plan.renewsAs == tier.productID { return (nil, .startsOn(plan.expires)) }
        let current = StoreTier.with(productID: plan.productID)
        if tier.rank > plan.rank { return (.moveUp(from: current), nil) }
        if tier.rank < plan.rank && plan.willRenew == true {
            return (.moveDown(from: current, keepUntil: plan.expires), nil)
        }
        return (nil, .useManage)
    }
}
