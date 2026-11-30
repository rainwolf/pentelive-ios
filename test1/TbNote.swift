import Foundation

/// A private turn-based game note as served by `/gameServer/tb/note`.
struct TbNote: Decodable, Equatable {
    let note: String
    let canEdit: Bool
    let updated: Int64?
}

enum TbNoteReply: Equatable {
    case note(TbNote)
    case conflict(TbNote)
    case error(String)
    case invalid
}

enum TbNoteMode: Equatable {
    case edit, readOnly, subscribeOnly
}

enum TbNotes {
    static let maxLength = 2000

    private struct Reply: Decodable {
        let note: String?
        let canEdit: Bool?
        let updated: Int64?
        let error: String?

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: Keys.self)
            note = try c.decodeIfPresent(String.self, forKey: .note)
            canEdit = try c.decodeIfPresent(Bool.self, forKey: .canEdit)
            updated = try c.decodeIfPresent(Int64.self, forKey: .updated)
            error = try c.decodeIfPresent(String.self, forKey: .error)
        }

        enum Keys: String, CodingKey { case note, canEdit, updated, error }

        var asNote: TbNote? {
            guard let note = note, let canEdit = canEdit else { return nil }
            return TbNote(note: note, canEdit: canEdit, updated: updated)
        }
    }

    static func parse(_ data: Data?, status: Int?) -> TbNoteReply {
        guard let data = data, let status = status,
              let reply = try? JSONDecoder().decode(Reply.self, from: data) else { return .invalid }
        switch status {
        case 200:
            if reply.error == nil, let n = reply.asNote {
                return .note(n)
            }
            return .invalid
        case 409:
            if reply.error == "conflict", let n = reply.asNote {
                return .conflict(n)
            }
            return .invalid
        default:
            if let e = reply.error {
                return .error(e)
            }
            return .invalid
        }
    }

    static func mode(for note: TbNote) -> TbNoteMode {
        if note.canEdit {
            return .edit
        }
        return note.note.isEmpty ? .subscribeOnly : .readOnly
    }

    /// Length in UTF-16 units, which is how the server counts.
    static func length(_ text: String) -> Int {
        text.utf16.count
    }

    static func isTooLong(_ text: String) -> Bool {
        length(text) > maxLength
    }

    /// True when the stored note has anything besides whitespace.
    static func hasNote(_ text: String?) -> Bool {
        guard let text else { return false }
        return !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    static func updatedParam(_ updated: Int64?) -> String {
        updated.map { String($0) } ?? ""
    }
}
