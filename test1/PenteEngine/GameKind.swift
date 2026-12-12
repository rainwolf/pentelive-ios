import Foundation

/// Identity of one `gameType` string, computed once and cached on `Game`
/// (`Game.gameKind` in PentePlayer.h/.m).
///
/// Zero-behaviour-change contract: every property is EXACTLY one legacy
/// BoardViewController string check on `game.gameType`, with the same
/// NSString semantics (isEqualToString / hasPrefix / containsString). Names say
/// which: `...Exact` = whole-string equality (so "Speed Connect6" is NOT
/// `isConnect6Exact`), `contains...` = substring, `has...Prefix` = prefix.
/// Unknown strings make every property false: there is no fallback to Pente.
/// Legacy inconsistencies (exact vs contains for the same game) are preserved on
/// purpose; see GameKindTests for the legacy expression behind each property.
@objc final class GameKind: NSObject {
    @objc let rawGameType: String
    private let ns: NSString

    /// A nil `gameType` is passed as "" (every legacy check on nil was NO, and
    /// every check on "" is NO too).
    @objc init(gameType: String) {
        rawGameType = gameType
        ns = gameType as NSString
        super.init()
    }

    // NSString semantics, not Swift String's (canonical equivalence differs).
    private func eq(_ s: String) -> Bool { ns.isEqual(to: s) }
    private func pre(_ s: String) -> Bool { ns.hasPrefix(s) }
    private func has(_ s: String) -> Bool { ns.range(of: s).location != NSNotFound }

    @objc var isConnect6Exact: Bool { eq("Connect6") }
    @objc var containsConnect6: Bool { has("Connect6") }
    @objc var isDPenteExact: Bool { eq("D-Pente") }
    @objc var isDKPenteExact: Bool { eq("DK-Pente") }
    @objc var isDOrDKPenteExact: Bool { eq("D-Pente") || eq("DK-Pente") }
    @objc var isDOrDKPenteOrSpeedExact: Bool { eq("D-Pente") || eq("Speed D-Pente") || eq("DK-Pente") || eq("Speed DK-Pente") }
    @objc var isDKPenteOrSpeedExact: Bool { eq("DK-Pente") || eq("Speed DK-Pente") }
    @objc var isGomokuExact: Bool { eq("Gomoku") }
    @objc var containsGomoku: Bool { has("Gomoku") }
    @objc var isPoofPenteExact: Bool { eq("Poof-Pente") }
    @objc var isOPenteExact: Bool { eq("O-Pente") }
    @objc var isPoofOrOPenteExact: Bool { eq("Poof-Pente") || eq("O-Pente") }
    @objc var containsPoofPente: Bool { has("Poof-Pente") }
    @objc var isPenteOrBoatOrSpeedExact: Bool { eq("Pente") || eq("Boat-Pente") || eq("Speed Pente") || eq("Speed Boat-Pente") }
    @objc var isKeryoPenteOrSpeedExact: Bool { eq("Keryo-Pente") || eq("Speed Keryo-Pente") }
    @objc var isOPenteOrSpeedExact: Bool { eq("O-Pente") || eq("Speed O-Pente") }
    @objc var isGPenteOrSpeedExact: Bool { eq("G-Pente") || eq("Speed G-Pente") }
    @objc var isBoatPenteExact: Bool { eq("Boat-Pente") }
    @objc var hasSwap2Prefix: Bool { pre("Swap2-") }
    @objc var containsSwap2: Bool { has("Swap2-") }
    @objc var containsSwap2Pente: Bool { has("Swap2-Pente") }
    @objc var containsSwap2Keryo: Bool { has("Swap2-Keryo") }
    @objc var usesKeryoCapture: Bool { has("Keryo-Pente") || eq("DK-Pente") || eq("O-Pente") }
    @objc var containsRenju: Bool { has("Renju") }
    @objc var isGo: Bool { (pre("Go") && !pre("Gomoku")) || (pre("Speed Go") && !pre("Speed Gomoku")) }
    @objc var containsGo9x9: Bool { has("(9x9)") }
    @objc var containsGo13x13: Bool { has("(13x13)") }
}
