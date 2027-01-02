@testable import penteLive
import UIKit
import XCTest

final class NameEffectGateTests: XCTestCase {
    private let first = NSObject(), second = NSObject()
    private var gate = NameEffectGate()

    override func setUp() {
        gate = NameEffectGate()
    }

    private func appear(_ name: String, in label: NSObject, reducedMotion: Bool = false, at now: TimeInterval) -> TimeInterval? {
        gate.appear(name, owner: ObjectIdentifier(label), duration: 1.2, reducedMotion: reducedMotion, now: now)
    }

    private func leave(_ name: String, from label: NSObject, at now: TimeInterval) {
        gate.leave(name, owner: ObjectIdentifier(label), now: now)
    }

    func testPlaysOnFirstShowAndAfterScrollingOutAndIn() {
        XCTAssertEqual(appear("ann/1", in: first, at: 10), 10)
        leave("ann/1", from: first, at: 20)
        XCTAssertEqual(appear("ann/1", in: second, at: 21), 21)
    }

    func testReloadContinuesARunningEffectAndDoesNotReplayAFinishedOne() {
        XCTAssertEqual(appear("ann/1", in: first, at: 10), 10)
        leave("ann/1", from: first, at: 10.5)
        XCTAssertEqual(appear("ann/1", in: second, at: 10.51), 10)
        leave("ann/1", from: second, at: 15)
        XCTAssertNil(appear("ann/1", in: first, at: 15.01))
    }

    func testNewLabelTakesOverBeforeTheOldOneLeaves() {
        XCTAssertEqual(appear("ann/1", in: first, at: 10), 10)
        XCTAssertEqual(appear("ann/1", in: second, at: 10.2), 10)
        XCTAssertFalse(gate.owns("ann/1", owner: ObjectIdentifier(first)))
        // The faded-out row goes away later; the name is still on screen.
        leave("ann/1", from: first, at: 10.5)
        XCTAssertNil(appear("ann/1", in: second, at: 30))
    }

    func testRecycledLabelPlaysForTheNewPlayer() {
        XCTAssertEqual(appear("ann/1", in: first, at: 10), 10)
        leave("ann/1", from: first, at: 10.4)
        XCTAssertEqual(appear("bob/2", in: first, at: 10.4), 10.4)
    }

    func testSamePlayerInTwoRows() {
        XCTAssertEqual(appear("ann/1", in: first, at: 10), 10)
        XCTAssertEqual(appear("ann/2", in: second, at: 11), 11)
    }

    func testReducedMotionUnlessChosenInTheSettings() throws {
        let suite = "NameEffectGateTests"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertTrue(NameEffects.reducedMotion(device: true, defaults: defaults))
        XCTAssertFalse(NameEffects.reducedMotion(device: false, defaults: defaults))
        defaults.set(true, forKey: NameEffects.playAnywayKey)
        XCTAssertFalse(NameEffects.reducedMotion(device: true, defaults: defaults))
    }

    func testReducedMotionNeverPlays() {
        XCTAssertNil(appear("ann/1", in: first, reducedMotion: true, at: 10))
        // Switched off while the name is on screen: that is not coming into view.
        XCTAssertNil(appear("ann/1", in: first, at: 10.1))
    }

    func testForgetPlaysAgain() {
        XCTAssertEqual(appear("ann/1", in: first, at: 10), 10)
        gate.forget("ann/1")
        XCTAssertEqual(appear("ann/1", in: first, at: 10.1), 10.1)
    }

    func testOnlyKnownIdsOnColouredNamesShow() {
        XCTAssertEqual((1 ... 6).compactMap { NameEffect.shown(id: $0, hasColor: true) }, NameEffect.allCases)
        for id in [-1, 0, 7, 8, 200] {
            XCTAssertNil(NameEffect.shown(id: id, hasColor: true))
        }
        XCTAssertNil(NameEffect.shown(id: 1, hasColor: false))
    }
}

final class NameEffectParsingTests: XCTestCase {
    func testFollowersLine() {
        let old = "1;ann;1;255;2;1650".components(separatedBy: ";")
        XCTAssertEqual(NameEffect.id(in: old, at: 6), 0)
        XCTAssertEqual(NameEffect.id(in: old + ["3 \r"], at: 6), 3)
        XCTAssertEqual(NameEffect.id(in: old + [""], at: 6), 0)
        XCTAssertEqual(NameEffect.id(in: old + ["x"], at: 6), 0)
    }

    func testKothPlayer() {
        let old = "ann,1650,yes,255,2,12/24/2026"
        XCTAssertEqual(NameEffects.id(in: old.components(separatedBy: ","), at: 6), 0)
        XCTAssertEqual(NameEffects.id(in: (old + ",6").components(separatedBy: ","), at: 6), 6)
    }

    private func map(_ json: String) throws -> Dashboard {
        try DashboardMapping.map(JSONDecoder().decode(WireDashboard.self, from: Data(json.utf8)))
    }

    func testDashboard() throws {
        let game = #""gameName":"Pente","opponentName":"ann","opponentColor":255,"opponentEffect""#
        let d = try map("""
        {"player":{"name":"me","nameEffect":0,"nameEffectChoice":7,"canChooseNameEffect":true},
         "invitationsSent":[{\(game):1}],"invitationsReceived":[{\(game):2}],
         "activeGamesMyTurn":[{\(game):3}],"activeGamesOpponentTurn":[{\(game):4}],
         "openInvitationGames":[{"gameName":"Pente","inviterName":"ann","inviterEffect":5}],
         "messages":[{"from":"ann","fromEffect":6}]}
        """)
        XCTAssertEqual([d.sentInvitations, d.invitations, d.activeGames, d.nonActiveGames, d.publicInvitations].map { $0[0].nameEffect },
                       [1, 2, 3, 4, 5])
        XCTAssertEqual(d.messages[0].nameEffect, 6)
        XCTAssertEqual(d.flags.nameEffectChoice, 7)
        XCTAssertTrue(d.flags.canChooseNameEffect)
    }

    func testDashboardOfAnOlderServer() throws {
        let d = try map("""
        {"player":{"name":"me"},"activeGamesMyTurn":[{"gameName":"Pente","opponentName":"ann","opponentColor":255}],
         "openInvitationGames":[{"gameName":"Pente","inviterName":"ann"}],"messages":[{"from":"ann"}]}
        """)
        XCTAssertEqual(d.activeGames[0].nameEffect, 0)
        XCTAssertEqual(d.publicInvitations[0].nameEffect, 0)
        XCTAssertEqual(d.messages[0].nameEffect, 0)
        XCTAssertEqual(d.flags.nameEffectChoice, 0)
        XCTAssertFalse(d.flags.canChooseNameEffect)
    }

    /// `Room` is not in the bridging header, hence by name.
    private func rooms(_ json: String) throws -> [NSObject] {
        let room = try XCTUnwrap(NSClassFromString("Room") as? NSObject.Type)
        let rooms = room.perform(NSSelectorFromString("roomsFromJSON:"), with: Data(json.utf8))?.takeUnretainedValue()
        return try XCTUnwrap(rooms as? [NSObject])
    }

    func testWhosOnlineRooms() throws {
        let rooms = try rooms("""
        [{"name":"Main Room","players":[
           {"name":"ann","rating":987,"color":255,"tourneyWinner":2,"totalGames":12,"nameEffect":5},
           {"name":"bob","rating":1600,"color":0,"tourneyWinner":0,"totalGames":0}]},
         {"name":"Mobile","players":[]}]
        """)
        XCTAssertEqual(rooms.map { $0.value(forKey: "name") as? String }, ["Main Room", "Mobile"])
        let players = try XCTUnwrap(rooms[0].value(forKey: "players") as? [NSObject])
        XCTAssertEqual(players.map { $0.value(forKey: "name") as? String }, ["ann", "bob"])
        XCTAssertEqual(players.map { $0.value(forKey: "rating") as? String }, ["987", "1600"])
        XCTAssertEqual(players.map { $0.value(forKey: "numberOfGames") as? String }, ["12", "0"])
        XCTAssertEqual(players.map { $0.value(forKey: "color") as? Int }, [255, 0])
        XCTAssertEqual(players.map { $0.value(forKey: "crown") as? Int }, [2, 0])
        XCTAssertEqual(players.map { $0.value(forKey: "nameEffect") as? Int }, [5, 0])
        XCTAssertEqual(try self.rooms("<html></html>").count, 0)
        XCTAssertEqual(try self.rooms(#"{"error":1}"#).count, 0)
    }

    func testLivePlayerColour() {
        let player = LivePlayer(name: "ann")
        XCTAssertEqual(player.nameEffect, 0)
        XCTAssertFalse(player.hasColor)
        player.color = .black
        XCTAssertFalse(player.hasColor)
        player.color = .blue
        XCTAssertTrue(player.hasColor)
    }
}

/// A real table: reloads, scrolling and leaving the screen.
final class NameEffectTableTests: XCTestCase {
    private final class Table: UITableViewController {
        let effects = NameEffects()
        var names = (0 ..< 60).map { "player\($0)" }
        override func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int { names.count }
        override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
            let cell = tableView.dequeueReusableCell(withIdentifier: "c") ?? UITableViewCell(style: .value1, reuseIdentifier: "c")
            let player = LivePlayer(name: names[indexPath.row])
            player.subscriber = true
            player.color = .blue
            player.crown = 1
            cell.textLabel?.attributedText = player.getNameString()
            effects.bind(cell.textLabel, name: player.name, row: nil, effect: 6, hasColor: true)
            return cell
        }

        override func tableView(_: UITableView, willDisplay cell: UITableViewCell, forRowAt _: IndexPath) {
            effects.willDisplay(cell.textLabel)
        }

        override func tableView(_: UITableView, didEndDisplaying cell: UITableViewCell, forRowAt _: IndexPath) {
            effects.didEndDisplaying(cell.textLabel)
        }

        func label(_ name: String) -> UILabel? {
            tableView.visibleCells.compactMap { $0.textLabel }.first { $0.text?.hasPrefix(name + " ") == true }
        }

        func isPlaying(_ name: String) -> Bool { overlay(label(name))?.isPlaying == true }
        func isClear(_ name: String) -> Bool { color(label(name)) == .clear }
        func overlay(_ label: UILabel?) -> NameEffectOverlay? { label?.subviews.compactMap { $0 as? NameEffectOverlay }.first }
        func color(_ label: UILabel?) -> UIColor? {
            label?.attributedText?.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? UIColor
        }
    }

    private var window: UIWindow!
    private var table: Table!
    private var root: UINavigationController!

    override func setUpWithError() throws {
        try XCTSkipIf(UIAccessibility.isReduceMotionEnabled)
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        window = UIWindow(windowScene: scene)
        table = Table()
        root = UINavigationController(rootViewController: table)
        window.rootViewController = root
        window.makeKeyAndVisible()
        run(0.2)
    }

    override func tearDown() {
        window?.isHidden = true
        window = nil
    }

    private func run(_ seconds: TimeInterval) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }

    func testPlaysOnceThenIsThePlainLabelAgain() {
        XCTAssertTrue(table.isPlaying("player0"))
        XCTAssertTrue(table.isClear("player0"))
        XCTAssertEqual(table.label("player0")?.accessibilityLabel ?? table.label("player0")?.text, table.label("player0")?.text)
        run(2)
        XCTAssertFalse(table.isPlaying("player0"))
        XCTAssertNotEqual(table.color(table.label("player0")), .clear)
        XCTAssertEqual(table.overlay(table.label("player0"))?.frame, .zero)
    }

    func testReloadNeitherCutsNorReplays() {
        run(0.8)
        table.names.remove(at: 3)
        table.tableView.reloadData()
        run(0.3)
        XCTAssertTrue(table.isPlaying("player0"), "cut short by the reload")
        XCTAssertTrue(table.isClear("player0"))
        run(0.8) // 1.9 s since the start, 1.1 s since the reload
        XCTAssertFalse(table.isPlaying("player0"), "started again at the reload")
        table.tableView.reloadData()
        run(0.2)
        XCTAssertFalse(table.isPlaying("player0"), "replayed by a reload")
        XCTAssertNotEqual(table.color(table.label("player0")), .clear)
    }

    func testAnimatedDeleteAndInsertDoesNotReplay() {
        run(2)
        table.tableView.beginUpdates()
        table.tableView.deleteRows(at: (0 ..< 60).map { IndexPath(row: $0, section: 0) }, with: .fade)
        table.names.append("player60")
        table.tableView.insertRows(at: (0 ..< 61).map { IndexPath(row: $0, section: 0) }, with: .fade)
        table.tableView.endUpdates()
        run(0.1)
        XCTAssertFalse(table.isPlaying("player0"))
        run(1)
        table.tableView.reloadData()
        run(0.1)
        XCTAssertFalse(table.isPlaying("player0"))
    }

    func testScrollingOutAndBackReplaysAndRecycledRowsAreClean() {
        table.tableView.scrollToRow(at: IndexPath(row: 40, section: 0), at: .top, animated: false)
        run(0.4)
        XCTAssertNil(table.label("player0"))
        XCTAssertTrue(table.isPlaying("player40"))
        for label in table.tableView.visibleCells.compactMap({ $0.textLabel }) {
            XCTAssertLessThanOrEqual(label.subviews.filter { $0 is NameEffectOverlay }.count, 1)
        }
        run(2)
        table.tableView.scrollToRow(at: IndexPath(row: 0, section: 0), at: .top, animated: false)
        run(0.2)
        XCTAssertTrue(table.isPlaying("player0"))
    }

    func testReopeningTheScreenReplays() {
        let label = table.label("player0")
        root.pushViewController(UIViewController(), animated: false)
        run(0.5)
        XCTAssertEqual(table.overlay(label)?.isPlaying, false)
        XCTAssertNotEqual(table.color(label), .clear)
        root.popViewController(animated: false)
        run(0.2)
        XCTAssertTrue(table.isPlaying("player0"))
    }

    func testRebindToAPlayerWithoutEffectLeavesNothing() throws {
        let label = try XCTUnwrap(table.label("player0"))
        label.attributedText = NSAttributedString(string: "bob ")
        table.effects.bind(label, name: "bob", row: nil, effect: 0, hasColor: true)
        XCTAssertNil(table.overlay(label))
        XCTAssertEqual(label.text, "bob ")
        XCTAssertNotEqual(table.color(label), .clear)
        XCTAssertNotEqual(label.textColor, .clear)
    }

    func testSeatsKeepPlayingWhileTheTableStateChanges() {
        let seats = SeatsView(frame: CGRect(x: 0, y: 100, width: window.bounds.width, height: 44))
        window.addSubview(seats)
        let ann = LivePlayer(name: "ann")
        ann.subscriber = true
        ann.color = .blue
        ann.nameEffect = 6
        seats.sit(player: ann, seat: 1)
        run(1)
        seats.sit(player: ann, seat: 1)
        run(0.2)
        XCTAssertEqual(table.overlay(seats.seat1Label)?.isPlaying, true)
        run(0.9)
        XCTAssertEqual(table.overlay(seats.seat1Label)?.isPlaying, false)
        run(0.5)
        seats.sit(player: ann, seat: 1)
        run(0.1)
        XCTAssertEqual(table.overlay(seats.seat1Label)?.isPlaying, false)
        XCTAssertEqual(seats.seat1Label.attributedText?.string, "ann")
        seats.stand(seat: 1)
        XCTAssertNil(table.overlay(seats.seat1Label))
        XCTAssertNotEqual(table.color(seats.seat1Label), .clear)
        seats.removeFromSuperview()
    }
}

final class NameEffectRenderingTests: XCTestCase {
    private let box = CGRect(x: 22, y: 22, width: 0, height: 0)
    private let font = UIFont(name: "HelveticaNeue-Bold", size: 17)!

    private func image(size: CGSize, _ draw: (CGContext) -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: size, format: format).image { draw($0.cgContext) }
    }

    private func pixels(_ image: UIImage) -> [UInt8] {
        let cg = image.cgImage!
        var bytes = [UInt8](repeating: 0, count: cg.width * cg.height * 4)
        let context = CGContext(data: &bytes, width: cg.width, height: cg.height, bitsPerComponent: 8, bytesPerRow: cg.width * 4,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
        return bytes
    }

    /// Mean difference per byte.
    private func difference(_ a: UIImage, _ b: UIImage) -> Double {
        let pa = pixels(a), pb = pixels(b)
        XCTAssertEqual(pa.count, pb.count)
        return Double(zip(pa, pb).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }) / Double(max(pa.count, 1))
    }

    func testEachEffectDrawsAndEndsAsThePlainName() {
        let name = "comet_rider"
        var box = self.box
        box.size = CGSize(width: (name as NSString).size(withAttributes: [.font: font]).width, height: font.lineHeight)
        let size = CGSize(width: box.width + 44, height: box.height + 44)
        for dark in [false, true] {
            let color = dark ? UIColor(red: 0.56, green: 0.56, blue: 1, alpha: 1) : .blue
            let plain = image(size: size) { _ in
                (name as NSString).draw(at: box.origin, withAttributes: [.font: self.font, .foregroundColor: color])
            }
            for effect in NameEffect.allCases {
                let total = CGFloat(effect.duration(letters: name.count) * 1000)
                func frame(_ ms: CGFloat) -> UIImage {
                    image(size: size) { effect.draw(in: $0, at: ms, name: name, font: self.font, color: color, box: box, dark: dark) }
                }
                for part in [0.4, 0.5, 0.6] as [CGFloat] {
                    let shot = frame(total * part)
                    XCTAssertGreaterThan(pixels(shot).reduce(0) { $0 + Int($1) }, 0, "\(effect) draws nothing at \(part)")
                    XCTAssertGreaterThan(difference(shot, plain), 0.1, "\(effect) looks plain at \(part)")
                }
                XCTAssertLessThan(difference(frame(total), plain), 0.5, "\(effect) does not end as the plain name")
            }
        }
    }

    /// The overlay's name must lie exactly on the label's, however the label lays out its text.
    func testTheOverlayLiesOnTheLabelsName() throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.isHidden = false
        for (alignment, lines, crown, height, size) in [(NSTextAlignment.natural, 1, 0, 44, 17), (.natural, 1, 1, 44, 17), (.center, 0, 1, 44, 17),
                                                        (.center, 1, 4, 21, 17), (.right, 1, 2, 30, 17), (.natural, 1, 0, 21, 18),
                                                        (.natural, 1, 1, 22, 16)] as [(NSTextAlignment, Int, Int, CGFloat, CGFloat)]
        {
            let font = try XCTUnwrap(UIFont(name: "HelveticaNeue-Bold", size: size))
            let player = LivePlayer(name: "graviton")
            player.subscriber = true
            player.color = .red
            player.crown = crown
            let text = NSMutableAttributedString(attributedString: player.getNameString())
            text.addAttribute(.font, value: font, range: NSRange(location: 0, length: 8))
            func label() -> UILabel {
                let label = UILabel(frame: CGRect(x: 0, y: 0, width: 200, height: height))
                label.textAlignment = alignment
                label.numberOfLines = lines
                label.attributedText = text
                window.addSubview(label)
                return label
            }
            let plain = label()
            let box = try XCTUnwrap(NameEffectOverlay.nameBox(in: plain, text: XCTUnwrap(plain.attributedText), name: "graviton"))
            let shown = image(size: plain.bounds.size) { plain.layer.render(in: $0) }
            let hidden = label()
            let clear = NSMutableAttributedString(attributedString: text)
            clear.addAttribute(.foregroundColor, value: UIColor.clear, range: NSRange(location: 0, length: 8))
            hidden.attributedText = clear
            let covered = image(size: plain.bounds.size) {
                hidden.layer.render(in: $0)
                NameEffect.sparkle.draw(in: $0, at: 1410, name: "graviton", font: font, color: .red, box: box, dark: false)
            }
            let empty = image(size: plain.bounds.size) { _ in }
            XCTAssertGreaterThan(difference(shown, empty), 3)
            XCTAssertLessThan(difference(shown, covered), 0.6, "\(alignment.rawValue) \(lines) \(crown) \(height) \(box)")
        }
        window.isHidden = true
    }

    func testCutNamesDoNotPlay() throws {
        let label = UILabel(frame: CGRect(x: 0, y: 0, width: 60, height: 22))
        label.attributedText = NSAttributedString(string: "a_very_long_name", attributes: [.font: font])
        XCTAssertNil(try NameEffectOverlay.nameBox(in: label, text: XCTUnwrap(label.attributedText), name: "a_very_long_name"))
        label.sizeToFit()
        XCTAssertNotNil(try NameEffectOverlay.nameBox(in: label, text: XCTUnwrap(label.attributedText), name: "a_very_long_name"))
    }
}

final class NameEffectSettingsTests: XCTestCase {
    private let player = PentePlayer()

    private func screen(choice: Int, patron: Bool = true) -> NameEffectViewController {
        player.canChooseNameEffect = patron
        player.playerName = "ann"
        player.myColor = .blue
        player.nameEffectChoice = choice
        let vc = NameEffectViewController(player: player)
        vc.loadViewIfNeeded()
        return vc
    }

    private func checked(_ vc: NameEffectViewController) -> [Int] {
        (0 ..< vc.tableView(vc.tableView, numberOfRowsInSection: 0)).filter {
            vc.tableView(vc.tableView, cellForRowAt: IndexPath(row: $0, section: 0)).accessoryType == .checkmark
        }
    }

    func testRowsAndSavedChoice() {
        XCTAssertEqual(checked(screen(choice: 0)), [0])
        XCTAssertEqual(checked(screen(choice: 3)), [2])
        XCTAssertEqual(checked(screen(choice: 7)), [6])
        let vc = screen(choice: 0)
        let cell = vc.tableView(vc.tableView, cellForRowAt: IndexPath(row: 6, section: 0))
        XCTAssertEqual(cell.textLabel?.text, "ann")
        XCTAssertEqual(cell.detailTextLabel?.text, "No effect")
    }

    func testWithoutPatronEffectsPlayButNothingIsSaved() {
        let vc = screen(choice: 3, patron: false)
        XCTAssertEqual(vc.tableView(vc.tableView, numberOfRowsInSection: 0), 7)
        XCTAssertEqual(checked(vc), [])
        vc.tableView(vc.tableView, didSelectRowAt: IndexPath(row: 4, section: 0))
        XCTAssertEqual(vc.choice, 3)
        XCTAssertFalse(vc.saving)
        XCTAssertEqual(vc.tableView.numberOfSections, 2)
        XCTAssertEqual(vc.tableView(vc.tableView, titleForFooterInSection: 0), "Animated names come with Patron. Tap one to see it.")
        let cell = vc.tableView(vc.tableView, cellForRowAt: IndexPath(row: 0, section: 1))
        XCTAssertEqual(cell.textLabel?.text, "See Patron in the Store")
    }

    func testTheButtonOpensTheStore() throws {
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom == .pad, "iPad presents a form sheet, which needs a window")
        let vc = screen(choice: 0, patron: false)
        let nav = UINavigationController(rootViewController: vc)
        vc.tableView(vc.tableView, didSelectRowAt: IndexPath(row: 0, section: 1))
        XCTAssertTrue(nav.topViewController is StoreViewController)
    }

    func testBecomingAPatronUnlocksTheOpenScreen() {
        let vc = screen(choice: 3, patron: false)
        player.canChooseNameEffect = true
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        XCTAssertEqual(vc.tableView.numberOfSections, 1)
        XCTAssertEqual(checked(vc), [2])
        XCTAssertNil(vc.tableView(vc.tableView, titleForFooterInSection: 0))
    }

    /// The screen in a window, and a mark on the first row that a reload wipes.
    private func shown(choice: Int, patron: Bool) throws -> (NameEffectViewController, () -> Bool, UIWindow) {
        let vc = screen(choice: choice, patron: patron)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = vc
        window.isHidden = false
        window.layoutIfNeeded()
        let first = IndexPath(row: 0, section: 0)
        try XCTUnwrap(vc.tableView.cellForRow(at: first)).detailTextLabel?.text = "mark"
        return (vc, {
            RunLoop.main.run(until: Date().addingTimeInterval(0.1))
            window.layoutIfNeeded()
            return vc.tableView.cellForRow(at: first)?.detailTextLabel?.text != "mark"
        }, window)
    }

    func testARefreshWithoutAChangeDoesNotReload() throws {
        let (_, reloaded, window) = try shown(choice: 3, patron: true)
        defer { window.isHidden = true }
        player.nameEffectChoice = 3
        player.canChooseNameEffect = true
        XCTAssertFalse(reloaded())
    }

    func testTheSavedChoiceArrivingAloneMovesTheCheckmark() throws {
        let (vc, reloaded, window) = try shown(choice: 0, patron: true)
        defer { window.isHidden = true }
        player.nameEffectChoice = 4
        XCTAssertTrue(reloaded())
        XCTAssertEqual(vc.choice, 4)
        XCTAssertEqual(checked(vc), [3])
    }

    func testUnlockingChecksTheSavedChoiceThatCameWithIt() {
        let vc = screen(choice: 0, patron: false)
        player.nameEffectChoice = 5
        player.canChooseNameEffect = true
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        XCTAssertEqual(checked(vc), [4])
    }

    func testSaveRequest() {
        let request = NameEffectViewController.saveRequest(choice: 4)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/gameServer/changeColor")
        XCTAssertEqual(request.httpBody, Data("changeNameEffect=4".utf8))
    }
}

/// The app's own Objective-C screens.
final class NameEffectScreenTests: XCTestCase {
    private func run(_ seconds: TimeInterval) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }

    private func overlays(in table: UITableView) -> [String: NameEffectOverlay] {
        var found = [String: NameEffectOverlay]()
        for label in table.visibleCells.compactMap({ $0.textLabel }) {
            found[label.text ?? ""] = label.subviews.compactMap { $0 as? NameEffectOverlay }.first
        }
        return found
    }

    func testDashboardRows() throws {
        try XCTSkipIf(UIAccessibility.isReduceMotionEnabled)
        let nav = try XCTUnwrap(AppDelegate.rootNavigationController())
        let screen = try XCTUnwrap(nav.viewControllers.first as? UITableViewController)
        let table = try XCTUnwrap(screen.tableView)
        // Whatever sections this simulator was left with.
        let sections = ["messagesCollapsed", "activeGamesCollapsed"], collapsed = screen.dictionaryWithValues(forKeys: sections)
        sections.forEach { screen.setValue(false, forKey: $0) }
        let player = try XCTUnwrap(nav.player)
        let game = #""gameName":"Pente","timeLeft":"2 days","rated":"Rated","opponentRating":1500"#
        let d = try DashboardMapping.map(JSONDecoder().decode(WireDashboard.self, from: Data("""
        {"activeGamesMyTurn":[{\(game),"gid":1,"opponentName":"ann","opponentColor":255,"opponentEffect":6},
                              {\(game),"gid":2,"opponentName":"bob","opponentColor":255,"opponentEffect":7},
                              {\(game),"gid":3,"opponentName":"cat","opponentColor":0,"opponentEffect":1}],
         "messages":[{"mid":1,"from":"dan","subject":"hi","date":"now","fromColor":255,"fromEffect":6}]}
        """.utf8)))
        player.activeGames = NSMutableArray(array: d.activeGames)
        player.messages = NSMutableArray(array: d.messages)
        defer {
            player.activeGames = []
            player.messages = []
            screen.setValuesForKeys(collapsed)
            table.reloadData()
            table.layoutIfNeeded()
        }
        table.reloadData()
        run(0.2)
        XCTAssertEqual(overlays(in: table).filter { $0.value.isPlaying }.keys.sorted(), ["ann ", "dan "])
        run(2)
        table.reloadData()
        run(0.2)
        XCTAssertEqual(overlays(in: table).count, 2)
        XCTAssertEqual(overlays(in: table).filter { $0.value.isPlaying }.count, 0)
    }

    func testWhosOnlineRows() throws {
        try XCTSkipIf(UIAccessibility.isReduceMotionEnabled)
        let json = Data(#"[{"name":"Mobile","players":[{"name":"ann","color":255,"nameEffect":6},{"name":"bob","color":255}]}]"#.utf8)
        let rooms = (NSClassFromString("Room") as? NSObject.Type)?.perform(NSSelectorFromString("roomsFromJSON:"), with: json)?
            .takeUnretainedValue()
        let table = try XCTUnwrap(NSClassFromString("WhosOnlineView") as? UITableView.Type).init(frame: CGRect(x: 0, y: 0, width: 285, height: 440))
        table.setValue(PentePlayer(), forKey: "player")
        table.setValue(rooms, forKey: "rooms")
        table.delegate = table as? UITableViewDelegate
        table.dataSource = table as? UITableViewDataSource
        let window = try XCTUnwrap(AppDelegate.rootNavigationController()?.view.window)
        window.addSubview(table)
        defer { table.removeFromSuperview() }
        run(0.2)
        XCTAssertEqual(overlays(in: table).filter { $0.value.isPlaying }.keys.sorted(), ["ann"])
        XCTAssertEqual(overlays(in: table).count, 1)
    }

    func testRoomEventsCarryTheEffect() throws {
        let archiver = NSKeyedArchiver(requiringSecureCoding: false)
        archiver.finishEncoding()
        let unarchiver = try NSKeyedUnarchiver(forReadingFrom: archiver.encodedData)
        unarchiver.requiresSecureCoding = false
        let room = RoomViewController(coder: unarchiver)
        room.isArena = true
        var data: [String: Any] = ["name": "ann", "gameData": [[String: AnyObject]](), "unlimitedTBGames": true]
        room.joinMainRoomEvent(event: ["player": "ann", "dsgPlayerData": data])
        run(0.05)
        XCTAssertEqual(room.playersAndTables.player(name: "ann")?.nameEffect, 0)
        data["nameEffect"] = 3
        room.joinMainRoomEvent(event: ["player": "ann", "dsgPlayerData": data])
        run(0.05)
        XCTAssertEqual(room.playersAndTables.player(name: "ann")?.nameEffect, 3)
        data["nameEffect"] = 4
        room.updatePlayerDataEvent(event: ["data": data])
        run(0.05)
        XCTAssertEqual(room.playersAndTables.player(name: "ann")?.nameEffect, 4)
    }

    func testSettingsRowIsForEveryLoggedInPlayer() throws {
        let defaults = UserDefaults.standard, before = defaults.object(forKey: "registrationSuccess")
        defaults.set(true, forKey: "registrationSuccess")
        defer { defaults.set(before, forKey: "registrationSuccess") }
        let settings = try XCTUnwrap(NSClassFromString("SettingsViewController") as? UITableViewController.Type)
        let nav = PenteNavigationViewController()
        nav.loadViewIfNeeded()
        let player = PentePlayer()
        nav.player = player
        for allowed in [false, true] {
            player.canChooseNameEffect = allowed
            let vc = settings.init(style: .grouped)
            vc.setValue("MoreSettings", forKey: "file")
            vc.setValue(nav, forKey: "navC")
            vc.beginAppearanceTransition(true, animated: false)
            vc.endAppearanceTransition()
            let titles = (0 ..< vc.tableView.numberOfSections).flatMap { section in
                (0 ..< vc.tableView.numberOfRows(inSection: section)).map {
                    vc.tableView(vc.tableView, cellForRowAt: IndexPath(row: $0, section: section)).textLabel?.text
                }
            }
            XCTAssertTrue(titles.contains("Change my name color"), "\(titles)")
            XCTAssertTrue(titles.contains("Name effect"), "\(allowed): \(titles)")
            // The switch to play them anyway is for everyone, but only where the device reduces motion.
            XCTAssertEqual(titles.contains("Name effects despite Reduce Motion"), UIAccessibility.isReduceMotionEnabled)
        }
    }
}
