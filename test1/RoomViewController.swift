//
//  RoomViewController.swift
//  penteLive
//
//  Created by rainwolf on 01/12/2016.
//  Copyright © 2016 Triade. All rights reserved.
//

import AudioToolbox
import UIKit

class PlayerTableCell: UITableViewCell {
    override func layoutSubviews() {
        super.layoutSubviews()
        frame.size.height = 44
        if (imageView?.image) != nil {
            //            let height = image.size.height
            //            let width = image.size.width
            //            var itemSize: CGSize
            //            if height < width {
            //                itemSize = CGSize(width: 44, height: 44*height/width)
            //            } else {
            //                itemSize = CGSize(width: 44*width/height, height: 44)
            //            }
            //            UIGraphicsBeginImageContextWithOptions(itemSize, false, 0.0)
            //            let imageRect = CGRect(x: 0.0, y: 0.0, width: itemSize.width, height: itemSize.height)
            //            imageView?.image!.draw(in: imageRect)
            //            imageView?.image! = UIGraphicsGetImageFromCurrentImageContext()!
            //            UIGraphicsEndImageContext()
            imageView?.frame = CGRect(x: 10, y: 0, width: 44, height: 44)
            imageView?.contentMode = .scaleAspectFit
            var frame = textLabel?.frame
            frame?.origin.x = (imageView?.frame.origin.x)! + 54
            textLabel?.frame = frame!
        }
    }
}

@objc class RoomViewController: UIViewController, UITableViewDelegate, UITableViewDataSource, UITextFieldDelegate {
    @objc var room: GameRoom
    var socket: PenteLiveSocket!
    var segmentControl = UISegmentedControl(items: [NSLocalizedString("players", comment: ""), NSLocalizedString("tables", comment: "")])
    var playersAndTables = TablesAndPlayer()
    let nameEffects = NameEffects()
    var tableView: UITableView = .init()
    var textView: UITextView = .init()
    var textField = UITextField()
    var me: String = ""
    var tableViewController: TableViewController?
    var invitationAlertController: UIAlertController?
    var newplayerSndID: SystemSoundID!
    var invitationSndID: SystemSoundID!
    var newMoveSndID: SystemSoundID!
    @objc var pentePlayer: PentePlayer?
    var wantsToSeeAvatars = UserDefaults.standard.bool(forKey: "wantToSeeAvatars")
    let playSounds = !UserDefaults.standard.bool(forKey: "inAppSoundsOff")
    var playerNamesArray: [String] = []
    var isArena: Bool = false
    // Main thread only.
    var isKid = false
    var setupView: ArenaTableSetupView?
    // Requester lobby state (spec C3). Main thread only.
    var arenaMyRequests = ArenaMyRequestsModel()

    
    private let lockView = UIImageView(image: UIImage(named: "lock"))
    
    override init(nibName nibNameOrNil: String?, bundle nibBundleOrNil: Bundle?) {
        room = GameRoom(name: "Arena", port: 15999)
        isArena = true
        super.init(nibName: nibNameOrNil, bundle: nibBundleOrNil)
        initerface(room: room)
    }
    
    init(room: GameRoom) {
        self.room = room
        if room.name.lowercased().contains("arena") {
            isArena = true
        }
        super.init(nibName: nil, bundle: nil)
        initerface(room: room)
    }
    
    func initerface(room: GameRoom) {
        tableView.delegate = self
        tableView.dataSource = self
        tableView.tableHeaderView = isArena ? UISegmentedControl(items: [NSLocalizedString("tables", comment: "")]) : segmentControl
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 44.0
        segmentControl.selectedSegmentIndex = 0
        segmentControl.addTarget(tableView, action: #selector(tableView.reloadData), for: UIControl.Event.valueChanged)
        view.addSubview(tableView)
        if !isArena {
            textView.layer.borderWidth = 2.0
            textView.layer.cornerRadius = 2.0
            textView.isEditable = false
            textView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(enterText)))
            view.addSubview(textView)
            textField.delegate = self
            textField.layer.borderWidth = 1.0
            textField.layer.cornerRadius = 1.0
            textField.returnKeyType = .send
            textField.backgroundColor = UIColor.white
            view.addSubview(textField)
        } else {
//            adjust the tableView frame to reach the bottom of the screen
            tableView.frame.size.height = tableView.frame.size.height * 3 / 2
        }
        navigationItem.title = room.name
        
        if isArena {
            navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: UIBarButtonItem.SystemItem.add, target: self, action: #selector(createArenaTable))
        } else {
            navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: UIBarButtonItem.SystemItem.add, target: self, action: #selector(createTable))
        }
        var sndPath = Bundle.main.path(forResource: "newplayer", ofType: "caf")
        var url = URL(fileURLWithPath: sndPath!)
        var sndID: SystemSoundID = 0
        AudioServicesCreateSystemSoundID(url as CFURL, &sndID)
        newplayerSndID = sndID
        sndPath = Bundle.main.path(forResource: "newplayer", ofType: "caf")
        url = URL(fileURLWithPath: sndPath!)
        sndID = 0
        AudioServicesCreateSystemSoundID(url as CFURL, &sndID)
        invitationSndID = sndID
        sndPath = Bundle.main.path(forResource: "penteLiveNotificationSound", ofType: "caf")
        url = URL(fileURLWithPath: sndPath!)
        sndID = 0
        AudioServicesCreateSystemSoundID(url as CFURL, &sndID)
        newMoveSndID = sndID
        //        if development {
        //            me = "iostest"
        //        }

        if development {
            socket = PenteLiveSocket(server: "localhost", port: room.port, room: self)
            //            socket = PenteLiveSocket(server: "localhost", port: room.port, room: self)
        } else {
            socket = PenteLiveSocket(server: "pente.org", port: room.port, room: self)
        }
    }
    
    required init(coder aDecoder: NSCoder) {
        room = GameRoom()
        super.init(coder: aDecoder)!
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()

        var bottomOffset: CGFloat = 0
        if UIDevice.current.userInterfaceIdiom == .phone, Int(UIScreen.main.nativeBounds.size.height) == 2436 {
            bottomOffset = 34.0
        }
        // Do any additional setup after loading the view.
        var frame = view.frame
        frame.size.height = (frame.size.height - bottomOffset) * 2 / 3
        tableView.frame = frame
        frame.origin.y = frame.origin.y + frame.size.height
        frame.size.height = (view.frame.size.height - bottomOffset) * 1 / 3
        textView.frame = frame
        frame.origin.y = frame.origin.y + frame.size.height
        frame.size.height = 40
        textField.frame = frame
    }
    
    override func willMove(toParent parent: UIViewController?) {
        super.willMove(toParent: parent)
        if parent == nil {
            // The back button was pressed or interactive gesture used
            print("leaving")
            //            let eventDictionary = ["dsgExitMainRoomEvent":["player":UserDefaults.standard.string(forKey: "username")!,"booted":false, "time":0]]
            //            socket.sendEvent(eventDictionary: eventDictionary)
            //            let url = URL(string: "https://\(socket.server)/gameServer/bootMeMobile.jsp")
            //            let session = URLSession.shared
            //            _ = session.dataTask(with: url as URL!, completionHandler: { (data: Data?, response: URLResponse?, error: Error?) in
            //                if error == nil {
            //                    self.socket.disconnect()
            //                }
            //            }).resume()
            socket.disconnect()
        }
    }
    
    override func viewDidAppear(_: Bool) {
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillShowHide), name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
        
        tableViewController = nil
        // Seed `me` before the arena table is described. `me` is otherwise only assigned in
        // loginEvent(), which arrives asynchronously over the socket, so on the first
        // viewDidAppear it is still "" — and "".hasPrefix("guest") is false, which made the
        // rated check below always say "rated" and passed an empty player name to the setup
        // view. pentePlayer is injected by the presenting controller and is available here.
        me = pentePlayer?.playerName ?? "guest"
        if isArena {
            let data: [String: Any] = ["game": 1, "timed": true, "initialMinutes": 5, "incrementalSeconds": 1, "rated": me.hasPrefix("guest") ? false : true, "playAs": 1]
            setupView = ArenaTableSetupView(data: data, socket: socket, me: me)
        }
    }
    
    override func viewDidDisappear(_: Bool) {
        NotificationCenter.default.removeObserver(self)
    }
    
    override func didReceiveMemoryWarning() {
        super.didReceiveMemoryWarning()
        // Dispose of any resources that can be recreated.
    }
    
    func numberOfSections(in _: UITableView) -> Int {
        return 1
    }
    
    private var displayedTableKeys: [Int] {
        let keys = Array(playersAndTables.tables.keys)
        // Guest users should not see rated tables.
        let isGuest = me.lowercased().hasPrefix("guest")
        return keys.filter {
            guard let table = playersAndTables.tables[$0] else { return false }
            if isGuest && table.rated { return false }
            // Arena only shows open (single-player) tables.
            if isArena && table.players.count != 1 { return false }
            return true
        }
    }

    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int {
        if isArena {
            segmentControl.setTitle("\(NSLocalizedString("tables", comment: "")) (\(displayedTableKeys.count))", forSegmentAt: 0)
        } else {
            segmentControl.setTitle("\(NSLocalizedString("players", comment: "")) (\(playersAndTables.players.count))", forSegmentAt: 0)
            segmentControl.setTitle("\(NSLocalizedString("tables", comment: "")) (\(playersAndTables.tables.count))", forSegmentAt: 1)
        }
        if segmentControl.selectedSegmentIndex == 0 && !isArena{
            return playersAndTables.players.count
        } else {
            return displayedTableKeys.count
        }
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if segmentControl.selectedSegmentIndex == 0 && !isArena {
            let cell = tableView.dequeueReusableCell(withIdentifier: "playerCell") ?? PlayerTableCell(style: .value1, reuseIdentifier: "playerCell")
            let player = playersAndTables.players[playerNamesArray[indexPath.row]]!
            cell.textLabel?.textAlignment = .center
            
            cell.textLabel?.font = UIFont(name: "HelveticaNeue", size: 16)
            cell.textLabel?.attributedText = player.getNameString()
            nameEffects.bind(cell.textLabel, name: player.name, row: nil, effect: player.nameEffect, hasColor: player.subscriber && player.hasColor)
            cell.textLabel?.numberOfLines = 0
            cell.detailTextLabel?.attributedText = player.getRatingString(game: 1)
            cell.selectionStyle = .none
            if wantsToSeeAvatars {
                if let image = pentePlayer?.avatars.object(forKey: player.name) as? UIImage {
                    cell.imageView?.image = image
                } else {
                    cell.imageView?.image = nil
                }
            } else {
                cell.imageView?.image = nil
            }
            return cell
        } else {
            let cell = tableView.dequeueReusableCell(withIdentifier: "tableCell") ?? UITableViewCell(style: .default, reuseIdentifier: "tableCell")
            let table = playersAndTables.tables[displayedTableKeys[indexPath.row]]!
            cell.textLabel?.attributedText = table.makeAttributedString()
            cell.textLabel?.numberOfLines = 0
            cell.backgroundColor = table.gameColor()
            if isArena && arenaMyRequests.isAwaiting(table.table) {
                let spinner = UIActivityIndicatorView(style: .medium)
                spinner.startAnimating()
                cell.accessoryView = spinner
            } else if isArena && arenaMyRequests.isRequested(table.table) {
                cell.accessoryView = arenaRequestedMark()
            } else if table.open {
                cell.accessoryView = nil
                cell.accessoryType = .disclosureIndicator
            } else {
                cell.accessoryView = lockView
            }
            cell.selectionStyle = .none
            cell.imageView?.image = nil
            return cell
        }
    }
    
    func tableView(_: UITableView, willDisplay cell: UITableViewCell, forRowAt _: IndexPath) {
        nameEffects.willDisplay(cell.textLabel)
    }

    func tableView(_: UITableView, didEndDisplaying cell: UITableViewCell, forRowAt _: IndexPath) {
        nameEffects.didEndDisplaying(cell.textLabel)
    }

    func tableView(_: UITableView, didSelectRowAt indexPath: IndexPath) {
        if isArena {
            arenaTableTapped(tableId: displayedTableKeys[indexPath.row])
        } else if segmentControl.selectedSegmentIndex == 1 {
            let table = playersAndTables.tables[displayedTableKeys[indexPath.row]]!
            if table.open {
                let eventDictionary = ["dsgJoinTableEvent": ["table": table.table, "time": 0]]
                socket.sendEvent(eventDictionary: eventDictionary)
            }
        }
    }

    // Spec C3: an unmarked table sends one request (further taps wait for the server's
    // dsgArenaMyRequestsEvent); a marked table asks before withdrawing.
    private func arenaTableTapped(tableId: Int) {
        guard let table = playersAndTables.tables[tableId], table.open else { return }
        switch arenaMyRequests.tap(table: tableId) {
        case .ignore:
            return
        case .request:
            socket.sendEvent(eventDictionary: ArenaOutbound.requestJoin(table: tableId))
            tableView.reloadData()
        case .confirmWithdraw:
            confirmArenaWithdraw(tableId: tableId)
        }
    }

    private func confirmArenaWithdraw(tableId: Int) {
        // .alert needs no popover anchor, so it presents the same on iPhone and iPad.
        let alert = UIAlertController(title: nil, message: ArenaText.withdrawConfirm(table: tableId), preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: NSLocalizedString("Cancel", comment: ""), style: .cancel))
        alert.addAction(UIAlertAction(title: NSLocalizedString("Withdraw", comment: "arena: withdraw a join request"), style: .destructive) { [weak self] _ in
            guard let self = self, self.arenaMyRequests.beginWithdraw(table: tableId) else { return }
            self.socket.sendEvent(eventDictionary: ArenaOutbound.withdraw(table: tableId))
            self.tableView.reloadData()
        })
        present(alert, animated: true)
    }

    private func arenaRequestedMark() -> UILabel {
        let mark = UILabel()
        mark.text = NSLocalizedString("Requested", comment: "arena lobby: you have a pending join request at this table")
        mark.font = UIFont.boldSystemFont(ofSize: 13)
        mark.textColor = .label
        mark.sizeToFit()
        return mark
    }
    
    func tableView(_: UITableView, canEditRowAt indexPath: IndexPath) -> Bool {
        if !isArena && segmentControl.selectedSegmentIndex == 0 && playerNamesArray[indexPath.row] != me {
            return true
        }
        return false
    }
    
    func tableView(_: UITableView, editingStyleForRowAt _: IndexPath) -> UITableViewCell.EditingStyle {
        return .delete
    }
    
    func tableView(_: UITableView, titleForDeleteConfirmationButtonForRowAt indexPath: IndexPath) -> String? {
        let player = playersAndTables.players[playerNamesArray[indexPath.row]]!
        if player.muted {
            return "unmute"
        } else {
            return "mute"
        }
    }
    
    func tableView(_: UITableView, commit _: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        let player = playersAndTables.players[playerNamesArray[indexPath.row]]!
        player.muted = !player.muted
    }
    
    func loginEvent(event: [String: Any]) {
        me = (event["player"] as! String)
        pentePlayer?.playerName = me
        socket.me = me
        let serverData = event["serverData"] as! [String: Any]
        let messages: [String] = serverData["loginMessages"] as! [String]
        let kid = KidMode.isKid(loginEvent: event)
        DispatchQueue.main.async {
            self.isKid = kid
            self.textField.placeholder = kid ? KidMode.chatHint : nil
            for message in messages {
                self.textView.text = "\(self.textView.text!)\(message)\n"
            }
        }
    }
    
    func joinMainRoomEvent(event: [String: Any]) {
        //        print(event)
        let playerName = event["player"] as! String
        let playerData = event["dsgPlayerData"] as! [String: Any]
        let gameData: [[String: AnyObject]] = playerData["gameData"] as! [[String: AnyObject]]
        let player = LivePlayer(name: playerName)
        var myCrown = 0
        var myKotHCrown = 0
        for singleGame in gameData {
            if (singleGame["computer"] as? String) == "N" {
                player.ratings.updateValue(Int(singleGame["rating"] as! Double), forKey: singleGame["game"] as! Int)
                let tourneyWinner = singleGame["tourneyWinner"] as! Int
                if tourneyWinner != 0 {
                    if tourneyWinner == 4 {
                        myKotHCrown = myKotHCrown + 1
                    } else if myCrown == 0 {
                        myCrown = tourneyWinner
                    } else if tourneyWinner < myCrown {
                        myCrown = tourneyWinner
                    }
                }
            }
        }
        
        if myCrown > 0 {
            player.crown = myCrown
        } else if myKotHCrown > 0 {
            player.crown = myKotHCrown + 3
        } else {
            player.crown = 0
        }
        if let colorData = (playerData["nameColor"] as? [String: AnyObject]) {
            let colorInt = colorData["value"] as! Int
            player.color = UIColorFromRGB(rgbValue: colorInt)
        } else {
            player.color = UIColor.black
        }
        //        player.color = UIColor.black
        player.subscriber = playerData["unlimitedTBGames"] as! Bool
        player.nameEffect = playerData["nameEffect"] as? Int ?? 0
        if wantsToSeeAvatars, player.subscriber {
            pentePlayer?.addUser(playerName)
        }
        DispatchQueue.main.async {
            // In an arena room, don't play the new-player sound when other players
            // join the main room. It plays instead when a request snapshot names a new
            // requester (arenaEvent) and when a player joins your table (joinTableEvent).
            if self.playSounds && !self.isArena {
                AudioServicesPlaySystemSound(self.newplayerSndID)
            }
            self.playersAndTables.addPlayer(player: player)
            self.playerNamesArray = Array(self.playersAndTables.players.keys)
            self.tableView.reloadData()
            self.addText(text: NSLocalizedString("* \(playerName) has joined the main room", comment: ""))
        }
    }
    
    func updatePlayerDataEvent(event: [String: Any]) {
        let playerData = event["data"] as! [String: Any]
        let gameData: [[String: AnyObject]] = playerData["gameData"] as! [[String: AnyObject]]
        let playerName = playerData["name"] as! String
        let player = LivePlayer(name: playerName)
        var myCrown = 0
        var myKotHCrown = 0
        for singleGame in gameData {
            if (singleGame["computer"] as! String) == "N" {
                player.ratings.updateValue(Int(singleGame["rating"] as! Double), forKey: singleGame["game"] as! Int)
                let tourneyWinner = singleGame["tourneyWinner"] as! Int
                if tourneyWinner != 0 {
                    if tourneyWinner == 4 {
                        myKotHCrown = myKotHCrown + 1
                    } else if myCrown == 0 {
                        myCrown = tourneyWinner
                    } else if tourneyWinner < myCrown {
                        myCrown = tourneyWinner
                    }
                }
            }
        }
        if myCrown > 0 {
            player.crown = myCrown
        } else if myKotHCrown > 0 {
            player.crown = myKotHCrown + 3
        } else {
            player.crown = 0
        }
        if let colorData = (playerData["nameColor"] as? [String: AnyObject]) {
            let colorInt = colorData["value"] as! Int
            player.color = UIColorFromRGB(rgbValue: colorInt)
        } else {
            player.color = UIColor.black
        }
        player.subscriber = playerData["unlimitedTBGames"] as! Bool
        player.nameEffect = playerData["nameEffect"] as? Int ?? 0
        DispatchQueue.main.async {
            self.playersAndTables.addPlayer(player: player)
            self.playerNamesArray = Array(self.playersAndTables.players.keys)
            self.tableView.reloadData()
        }
    }
    
    func exitMainRoomEvent(event: [String: Any]) {
        let playerName = event["player"] as! String
        DispatchQueue.main.async {
            self.playersAndTables.removePlayer(player: playerName)
            self.playerNamesArray = Array(self.playersAndTables.players.keys)
            self.tableView.reloadData()
            self.addText(text: NSLocalizedString("\(playerName) has left the main room", comment: ""))
        }
    }
    
    func addRoomText(event: [String: Any]) {
        let playerName = event["player"] as! String
        let text = event["text"] as! String
        // Server/system messages come from pseudo-senders (e.g. "game server") that aren't in
        // the players dict — treat an unknown sender as not-muted instead of force-unwrapping (crash).
        DispatchQueue.main.async {
            let player = self.playersAndTables.players[playerName]
            if !(player?.muted ?? false) {
                self.addText(text: "\(playerName): \(text)")
            }
        }
    }
    
    func addText(text: String) {
        textView.text = "\(textView.text!)\(text)\n"
        textView.scrollRangeToVisible(NSRange(location: textView.text.count - 1, length: 1))
    }
    
    @objc func createTable() {
        let createEvent = ["dsgJoinTableEvent": ["table": -1, "time": 0]]
        socket.sendEvent(eventDictionary: createEvent)
    }

    @objc func createArenaTable() {
        self.setupView?.frame = CGRect(x: 0, y: 0, width: 4 * self.view.frame.width / 5, height: 360)
        self.setupView?.reloadData()
        if let setupView = self.setupView {
            setupView.popoverView = PentePopover.showContentView(setupView, title: nil, at: CGPoint(x: view.bounds.size.width - 20, y: view.frame.origin.y), in: view, onDismiss: nil)
        }
    }
    
    // Arena join-request events arrive on the socket queue; every model and UI touch hops to main.
    func arenaEvent(_ inbound: ArenaInbound) {
        DispatchQueue.main.async {
            switch inbound {
            case let .joinRequests(tableId, requests):
                guard let tableViewController = self.tableViewController, tableViewController.table.table == tableId else { return }
                // Play the new-player sound when a snapshot names a new requester.
                if tableViewController.arenaJoinRequestsEvent(requests: requests), self.playSounds {
                    AudioServicesPlaySystemSound(self.newplayerSndID)
                }
            case let .myRequests(tables):
                self.arenaMyRequests.apply(tables: tables)
                self.tableView.reloadData()
            case let .requestEnded(ended):
                // NO_LONGER_AVAILABLE goes to the owner, whose request popover sits over the strip
                // below the navigation bar where a top banner slides in; show that one at the bottom.
                let position: PenteBannerPosition = ended.reason == .noLongerAvailable ? .bottom : .top
                PenteBanner.showNotification(in: self, title: ended.noticeText, subtitle: nil, image: nil, type: PenteBannerType.message, duration: TimeInterval(PenteBannerDuration.automatic.rawValue), callback: nil, buttonTitle: nil, buttonCallback: nil, at: position, canBeDismissedByUser: true)
            }
        }
    }

    func disconnected() {
        if tableViewController != nil {
            tableViewController?.disconnected()
        }
        _ = navigationController?.popViewController(animated: true)
    }
    
    func inviteTableEvent(event: [String: Any]) {
        DispatchQueue.main.async {
            let tableId = event["table"] as! Int
            //            let table = self.tables[tableId]!
            let invitingPlayer = event["player"] as! String
            let invitedPlayer = event["toInvite"] as! String
            let inviteText = event["inviteText"] as! String
            if self.playersAndTables.isHidden(tableId: tableId) {
                return
            }
            if invitedPlayer == self.me {
                let player = self.playersAndTables.players[invitingPlayer]!
                if player.muted {
                    return
                } else if self.tableViewController != nil, (self.tableViewController?.table.amIseated(i: self.me))!, self.tableViewController?.table.state.state != .notStarted {
                    let event = ["dsgInviteResponseTableEvent": ["toPlayer": invitingPlayer, "responseText": "I can 't accept your invitation because I'm currently playing. This is an automated response", "accept": false, "ignore": false, "table": tableId, "time": 0]]
                    self.socket.sendEvent(eventDictionary: event)
                } else {
                    if self.playSounds {
                        AudioServicesPlaySystemSound(self.invitationSndID)
                    }
                    self.invitationAlertController = UIAlertController(title: NSLocalizedString("\(invitingPlayer) has invited you to his table", comment: ""), message: KidMode.inviteAlertMessage(inviteText), preferredStyle: .alert)
                    if !self.isKid {
                        self.invitationAlertController?.addTextField { (textField: UITextField!) in
                            textField.placeholder = NSLocalizedString("reply message", comment: "")
                        }
                    }
                    let acceptAction = UIAlertAction(title: NSLocalizedString("accept", comment: ""), style: .default) { _ in
                        let responseText = self.invitationAlertController!.textFields?.first?.text ?? ""
                        let event = ["dsgInviteResponseTableEvent": ["toPlayer": invitingPlayer, "responseText": responseText, "accept": true, "ignore": false, "table": tableId, "time": 0]]
                        self.socket.sendEvent(eventDictionary: event)
                        if self.tableViewController != nil {
                            let leaveEvent = ["dsgExitTableEvent": ["forced": false, "table": (self.tableViewController?.table.table)!, "booted": false, "time": 0]]
                            self.socket.sendEvent(eventDictionary: leaveEvent)
                        }
                        let joinEvent = ["dsgJoinTableEvent": ["table": tableId, "time": 0]]
                        self.socket.sendEvent(eventDictionary: joinEvent)
                    }
                    self.invitationAlertController?.addAction(acceptAction)
                    let declineAction = UIAlertAction(title: NSLocalizedString("decline", comment: ""), style: .default) { _ in
                        let responseText = self.invitationAlertController!.textFields?.first?.text ?? ""
                        let event = ["dsgInviteResponseTableEvent": ["toPlayer": invitingPlayer, "responseText": responseText, "accept": false, "ignore": false, "table": tableId, "time": 0]]
                        self.socket.sendEvent(eventDictionary: event)
                    }
                    self.invitationAlertController?.addAction(declineAction)
                    let ignoreAction = UIAlertAction(title: NSLocalizedString("ignore invites from this player", comment: ""), style: .destructive) { _ in
                        let responseText = self.invitationAlertController!.textFields?.first?.text ?? ""
                        let event = ["dsgInviteResponseTableEvent": ["toPlayer": invitingPlayer, "responseText": responseText, "accept": false, "ignore": true, "table": tableId, "time": 0]]
                        self.socket.sendEvent(eventDictionary: event)
                    }
                    self.invitationAlertController?.addAction(ignoreAction)
                    if self.tableViewController == nil {
                        self.present(self.invitationAlertController!, animated: true)
                    } else {
                        self.tableViewController?.invitationAlertController = self.invitationAlertController
                        self.tableViewController?.present(self.invitationAlertController!, animated: true)
                    }
                }
            }
        }
    }
    
    func inviteResponseTableEvent(event: [String: Any]) {
        DispatchQueue.main.async {
            let toPlayer = event["toPlayer"] as! String
            if toPlayer == self.me {
                let tableId = event["table"] as! Int
                let player = event["player"] as! String
                let responseText = event["responseText"] as! String
                let accepted = event["accept"] as! Bool
                let ignoring = event["ignore"] as! Bool
                if self.tableViewController != nil, self.tableViewController?.table.table == tableId {
                    if accepted {
                        self.tableViewController?.addText(text: NSLocalizedString("* \(player) has accepted your invitation", comment: ""))
                        if responseText != "" {
                            self.tableViewController?.addText(text: NSLocalizedString("* \(player)'s response: \(responseText)", comment: ""))
                        }
                    } else {
                        self.tableViewController?.addText(text: NSLocalizedString("* \(player) has declined your invitation", comment: ""))
                        if ignoring {
                            self.tableViewController?.addText(text: NSLocalizedString("* \(player) is ignoring your invitations", comment: ""))
                        }
                        if responseText != "" {
                            self.tableViewController?.addText(text: NSLocalizedString("* \(player)'s response: \(responseText)", comment: ""))
                        }
                    }
                }
            }
        }
        
        //        {"dsgInviteResponseTableEvent":{"toPlayer":"rainwolf","responseText":"okay then","accept":true,"ignore":false,"player":"iostest","table":1,"time":1481281037855}}
    }
    
    func joinTableEvent(event: [String: Any]) {
        let tableId = event["table"] as! Int
        let playerName = event["player"] as! String
        // playersAndTables is owned by the main queue: joinMainRoomEvent adds the player there and
        // the room's table view reads it there. Joining on the socket queue raced a pending
        // room join and crashed on the missing player, so the join runs in event order on main.
        DispatchQueue.main.async {
            self.playersAndTables.joinTable(tableId: tableId, player: playerName)
            // Unknown-game (hidden) tables are never created, so there is nothing to show or enter.
            guard let table = self.playersAndTables.table(tableId: tableId) else {
                // The server seated me at a table I cannot show (it switched to an unknown game
                // first): leave it, or I stay behind as a ghost watcher.
                if playerName == self.me && self.playersAndTables.isHidden(tableId: tableId) {
                    self.sendExitTable(tableId)
                }
                return
            }
            self.tableView.reloadData()
            if playerName == self.me {
                self.tableViewController = TableViewController(table: table, socket: self.socket, tablesAndPlayers: self.playersAndTables, pente_player: self.pentePlayer!, me: self.me, isArenaTable: self.isArena, isKid: self.isKid)
                self.tableViewController?.pentePlayer = self.pentePlayer
                self.navigationController?.pushViewController(self.tableViewController!, animated: true)
            } else {
                if tableId == self.tableViewController?.table.table {
                    // Play the new-player sound when a player joins your arena table.
                    if self.playSounds && self.isArena {
                        AudioServicesPlaySystemSound(self.newplayerSndID)
                    }
                    self.tableViewController?.tableJoinEvent(event: event)
                }
            }
        }
    }
    
    func exitTableEvent(event: [String: Any]) {
        DispatchQueue.main.async {
            let tableId = event["table"] as! Int
            let playerName = event["player"] as! String
            self.playersAndTables.exitTable(tableId: tableId, player: playerName)
            self.tableView.reloadData()
            if tableId == self.tableViewController?.table.table {
                self.tableViewController?.tableExitEvent(event: event)
            }
        }
    }
    
    func changeTableEvent(event: [String: Any]) {
        let tableId = event["table"] as! Int
        DispatchQueue.main.async {
            let known = self.playersAndTables.changeTable(event: event)
            self.tableView.reloadData()
            if tableId == self.tableViewController?.table.table {
                if known {
                    self.tableViewController?.stateChanged()
                } else {
                    self.leaveTableWithUnknownGame()
                }
            }
        }
    }
    
    /// The table we are in switched to a game this build cannot render: tell the server we leave and
    /// pop the table view. The view controller is released first so the server's own exit echo does
    /// not pop the room as well.
    private func leaveTableWithUnknownGame() {
        guard let tvc = tableViewController else { return }
        tableViewController = nil
        tvc.dismissArenaJoinRequest()
        sendExitTable(tvc.table.table)
        _ = tvc.navigationController?.popViewController(animated: true)
    }

    private func sendExitTable(_ tableId: Int) {
        let leaveEvent = ["dsgExitTableEvent": ["forced": false, "table": tableId, "booted": false, "time": 0] as [String: Any]]
        socket.sendEvent(eventDictionary: leaveEvent)
    }

    func sitTableEvent(event: [String: Any]) {
        DispatchQueue.main.async {
            let tableId = event["table"] as! Int
            let playerName = event["player"] as! String
            let seat = event["seat"] as! Int
            self.playersAndTables.sitTable(tableId: tableId, player: playerName, seat: seat)
            self.tableView.reloadData()
            if tableId == self.tableViewController?.table.table {
                self.tableViewController?.stateChanged()
            }
        }
    }
    
    func standTableEvent(event: [String: Any]) {
        DispatchQueue.main.async {
            let tableId = event["table"] as! Int
            let playerName = event["player"] as! String
            self.playersAndTables.standTable(tableId: tableId, player: playerName)
            self.tableView.reloadData()
            if tableId == self.tableViewController?.table.table {
                self.tableViewController?.stateChanged()
            }
        }
    }
    
    func ownerTableEvent(event: [String: Any]) {
        DispatchQueue.main.async {
            let tableId = event["table"] as! Int
            let playerName = event["player"] as! String
            self.playersAndTables.ownerTable(tableId: tableId, player: playerName)
            self.tableView.reloadData()
            if tableId == self.tableViewController?.table.table {
                self.tableViewController?.addText(text: NSLocalizedString("\(playerName) is now owner of this table", comment: ""))
                self.tableViewController?.stateChanged()
            }
        }
    }
    
    func timerChangeTableEvent(event: [String: Any]) {
        DispatchQueue.main.async {
            let tableId = event["table"] as! Int
            let minutes = event["minutes"] as! Int
            let seconds = event["seconds"] as! Int
            var millis = 0
            if event["millis"] as? Int == nil {
                millis = (60 * minutes + seconds) * 1000
            } else {
                millis = event["millis"] as! Int
            }
            let playerName = event["player"] as! String
            self.playersAndTables.updateTimerTable(tableId: tableId, player: playerName, millis: millis)
            if tableId == self.tableViewController?.table.table {
                self.tableViewController?.stateChanged()
            }
        }
    }
    
    func gameStateTableEvent(event: [String: Any]) {
        DispatchQueue.main.async {
            let tableId = event["table"] as! Int
            let gameState = event["state"] as! Int
            self.playersAndTables.gameStateChange(tableId: tableId, state: GameState.State(rawValue: gameState)!)
            if tableId == self.tableViewController?.table.table {
                self.tableViewController?.stateChanged()
                self.tableViewController?.gameStateChanged()
                // Rejoin: surface an in-flight draw offer carried on the game-state snapshot.
                if let drawOfferedBy = event["drawOfferedBy"] as? String {
                    if drawOfferedBy == self.me {
                        self.tableViewController?.addText(text: NSLocalizedString("* draw offer pending *", comment: ""))
                    } else {
                        self.tableViewController?.drawOffered(player: drawOfferedBy)
                    }
                }
                //                if gameState == 4 {
                //                    if let winner = event["winner"] as? String {
                //                        self.tableViewController?.addText(text: NSLocalizedString("\(winner) wins game 1 of the set. Server swapped your seats for the 2nd game.", comment: ""))
                //                    }
                //                }
                if let message = event["changeText"] as? String {
                    self.tableViewController?.addText(text: "* \(message) *")
                }
            }
        }
    }
    
    /// The cue that it is now someone's turn at the open table. Used by the move event and by
    /// every swap choice that hands the turn over without placing a stone. Kept in one place so
    /// the mute check cannot drift between the two.
    private func playTurnSound() {
        if playSounds {
            AudioServicesPlaySystemSound(newMoveSndID)
        }
    }

    func swapSeatsTableEvent(event: [String: Any]) {
        DispatchQueue.main.async {
            let tableId = event["table"] as! Int
            let swap = event["swap"] as! Bool
            let silent = event["silent"] as! Bool
            self.playersAndTables.swapSeats(tableId: tableId, swap: swap, silent: silent)
            if tableId == self.tableViewController?.table.table {
                self.tableViewController?.stateChanged()
                // A swap choice passes the turn without placing a stone, so no move event
                // follows. silent=true is the rejoin/state-sync marker, not a live choice.
                if !silent {
                    self.playTurnSound()
                }
            }
        }
    }

    func swap2PassTableEvent(event: [String: Any]) {
        DispatchQueue.main.async {
            let tableId = event["table"] as! Int
            let silent = event["silent"] as! Bool
            self.playersAndTables.swap2Pass(tableId: tableId, silent: silent)
            if tableId == self.tableViewController?.table.table {
                self.tableViewController?.stateChanged()
            }
        }
    }

    func renjuSwapTableEvent(event: [String: Any]) {
        DispatchQueue.main.async {
            let tableId = event["table"] as! Int
            let swap = event["swap"] as! Bool
            let move = event["move"] as! Int
            self.playersAndTables.renjuSwap(tableId: tableId, swap: swap, move: move)
            if tableId == self.tableViewController?.table.table { self.tableViewController?.stateChanged() }
        }
    }
    func renjuOffer10TableEvent(event: [String: Any]) {
        DispatchQueue.main.async {
            let tableId = event["table"] as! Int
            let moves = event["moves"] as! [Int]
            self.playersAndTables.renjuOffer10(tableId: tableId, moves: moves)
            if tableId == self.tableViewController?.table.table {
                self.tableViewController?.stateChanged()
                // The offer hands SELECTION to the opponent with no move event. This frame
                // carries no `silent` flag; the rejoin replay is recognisable only by its
                // missing `player` (ServerTable.java:649 builds it with player=nil, and the
                // server's Gson encoder omits null fields entirely).
                if event["player"] as? String != nil {
                    self.playTurnSound()
                }
            }
        }
    }
    func renjuSelect1TableEvent(event: [String: Any]) {
        DispatchQueue.main.async {
            let tableId = event["table"] as! Int
            let move = event["move"] as! Int
            self.playersAndTables.renjuSelect1(tableId: tableId, move: move)
            if tableId == self.tableViewController?.table.table { self.tableViewController?.stateChanged() }
        }
    }
    func moveErrorTableEvent(event: [String: Any]) {
        DispatchQueue.main.async {
            let tableId = event["table"] as? Int
            if tableId == self.tableViewController?.table.table {
                if self.tableViewController?.table.isRenju() == true {
                    self.tableViewController?.renjuDecisionRejected(error: event["error"] as? Int ?? 99)
                }
            }
        }
    }

    func rejectGoDeadStonesTableEvent(event: [String: Any]) {
        DispatchQueue.main.async {
            let tableId = event["table"] as! Int
            if self.playersAndTables.table(tableId: tableId) == nil {
                return
            }
            if tableId == self.tableViewController?.table.table {
                let playerName = event["player"] as! String
                self.tableViewController?.rejectDeadStones()
                self.tableViewController?.addText(text: "* \(playerName) rejected the marked dead stones, play continues *")
            }
        }
    }
    
    func undoRequestTableEvent(event: [String: Any]) {
        DispatchQueue.main.async {
            let tableId = event["table"] as! Int
            if self.playersAndTables.table(tableId: tableId) == nil {
                return
            }
            //            let table = self.tables[tableId]!
            if tableId == self.tableViewController?.table.table {
                let playerName = event["player"] as! String
                self.tableViewController?.requestUndo(player: playerName)
            }
        }
    }

    func renjuAcceptDrawTableEvent(event: [String: Any]) {
        DispatchQueue.main.async {
            let tableId = event["table"] as! Int
            if self.playersAndTables.table(tableId: tableId) == nil {
                return
            }
            if tableId == self.tableViewController?.table.table {
                let playerName = event["player"] as! String
                self.tableViewController?.drawAccepted(player: playerName)
            }
        }
    }

    func renjuRejectDrawTableEvent(event: [String: Any]) {
        DispatchQueue.main.async {
            let tableId = event["table"] as! Int
            if self.playersAndTables.table(tableId: tableId) == nil {
                return
            }
            if tableId == self.tableViewController?.table.table {
                let playerName = event["player"] as! String
                self.tableViewController?.drawRejected(player: playerName)
            }
        }
    }

    func replyUndoRequestTableEvent(event: [String: Any]) {
        DispatchQueue.main.async {
            let tableId = event["table"] as! Int
            if self.playersAndTables.table(tableId: tableId) == nil {
                return
            }
            if tableId == self.tableViewController?.table.table {
                let playerName = event["player"] as! String
                let accepted = event["accepted"] as! Bool
                self.tableViewController?.requestUndoReply(player: playerName, accepted: accepted)
            }
        }
    }
    
    func cancelRequestTableEvent(event: [String: Any]) {
        DispatchQueue.main.async {
            let tableId = event["table"] as! Int
            if self.playersAndTables.table(tableId: tableId) == nil {
                return
            }
            if tableId == self.tableViewController?.table.table {
                let playerName = event["player"] as! String
                self.tableViewController?.requestCancel(player: playerName)
            }
        }
    }
    
    func cancelRequestReplyTableEvent(event: [String: Any]) {
        DispatchQueue.main.async {
            let tableId = event["table"] as! Int
            if self.playersAndTables.table(tableId: tableId) == nil {
                return
            }
            if tableId == self.tableViewController?.table.table {
                //                let playerName = event["player"] as! String
                let accepted = event["accepted"] as! Bool
                if !accepted {
                    self.tableViewController?.addText(text: NSLocalizedString("* game cancellation declined *", comment: ""))
                }
            }
        }
    }
    
    func waitingPlayerReturnTimeUpTableEvent(event: [String: Any]) {
        DispatchQueue.main.async {
            let tableId = event["table"] as! Int
            if self.playersAndTables.table(tableId: tableId) == nil {
                return
            }
            let playerName = event["player"] as! String
            if tableId == self.tableViewController?.table.table, self.me == playerName {
                self.tableViewController?.waitingPlayerReturnTimeUp()
            }
        }
    }
    
    //    func forceCancelResignTableEvent(event: [String: Any]) {
    //        DispatchQueue.main.async {
    //            let tableId = event["table"] as! Int
    //            if self.tables[tableId] == nil {
    //                return
    //            }
    //            if tableId == self.tableViewController?.table.table {
    //                //                let playerName = event["player"] as! String
    //                let accepted = event["accepted"] as! Bool
    //                if !accepted {
    //                    self.tableViewController?.addText(text: NSLocalizedString("* game cancellation declined *", comment: ""))
    //                }
    //            }
    //        }
    //    }
    
    func moveTableEvent(event: [String: Any]) {
        let tableId = event["table"] as! Int
        //        let table = tables[tableId]!
        let move = event["move"] as! Int
        let moves = event["moves"] as! [Int]
        DispatchQueue.main.async {
            if self.playersAndTables.table(tableId: tableId) == nil {
                return
            }
            if tableId == self.tableViewController?.table.table {
                if move != 0 {
                    self.playTurnSound()
                    self.tableViewController?.addMove(move: move)
                } else {
                    self.tableViewController?.addMoves(moves: moves)
                }
                self.tableViewController?.stateChanged()
                if let offer = event["drawOffer"] as? Bool, offer,
                   let playerName = event["player"] as? String,
                   playerName != self.me {
                    self.tableViewController?.drawOffered(player: playerName)
                }
            }
        }
    }
    
    func systemMessageTableEvent(event: [String: Any]) {
        let tableId = event["table"] as! Int
        //        let table = tables[tableId]!
        let message = event["message"] as! String
        DispatchQueue.main.async {
            if self.playersAndTables.table(tableId: tableId) == nil {
                return
            }
            if tableId == self.tableViewController?.table.table {
                self.tableViewController?.addText(text: "* \(message)")
            }
        }
    }
    
    func UIColorFromRGB(rgbValue: Int) -> UIColor {
        return UIColor(
            red: CGFloat((rgbValue & 0xFF0000) >> 16) / 255.0,
            green: CGFloat((rgbValue & 0x00FF00) >> 8) / 255.0,
            blue: CGFloat(rgbValue & 0x0000FF) / 255.0,
            alpha: CGFloat(1.0)
        )
    }
    
    func addTableText(event: [String: Any]) {
        let playerName = event["player"] as! String
        let text = event["text"] as! String
        let table = event["table"] as! Int
        // Server/system messages come from pseudo-senders (e.g. "game server") that aren't in
        // the players dict — treat an unknown sender as not-muted instead of force-unwrapping (crash).
        DispatchQueue.main.async {
            let player = self.playersAndTables.players[playerName]
            if table == self.tableViewController?.table.table, !(player?.muted ?? false) {
                self.tableViewController?.addText(text: "\(playerName): \(text)")
            }
        }
    }
    
    func bootFromTableEvent(event: [String: Any]) {
        DispatchQueue.main.async {
            let table = event["table"] as! Int
            if table == self.tableViewController?.table.table {
                let bootedPlayer = event["toBoot"] as! String
                let playerName = event["player"] as! String
                if self.me == bootedPlayer {
                    PenteBanner.showNotification(in: self, title: NSLocalizedString("You were booted by \(playerName)", comment: ""), subtitle: NSLocalizedString("You can join this table again in 5 minutes", comment: ""), type: PenteBannerType.error, duration: TimeInterval(PenteBannerDuration.automatic.rawValue), canBeDismissedByUser: true)
                } else {
                    self.tableViewController?.bootEvent(player: bootedPlayer, by: playerName)
                }
            }
        }
    }
    
    func joinTableErrorEvent(event: [String: Any]) {
        let error = event["error"] as! Int
        if error == 22 {
            DispatchQueue.main.async {
                PenteBanner.showNotification(in: self, title: NSLocalizedString("Error joining table", comment: ""), subtitle: NSLocalizedString("You were booted, you can join again after 5 minutes", comment: ""), type: PenteBannerType.error, duration: TimeInterval(PenteBannerDuration.automatic.rawValue), canBeDismissedByUser: true)
            }
        }
    }
    
    @objc func enterText() {
        textField.text = ""
        textField.becomeFirstResponder()
    }
    
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        if textField.text! != "" {
            let eventDictionary = ["dsgTextMainRoomEvent": ["text": textField.text!, "time": 0]]
            socket.sendEvent(eventDictionary: eventDictionary)
        }
        return false
    }
    
    @objc func keyboardWillShowHide(notification: NSNotification) {
        if invitationAlertController != nil, (invitationAlertController?.isBeingPresented)! {
            return
        }
        var bottomOffset: CGFloat = 0
        if UIDevice.current.userInterfaceIdiom == .phone, Int(UIScreen.main.nativeBounds.size.height) == 2436 {
            bottomOffset = 34.0
        }
        
        let info = notification.userInfo
        var keyboardHeight: CGFloat = 0.0
        if (info?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue.origin.y == view.frame.origin.y + view.bounds.size.height {
            keyboardHeight = 0
        } else {
            keyboardHeight = ((info?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue.height)!
        }
        //        print("keyboardWillShowHide \(keyboardHeight)")
        var frame = textView.frame
        if keyboardHeight == 0 {
            frame.origin.y = tableView.frame.origin.y + tableView.frame.size.height
        } else {
            frame.origin.y = tableView.frame.origin.y + tableView.frame.size.height - keyboardHeight - textField.frame.height + bottomOffset
        }
        textView.frame = frame
        frame = textField.frame
        if keyboardHeight == 0 {
            frame.origin.y = view.frame.height
        } else {
            frame.origin.y = view.frame.height - keyboardHeight - frame.height
        }
        textField.frame = frame
    }
}
