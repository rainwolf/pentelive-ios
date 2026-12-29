import UIKit

/// Settings > Name effect: the choices, each playing on the player's own name.
@objc final class NameEffectViewController: UITableViewController {
    private static let titles = [NSLocalizedString("Gleam", comment: "Name effect"),
                                 NSLocalizedString("Comet", comment: "Name effect"),
                                 NSLocalizedString("Five in a row", comment: "Name effect"),
                                 NSLocalizedString("Stone drop", comment: "Name effect"),
                                 NSLocalizedString("Sparkle", comment: "Name effect"),
                                 NSLocalizedString("Colour wave", comment: "Name effect"),
                                 NSLocalizedString("No effect", comment: "Name effect")]

    private let player: PentePlayer
    private let effects = NameEffects()
    private(set) var choice: Int
    private var saving = false

    @objc init(player: PentePlayer) {
        self.player = player
        choice = Self.shownChoice(player.nameEffectChoice)
        super.init(style: .insetGrouped)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError() }

    /// Nothing picked yet (0) plays as Gleam.
    static func shownChoice(_ saved: Int) -> Int {
        (NameEffect.gleam.rawValue ... NameEffect.off).contains(saved) ? saved : NameEffect.gleam.rawValue
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = NSLocalizedString("Name effect", comment: "Name effect")
    }

    override func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int {
        Self.titles.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "effectCell") ?? UITableViewCell(style: .value1, reuseIdentifier: "effectCell")
        let effect = indexPath.row + 1
        let me = LivePlayer(name: player.playerName ?? "")
        me.color = player.myColor
        me.subscriber = me.hasColor
        cell.textLabel?.attributedText = me.getNameString()
        cell.detailTextLabel?.text = Self.titles[indexPath.row]
        cell.accessoryType = effect == choice ? .checkmark : .none
        effects.bind(cell.textLabel, name: me.name, row: "\(effect)", effect: effect, hasColor: true)
        return cell
    }

    override func tableView(_: UITableView, willDisplay cell: UITableViewCell, forRowAt _: IndexPath) {
        effects.willDisplay(cell.textLabel)
    }

    override func tableView(_: UITableView, didEndDisplaying cell: UITableViewCell, forRowAt _: IndexPath) {
        effects.didEndDisplaying(cell.textLabel)
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        select(indexPath.row + 1)
        effects.replay(tableView.cellForRow(at: indexPath)?.textLabel)
        save()
    }

    private func select(_ effect: Int) {
        choice = effect
        for indexPath in tableView.indexPathsForVisibleRows ?? [] {
            tableView.cellForRow(at: indexPath)?.accessoryType = indexPath.row + 1 == effect ? .checkmark : .none
        }
    }

    static func saveRequest(choice: Int) -> URLRequest {
        var request = URLRequest(url: URL(string: (developmentEnabled() ? "https://localhost" : "https://www.pente.org")
                + "/gameServer/changeColor")!)
        request.httpMethod = "POST"
        request.timeoutInterval = 7.0
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data("changeNameEffect=\(choice)".utf8)
        return request
    }

    /// One request at a time, so that the last tap is what the server keeps.
    private func save() {
        guard !saving, choice != player.nameEffectChoice else { return }
        saving = true
        let sent = choice
        PenteHTTPClient.send(Self.saveRequest(choice: sent)) { _, _, error in
            self.saving = false
            if let error {
                self.select(Self.shownChoice(self.player.nameEffectChoice))
                PenteAlert.show(withTitle: NSLocalizedString("Error", comment: ""),
                                message: String(format: NSLocalizedString("Reason: %@", comment: ""), error.localizedDescription),
                                cancelButtonTitle: "OK")
                return
            }
            self.player.nameEffectChoice = sent
            self.save()
        }
    }
}
