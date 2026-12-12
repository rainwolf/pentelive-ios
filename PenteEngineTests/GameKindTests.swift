import XCTest
import UIKit
@testable import penteLive

/// Characterization test: every GameKind property must equal, for EVERY gameType
/// string, the exact legacy NSString expression it replaced in BoardViewController.m.
/// The legacy expressions are re-implemented here with the same Foundation
/// semantics (isEqualToString / hasPrefix / containsString), independently of
/// GameKind's own code. Proves the refactor changed no behaviour.
// Legacy NSString operations (ObjC semantics).
private func eq(_ ns: NSString, _ s: String) -> Bool { ns.isEqual(to: s) }       // isEqualToString:
private func pre(_ ns: NSString, _ s: String) -> Bool { ns.hasPrefix(s) }          // hasPrefix:
private func has(_ ns: NSString, _ s: String) -> Bool {                            // containsString:
    ns.range(of: s).location != NSNotFound
}

final class GameKindTests: XCTestCase {

    /// (property name, GameKind accessor, legacy expression transcribed from the ObjC call sites)
    private var table: [(String, (GameKind) -> Bool, (NSString) -> Bool)] {
        [
        ("isConnect6Exact", { $0.isConnect6Exact }, { ns in eq(ns, "Connect6") }),
        ("containsConnect6", { $0.containsConnect6 }, { ns in has(ns, "Connect6") }),
        ("isDPenteExact", { $0.isDPenteExact }, { ns in eq(ns, "D-Pente") }),
        ("isDKPenteExact", { $0.isDKPenteExact }, { ns in eq(ns, "DK-Pente") }),
        ("isDOrDKPenteExact", { $0.isDOrDKPenteExact }, { ns in eq(ns, "D-Pente") || eq(ns, "DK-Pente") }),
        ("isDOrDKPenteOrSpeedExact", { $0.isDOrDKPenteOrSpeedExact }, { ns in eq(ns, "D-Pente") || eq(ns, "Speed D-Pente") || eq(ns, "DK-Pente") || eq(ns, "Speed DK-Pente") }),
        ("isDKPenteOrSpeedExact", { $0.isDKPenteOrSpeedExact }, { ns in eq(ns, "DK-Pente") || eq(ns, "Speed DK-Pente") }),
        ("isGomokuExact", { $0.isGomokuExact }, { ns in eq(ns, "Gomoku") }),
        ("containsGomoku", { $0.containsGomoku }, { ns in has(ns, "Gomoku") }),
        ("isPoofPenteExact", { $0.isPoofPenteExact }, { ns in eq(ns, "Poof-Pente") }),
        ("isOPenteExact", { $0.isOPenteExact }, { ns in eq(ns, "O-Pente") }),
        ("isPoofOrOPenteExact", { $0.isPoofOrOPenteExact }, { ns in eq(ns, "Poof-Pente") || eq(ns, "O-Pente") }),
        ("containsPoofPente", { $0.containsPoofPente }, { ns in has(ns, "Poof-Pente") }),
        ("isPenteOrBoatOrSpeedExact", { $0.isPenteOrBoatOrSpeedExact }, { ns in eq(ns, "Pente") || eq(ns, "Boat-Pente") || eq(ns, "Speed Pente") || eq(ns, "Speed Boat-Pente") }),
        ("isKeryoPenteOrSpeedExact", { $0.isKeryoPenteOrSpeedExact }, { ns in eq(ns, "Keryo-Pente") || eq(ns, "Speed Keryo-Pente") }),
        ("isOPenteOrSpeedExact", { $0.isOPenteOrSpeedExact }, { ns in eq(ns, "O-Pente") || eq(ns, "Speed O-Pente") }),
        ("isGPenteOrSpeedExact", { $0.isGPenteOrSpeedExact }, { ns in eq(ns, "G-Pente") || eq(ns, "Speed G-Pente") }),
        ("isBoatPenteExact", { $0.isBoatPenteExact }, { ns in eq(ns, "Boat-Pente") }),
        ("hasSwap2Prefix", { $0.hasSwap2Prefix }, { ns in pre(ns, "Swap2-") }),
        ("containsSwap2", { $0.containsSwap2 }, { ns in has(ns, "Swap2-") }),
        ("containsSwap2Pente", { $0.containsSwap2Pente }, { ns in has(ns, "Swap2-Pente") }),
        ("containsSwap2Keryo", { $0.containsSwap2Keryo }, { ns in has(ns, "Swap2-Keryo") }),
        ("usesKeryoCapture", { $0.usesKeryoCapture }, { ns in has(ns, "Keryo-Pente") || eq(ns, "DK-Pente") || eq(ns, "O-Pente") }),
        ("containsRenju", { $0.containsRenju }, { ns in has(ns, "Renju") }),
        ("isGo", { $0.isGo }, { ns in (pre(ns, "Go") && !pre(ns, "Gomoku")) || (pre(ns, "Speed Go") && !pre(ns, "Speed Gomoku")) }),
        ("containsGo9x9", { $0.containsGo9x9 }, { ns in has(ns, "(9x9)") }),
        ("containsGo13x13", { $0.containsGo13x13 }, { ns in has(ns, "(13x13)") }),
        ]
    }

    /// Canonical names from the server's GridStateFactory, plus Speed variants.
    private static let canonical = [
        "Pente", "Keryo-Pente", "Gomoku", "D-Pente", "G-Pente", "Poof-Pente",
        "Connect6", "Boat-Pente", "DK-Pente", "Go", "Go (9x9)", "Go (13x13)",
        "O-Pente", "Swap2-Pente", "Swap2-Keryo", "Renju", "Tombstone Pente",
    ]

    private static var allGameTypes: [String] {
        var all = canonical + canonical.map { "Speed " + $0 }
        // Turn-based labels, unknown and adversarial strings.
        all += [
            "Turn-based Pente", "Turn-based Connect6", "", " ", "Foo", "pente", "speed pente",
            " Pente", "Pente ", "Speed", "Speed ", "Speed  Pente", "Go ", "Goban", "Speed Goban",
            "Gomoku (15x15)", "Speed Gomoku (x)", "Go (9x9", "Go 9x9", "Speed Go (19x19)",
            "Renju (Taraguchi-10)", "Speed Renju (x)", "Swap2-", "Swap2-Foo", "Speed Swap2-",
            "Keryo-Pente 2", "Speed Keryo-Pente (b)", "Swap2-Keryo-Pente", "Connect6 (x)",
            "XConnect6", "Speed Connect6", "DK-Pente-X", "D-Pente-X", "O-Pente2", "XO-Pente",
            "Poof-Pente (x)", "Boat-Pente-X", "Xpente", "Pente-X", "Cafe\u{301}", "\u{1F600}",
        ]
        return all
    }

    func testEveryPropertyMatchesItsLegacyExpressionForEveryGameType() {
        var checks = 0
        for type in Self.allGameTypes {
            let kind = GameKind(gameType: type)
            let ns = type as NSString
            for (name, new, legacy) in table {
                XCTAssertEqual(new(kind), legacy(ns), "\(name) differs for \"\(type)\"")
                checks += 1
            }
        }
        XCTAssertGreaterThan(checks, 1000)
    }

    func testKnownTypesSpotChecks() {
        // The legacy inconsistencies we deliberately preserved.
        XCTAssertTrue(GameKind(gameType: "Connect6").isConnect6Exact)
        XCTAssertFalse(GameKind(gameType: "Speed Connect6").isConnect6Exact)
        XCTAssertTrue(GameKind(gameType: "Speed Connect6").containsConnect6)
        XCTAssertFalse(GameKind(gameType: "Speed D-Pente").isDOrDKPenteExact)
        XCTAssertTrue(GameKind(gameType: "Speed D-Pente").isDOrDKPenteOrSpeedExact)
        XCTAssertTrue(GameKind(gameType: "Speed Go (13x13)").isGo)
        XCTAssertTrue(GameKind(gameType: "Speed Go (13x13)").containsGo13x13)
        XCTAssertFalse(GameKind(gameType: "Gomoku").isGo)
        XCTAssertFalse(GameKind(gameType: "Speed Gomoku").isGo)
        XCTAssertTrue(GameKind(gameType: "Boat-Pente").isBoatPenteExact)
        XCTAssertFalse(GameKind(gameType: "Speed Boat-Pente").isBoatPenteExact)
    }

    func testUnknownTypesAreAllFalse() {
        for type in ["", "Foo", "Tombstone Pente", "Speed Tombstone Pente", "Turn-based Pente"] {
            let kind = GameKind(gameType: type)
            for (name, new, _) in table {
                XCTAssertFalse(new(kind), "\(name) should be false for \"\(type)\"")
            }
        }
    }

    // MARK: Game caching

    func testGameKindTracksGameTypeChanges() {
        let game = Game()
        // nil gameType: never nil kind, every check false (legacy: messages to nil are NO).
        XCTAssertNil(game.gameType)
        XCTAssertEqual(game.gameKind.rawGameType, "")
        for (name, new, _) in table { XCTAssertFalse(new(game.gameKind), name) }

        game.gameType = "Connect6"
        XCTAssertTrue(game.gameKind.isConnect6Exact)
        let first = game.gameKind
        XCTAssertTrue(first === game.gameKind, "cached while gameType is unchanged")

        game.gameType = "Speed Go (9x9)"
        XCTAssertFalse(game.gameKind.isConnect6Exact)
        XCTAssertTrue(game.gameKind.isGo)

        game.setValue("Renju", forKey: "gameType")   // KVC
        XCTAssertTrue(game.gameKind.containsRenju)

        game.gameType = nil
        XCTAssertFalse(game.gameKind.containsRenju)
    }
}
