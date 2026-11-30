import UIKit

/// Decides whether the Notes button shows for the current game and routes taps.
/// The board view controller is reused across games, so every reply is checked
/// against the game it was requested for.
@objc final class TbNotesController: NSObject {
    @objc private(set) var isVisible = false {
        didSet {
            if isVisible != oldValue {
                onVisibilityChange?()
            }
        }
    }

    /// True when the viewer's stored note is non-empty (after trimming whitespace).
    @objc private(set) var hasNote = false {
        didSet {
            if hasNote != oldValue {
                onVisibilityChange?()
            }
        }
    }

    /// Fired when the button's visibility or note state changes.
    @objc var onVisibilityChange: (() -> Void)?

    var fetch: (String, @escaping (TbNoteReply) -> Void) -> Void = TbNoteService.load
    var presentEditor: (UIViewController, String, TbNote, TbNoteMode, @escaping (String) -> Void) -> Void = {
        TbNoteViewController.present(from: $0, gid: $1, note: $2, mode: $3, onNoteChanged: $4)
    }
    var showError: (String) -> Void = { message in
        PenteAlert.show(withTitle: NSLocalizedString("Error", comment: ""),
                        message: message,
                        cancelButtonTitle: NSLocalizedString("OK", comment: ""))
    }

    private var gameID: String?
    private var token = 0
    private var opening = false

    /// Forgets the current game and invalidates in-flight replies.
    @objc func reset() {
        token += 1
        gameID = nil
        opening = false
        isVisible = false
        hasNote = false
    }

    @objc(loadWithGameID:isPlayer:)
    func load(gameID: String?, isPlayer: Bool) {
        token += 1
        if gameID != self.gameID {
            isVisible = false
            hasNote = false
            opening = false
        }
        self.gameID = gameID
        guard isPlayer, let gid = gameID, !gid.isEmpty else {
            isVisible = false
            hasNote = false
            return
        }
        let current = token
        fetch(gid) { [weak self] reply in
            guard let self, self.token == current else { return }
            if case let .note(note) = reply {
                self.hasNote = TbNotes.hasNote(note.note)
                self.isVisible = true
            } else {
                self.isVisible = false
                self.hasNote = false
            }
        }
    }

    @objc(openFrom:subscribersOnly:)
    func open(from presenter: UIViewController, subscribersOnly: @escaping () -> Void) {
        guard isVisible, !opening, let gid = gameID else { return }
        opening = true
        fetch(gid) { [weak self] reply in
            guard let self else { return }
            self.opening = false
            guard self.gameID == gid else { return }
            guard case let .note(note) = reply else {
                self.isVisible = false
                self.hasNote = false
                self.showError(NSLocalizedString("Could not load notes. Please try again.", comment: "TB notes load failure"))
                return
            }
            self.hasNote = TbNotes.hasNote(note.note)
            let changed: (String) -> Void = { [weak self] text in
                guard let self, self.gameID == gid else { return }
                self.hasNote = TbNotes.hasNote(text)
            }
            switch TbNotes.mode(for: note) {
            case .edit: self.presentEditor(presenter, gid, note, .edit, changed)
            case .readOnly: self.presentEditor(presenter, gid, note, .readOnly, changed)
            case .subscribeOnly: subscribersOnly()
            }
        }
    }
}
