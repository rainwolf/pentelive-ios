@testable import penteLive
import XCTest

final class TbNoteViewControllerTests: XCTestCase {
    final class SaveLog {
        var calls: [(gid: String, text: String, updated: Int64?)] = []
        var completion: ((TbNoteReply) -> Void)?
    }

    private func note(_ text: String, _ canEdit: Bool, _ updated: Int64?) -> TbNote {
        TbNote(note: text, canEdit: canEdit, updated: updated)
    }

    private func make(_ note: TbNote, _ mode: TbNoteMode) -> (TbNoteViewController, SaveLog) {
        let log = SaveLog()
        let vc = TbNoteViewController(gid: "g", note: note, mode: mode) { gid, text, updated, completion in
            log.calls.append((gid, text, updated))
            log.completion = completion
        }
        vc.loadViewIfNeeded()
        return (vc, log)
    }

    private func type(_ vc: TbNoteViewController, _ s: String) {
        vc.textView.text = s
        vc.textViewDidChange(vc.textView)
    }

    func testEditModeLayout() {
        let (vc, _) = make(note("abc", true, 5), .edit)
        XCTAssertEqual(vc.textView.text, "abc")
        XCTAssertTrue(vc.textView.isEditable)
        XCTAssertNotNil(vc.saveItem)
        XCTAssertEqual(vc.saveItem?.isEnabled, false)
        XCTAssertTrue(vc.renewButton.isHidden)
        XCTAssertTrue(vc.conflictView.isHidden)
        XCTAssertEqual(vc.counterLabel.text, "3 / 2000")
        XCTAssertEqual(vc.title, "Private notes")
    }

    func testReadOnlyLayout() {
        let (vc, _) = make(note("x", false, 5), .readOnly)
        XCTAssertFalse(vc.textView.isEditable)
        XCTAssertTrue(vc.textView.isSelectable)
        XCTAssertNil(vc.navigationItem.rightBarButtonItem)
        XCTAssertFalse(vc.renewButton.isHidden)
    }

    func testSaveSendsLoadedUpdated() {
        let (vc, log) = make(note("a", true, 5), .edit)
        type(vc, "new")
        XCTAssertEqual(vc.saveItem?.isEnabled, true)
        vc.saveTapped()
        XCTAssertEqual(log.calls.count, 1)
        XCTAssertEqual(log.calls[0].gid, "g")
        XCTAssertEqual(log.calls[0].text, "new")
        XCTAssertEqual(log.calls[0].updated, 5)
        XCTAssertEqual(vc.saveItem?.isEnabled, false)
        log.completion?(.note(note("new", true, 6)))
        XCTAssertEqual(vc.statusLabel.text, "Saved")
        XCTAssertFalse(vc.isDirty)
        XCTAssertEqual(vc.serverUpdated, 6)
        type(vc, "newer")
        vc.saveTapped()
        XCTAssertEqual(log.calls.count, 2)
        XCTAssertEqual(log.calls[1].updated, 6)
    }

    func testPlaceholderShownOnlyWhenEmpty() {
        let (vc, _) = make(note("", true, nil), .edit)
        XCTAssertFalse(vc.placeholderLabel.isHidden)
        XCTAssertFalse(vc.placeholderLabel.text?.isEmpty ?? true)
        type(vc, "x")
        XCTAssertTrue(vc.placeholderLabel.isHidden)
        type(vc, "")
        XCTAssertFalse(vc.placeholderLabel.isHidden)
        let (full, _) = make(note("abc", true, 1), .edit)
        XCTAssertTrue(full.placeholderLabel.isHidden)
    }

    func testSaveAndConflictReportStoredText() {
        let (vc, log) = make(note("a", true, 5), .edit)
        var reported: [String] = []
        vc.onNoteChanged = { reported.append($0) }
        type(vc, "new")
        vc.saveTapped()
        log.completion?(.note(note("new", true, 6)))
        type(vc, "")
        vc.saveTapped()
        log.completion?(.note(note("", true, 7)))
        type(vc, "mine")
        vc.saveTapped()
        log.completion?(.conflict(note("theirs", true, 9)))
        XCTAssertEqual(reported, ["new", "", "theirs"])
    }

    private func conflicted() -> (TbNoteViewController, SaveLog) {
        let (vc, log) = make(note("a", true, 5), .edit)
        type(vc, "mine")
        vc.saveTapped()
        log.completion?(.conflict(note("theirs", true, 9)))
        return (vc, log)
    }

    func testConflictKeepsUserText() {
        let (vc, log) = conflicted()
        XCTAssertEqual(vc.textView.text, "mine")
        XCTAssertFalse(vc.conflictView.isHidden)
        XCTAssertEqual(vc.conflictTextView.text, "theirs")
        XCTAssertEqual(vc.statusLabel.text, "This note was changed on another device")
        XCTAssertEqual(vc.serverUpdated, 9)
        XCTAssertTrue(vc.isDirty)
        vc.saveTapped()
        XCTAssertEqual(log.calls.last?.updated, 9)
    }

    func testUseServerVersion() {
        let (vc, _) = conflicted()
        vc.useServerVersionTapped()
        XCTAssertEqual(vc.textView.text, "theirs")
        XCTAssertTrue(vc.conflictView.isHidden)
        XCTAssertFalse(vc.isDirty)
    }

    func testSubscribersOnlyOnSaveKeepsText() {
        let (vc, log) = make(note("a", true, 5), .edit)
        type(vc, "mine")
        vc.saveTapped()
        log.completion?(.error("subscribers_only"))
        XCTAssertEqual(vc.textView.text, "mine")
        XCTAssertEqual(vc.mode, .readOnly)
        XCTAssertFalse(vc.textView.isEditable)
        XCTAssertFalse(vc.renewButton.isHidden)
        XCTAssertNil(vc.navigationItem.rightBarButtonItem)
        XCTAssertEqual(vc.statusLabel.text, "Private notes are for subscribers.")
    }

    func testTooLongReply() {
        let (vc, log) = make(note("a", true, 5), .edit)
        type(vc, "mine")
        vc.saveTapped()
        log.completion?(.error("too_long"))
        XCTAssertEqual(vc.statusLabel.text, "Notes can be at most 2000 characters.")
        XCTAssertEqual(vc.textView.text, "mine")
        XCTAssertEqual(vc.saveItem?.isEnabled, true)
    }

    func testFailureKeepsText() {
        for reply in [TbNoteReply.invalid, .error("not_found")] {
            let (vc, log) = make(note("a", true, 5), .edit)
            type(vc, "mine")
            vc.saveTapped()
            log.completion?(reply)
            XCTAssertEqual(vc.statusLabel.text, "Could not save note. Please try again.")
            XCTAssertEqual(vc.textView.text, "mine")
            XCTAssertEqual(vc.saveItem?.isEnabled, true)
        }
    }

    func testOverLimitDisablesSave() {
        let (vc, _) = make(note("", true, nil), .edit)
        type(vc, String(repeating: "a", count: 2001))
        XCTAssertEqual(vc.saveItem?.isEnabled, false)
        XCTAssertEqual(vc.counterLabel.text, "2001 / 2000")
        type(vc, String(repeating: "😀", count: 1000))
        XCTAssertEqual(vc.saveItem?.isEnabled, true)
        XCTAssertEqual(vc.counterLabel.text, "2000 / 2000")
        type(vc, String(repeating: "😀", count: 1001))
        XCTAssertEqual(vc.saveItem?.isEnabled, false)
    }

    func testEmptySaveDeletes() {
        let (vc, log) = make(note("a", true, 5), .edit)
        type(vc, "")
        vc.saveTapped()
        XCTAssertEqual(log.calls.last?.text, "")
        XCTAssertEqual(log.calls.last?.updated, 5)
        log.completion?(.note(note("", true, nil)))
        XCTAssertNil(vc.serverUpdated)
        type(vc, "b")
        vc.saveTapped()
        XCTAssertNil(log.calls.last?.updated)
    }

    func testDirtyBlocksSwipeDismiss() {
        let (vc, log) = make(note("a", true, 5), .edit)
        let nav = UINavigationController(rootViewController: vc)
        type(vc, "b")
        XCTAssertTrue(vc.isModalInPresentation)
        XCTAssertTrue(nav.isModalInPresentation)
        let pc = UIPresentationController(presentedViewController: nav, presenting: nil)
        XCTAssertEqual(vc.presentationControllerShouldDismiss(pc), !vc.isDirty)
        vc.saveTapped()
        log.completion?(.note(note("b", true, 6)))
        XCTAssertFalse(vc.isModalInPresentation)
        XCTAssertFalse(nav.isModalInPresentation)
        XCTAssertEqual(vc.presentationControllerShouldDismiss(pc), !vc.isDirty)
    }
}
