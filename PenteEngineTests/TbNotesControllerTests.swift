@testable import penteLive
import UIKit
import XCTest

final class TbNotesControllerTests: XCTestCase {
    final class Log {
        var fetches: [(gid: String, done: (TbNoteReply) -> Void)] = []
        var presented: [(gid: String, note: TbNote, mode: TbNoteMode)] = []
        var errors: [String] = []
        var changes = 0
        var noteChanged: ((String) -> Void)?
    }

    let edit = TbNote(note: "", canEdit: true, updated: nil)
    let lapsed = TbNote(note: "x", canEdit: false, updated: 5)
    let none = TbNote(note: "", canEdit: false, updated: nil)

    func make() -> (TbNotesController, Log) {
        let log = Log()
        let c = TbNotesController()
        c.fetch = { gid, done in log.fetches.append((gid, done)) }
        c.presentEditor = { _, gid, note, mode, changed in
            log.presented.append((gid, note, mode))
            log.noteChanged = changed
        }
        c.showError = { log.errors.append($0) }
        c.onVisibilityChange = { log.changes += 1 }
        return (c, log)
    }

    /// Loads game "1" as a player and completes the fetch so the button is visible.
    func makeVisible() -> (TbNotesController, Log) {
        let (c, log) = make()
        c.load(gameID: "1", isPlayer: true)
        log.fetches[0].done(.note(none))
        log.fetches.removeAll()
        log.changes = 0
        return (c, log)
    }

    func testNonPlayerHidesWithoutRequest() {
        let (c, log) = make()
        c.load(gameID: "1", isPlayer: false)
        c.load(gameID: nil, isPlayer: true)
        c.load(gameID: "", isPlayer: true)
        XCTAssertTrue(log.fetches.isEmpty)
        XCTAssertFalse(c.isVisible)
    }

    func testValidNoteShowsButton() {
        let (c, log) = make()
        c.load(gameID: "1", isPlayer: true)
        XCTAssertEqual(log.fetches.map { $0.gid }, ["1"])
        log.fetches[0].done(.note(none))
        XCTAssertTrue(c.isVisible)
        XCTAssertEqual(log.changes, 1)
        c.load(gameID: "1", isPlayer: true)
        log.fetches[1].done(.note(edit))
        XCTAssertTrue(c.isVisible)
        XCTAssertEqual(log.changes, 1)
    }

    func testAnyOtherLoadReplyHides() {
        let replies: [TbNoteReply] = [.invalid, .error("not_found"), .error("not_player"), .conflict(edit)]
        for reply in replies {
            let (c, log) = makeVisible()
            c.load(gameID: "1", isPlayer: true)
            log.fetches[0].done(reply)
            XCTAssertFalse(c.isVisible, "\(reply)")
        }
    }

    func testStaleLoadReplyIgnored() {
        let (c, log) = make()
        c.load(gameID: "1", isPlayer: true)
        c.load(gameID: "2", isPlayer: true)
        log.fetches[1].done(.invalid)
        log.fetches[0].done(.note(edit))
        XCTAssertFalse(c.isVisible)
    }

    func testNewGameHidesImmediately() {
        let (c, _) = makeVisible()
        XCTAssertTrue(c.isVisible)
        c.load(gameID: "2", isPlayer: true)
        XCTAssertFalse(c.isVisible)
    }

    func testResetHidesAndInvalidatesInFlight() {
        let (c, log) = make()
        c.load(gameID: "1", isPlayer: true)
        c.reset()
        log.fetches[0].done(.note(edit))
        XCTAssertFalse(c.isVisible)
    }

    func testResetBlocksOpen() {
        let (c, log) = makeVisible()
        c.reset()
        let before = log.fetches.count
        c.open(from: UIViewController(), subscribersOnly: {})
        XCTAssertEqual(log.fetches.count, before)
        XCTAssertTrue(log.presented.isEmpty)
    }

    func testOpenRoutes() {
        let cases: [(TbNote, TbNoteMode?)] = [(edit, .edit), (lapsed, .readOnly), (none, nil)]
        for (note, mode) in cases {
            let (c, log) = makeVisible()
            var subscribersOnlyCalls = 0
            c.open(from: UIViewController(), subscribersOnly: { subscribersOnlyCalls += 1 })
            XCTAssertEqual(log.fetches.map { $0.gid }, ["1"])
            log.fetches[0].done(.note(note))
            if let mode {
                XCTAssertEqual(log.presented.count, 1)
                XCTAssertEqual(log.presented[0].gid, "1")
                XCTAssertEqual(log.presented[0].note, note)
                XCTAssertEqual(log.presented[0].mode, mode)
                XCTAssertEqual(subscribersOnlyCalls, 0)
            } else {
                XCTAssertEqual(subscribersOnlyCalls, 1)
                XCTAssertTrue(log.presented.isEmpty)
            }
        }
    }

    func testOpenFailureHidesAndShowsError() {
        for reply in [TbNoteReply.invalid, .error("not_player")] {
            let (c, log) = makeVisible()
            c.open(from: UIViewController(), subscribersOnly: {})
            log.fetches[0].done(reply)
            XCTAssertFalse(c.isVisible)
            XCTAssertEqual(log.errors, ["Could not load notes. Please try again."])
        }
    }

    func testOpenIgnoresDoubleTap() {
        let (c, log) = makeVisible()
        c.open(from: UIViewController(), subscribersOnly: {})
        c.open(from: UIViewController(), subscribersOnly: {})
        XCTAssertEqual(log.fetches.count, 1)
        log.fetches[0].done(.note(edit))
        c.open(from: UIViewController(), subscribersOnly: {})
        XCTAssertEqual(log.fetches.count, 2)
    }

    func testOpenWhenHiddenDoesNothing() {
        let (c, log) = make()
        c.open(from: UIViewController(), subscribersOnly: {})
        XCTAssertTrue(log.fetches.isEmpty)
    }

    func testOpenReplyForOldGameDropped() {
        let (c, log) = makeVisible()
        c.open(from: UIViewController(), subscribersOnly: {})
        c.load(gameID: "2", isPlayer: true)
        log.fetches[0].done(.note(edit))
        XCTAssertTrue(log.presented.isEmpty)
    }

    // MARK: - hasNote (orange icon state)

    func testHasNoteFollowsLoadedNote() {
        let (c, log) = make()
        XCTAssertFalse(c.hasNote)
        c.load(gameID: "1", isPlayer: true)
        log.fetches[0].done(.note(TbNote(note: "plan", canEdit: true, updated: 1)))
        XCTAssertTrue(c.isVisible)
        XCTAssertTrue(c.hasNote)
    }

    func testWhitespaceOnlyNoteIsNotANote() {
        let (c, log) = make()
        c.load(gameID: "1", isPlayer: true)
        log.fetches[0].done(.note(TbNote(note: " \n\t ", canEdit: true, updated: 1)))
        XCTAssertFalse(c.hasNote)
    }

    func testHasNoteClearsOnNewGameResetAndFailure() {
        let (c, log) = make()
        let full = TbNote(note: "plan", canEdit: true, updated: 1)
        c.load(gameID: "1", isPlayer: true)
        log.fetches[0].done(.note(full))
        c.load(gameID: "2", isPlayer: true)
        XCTAssertFalse(c.hasNote)
        log.fetches[1].done(.note(full))
        XCTAssertTrue(c.hasNote)
        c.reset()
        XCTAssertFalse(c.hasNote)
        c.load(gameID: "3", isPlayer: true)
        log.fetches[2].done(.note(full))
        c.load(gameID: "3", isPlayer: true)
        log.fetches[3].done(.invalid)
        XCTAssertFalse(c.hasNote)
    }

    func testEditorSaveAndClearUpdateHasNote() {
        let (c, log) = makeVisible()
        XCTAssertFalse(c.hasNote)
        c.open(from: UIViewController(), subscribersOnly: {})
        log.fetches[0].done(.note(edit))
        log.changes = 0
        log.noteChanged?("my plan")
        XCTAssertTrue(c.hasNote)
        XCTAssertEqual(log.changes, 1)
        log.noteChanged?("  ")
        XCTAssertFalse(c.hasNote)
        XCTAssertEqual(log.changes, 2)
    }

    func testStaleEditorCallbackIgnoredAfterGameChange() {
        let (c, log) = makeVisible()
        c.open(from: UIViewController(), subscribersOnly: {})
        log.fetches[0].done(.note(edit))
        c.load(gameID: "2", isPlayer: true)
        log.noteChanged?("late")
        XCTAssertFalse(c.hasNote)
    }

    func testNonSubscriberWithNoteStillSeesNoteIndicator() {
        let (c, log) = makeVisible()
        c.open(from: UIViewController(), subscribersOnly: {})
        log.fetches[0].done(.note(lapsed))
        XCTAssertTrue(c.hasNote)
        XCTAssertEqual(log.presented.last?.mode, .readOnly)
    }
}
