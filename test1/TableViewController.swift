//
//  TableViewController.swift
//  penteLive
//
//  Created by rainwolf on 04/12/2016.
//  Copyright © 2016 Triade. All rights reserved.
//

import UIKit

class TableNavigationBar: UINavigationBar {
    override func layoutSubviews() {
        tintBarButtonItems()
        super.layoutSubviews()

//        for view in  {
//            if view.isKind(of: UIBarButtonItem.self) {
//                view.layoutMargins = .zero
//            }
//        }
    }

    /// V4: on iOS 26 the glass bar buttons ignore the bar's tintColor (and the
    /// UIBarButtonItem appearance proxy); only an item's own tintColor colours
    /// its glyph. Give every item without its own tint the brand green. Runs on
    /// each layout, so items a screen adds later are covered too. Earlier iOS
    /// versions still follow the bar's tintColor.
    private func tintBarButtonItems() {
        guard #available(iOS 26.0, *) else { return }
        for navItem in items ?? [] {
            // The back button is drawn from the previous item's backBarButtonItem;
            // give that item an explicit, untitled one so it can carry the tint
            // too (untitled keeps the chevron-only look of the implicit one).
            if navItem !== topItem, navItem.backBarButtonItem == nil {
                navItem.backBarButtonItem = UIBarButtonItem(title: nil, style: .plain, target: nil, action: nil)
            }
            let barItems = (navItem.leftBarButtonItems ?? []) + (navItem.rightBarButtonItems ?? [])
                + [navItem.backBarButtonItem].compactMap { $0 }
            for item in barItems where item.tintColor == nil {
                item.tintColor = PenteColors.brandGreen
            }
        }
    }
}

class TableViewController: UIViewController, UITextFieldDelegate, UIGestureRecognizerDelegate, UIPickerViewDelegate, UIPickerViewDataSource {
    var socket: PenteLiveSocket!
    var table: Table!
    let board: LiveBoard!
    let zoomedBoard: LiveBoard!
    var textView: UITextView = .init()
    var textField = UITextField()
    var me: String
    var seatsView: SeatsView!
    let playButton = UIButton()
    let renjuPassButton = UIButton()
    let renjuDrawButton = UIButton()
    var drawArmed = false
    var timer, waitTimer: Timer?
    var waitSeconds: Int = 7 * 60
    var cellSize: CGFloat = 0
    var zoomFactor: CGFloat = 3
//    var stone: LiveStone!
    var zoomedStone: LiveStone!
    let horizontalLine = LiveHorizontalLine()
    let verticalLine = LiveVerticalLine()
    var zoomedCellSize: CGFloat = 0
    var offSet: CGPoint!
    var setupView: TableSetupView?
    var arenaJoinRequestView: ArenaJoinRequestList?
    weak var arenaJoinRequestVC: UIViewController?
    var isArenaTable = false

    enum RenjuBoardMode { case idle, placing, offering, selecting }
    var renjuBoardMode: RenjuBoardMode = .idle
    var renjuPicks: [Int] = []
    // While a sent opening decision awaits its server echo, this holds the "moveCount:phase"
    // signature of that decision, so stateChanged() neither re-presents the same sheet nor clears
    // the offered candidates until the echo advances the state. Cleared when the signature changes.
    var renjuPendingSig: String? = nil
    var renjuOfferCounterLabel = UILabel()

    var waitAlertController, invitationAlertController, inviteAlertController: UIAlertController?
    var tablesAndPlayers: TablesAndPlayer!
    var invitablePlayers: [String]!
    var pentePlayer: PentePlayer!
    let isKid: Bool

    init(table: Table, socket: PenteLiveSocket, tablesAndPlayers: TablesAndPlayer, pente_player: PentePlayer, me: String, isArenaTable: Bool = false, isKid: Bool = false) {
        self.isArenaTable = isArenaTable
        self.isKid = isKid
        self.table = table
        self.socket = socket
        board = LiveBoard(table: table)
        zoomedBoard = LiveBoard(table: table)
        table.onCaptures = { [weak board, weak zoomedBoard] captures in
            board?.animateCaptures(captures)
            zoomedBoard?.animateCaptures(captures)
        }
        if isArenaTable {
            arenaJoinRequestView = ArenaJoinRequestList(socket: socket, me: me, tableAndPlayers: tablesAndPlayers, tableId: table.table, gameId: table.game)
        } else {
            setupView = TableSetupView(table: table, socket: socket, me: me)
        }
        self.tablesAndPlayers = tablesAndPlayers
        pentePlayer = pente_player
        self.me = me
        super.init(nibName: nil, bundle: nil)
        arenaJoinRequestView?.onModelChange = { [weak self] in
            self?.updateArenaJoinRequestPresentation()
        }
        edgesForExtendedLayout = []
        textView.layer.borderWidth = 2.0
        textView.layer.cornerRadius = 2.0
        textView.isEditable = false
        textView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(enterText)))
        view.addSubview(textView)
        textField.delegate = self
        textField.layer.borderWidth = 1.0
        textField.layer.cornerRadius = 1.0
        textField.returnKeyType = .send
        textField.placeholder = isKid ? KidMode.chatHint : nil
        textField.backgroundColor = UIColor.white
        view.addSubview(textField)
        playButton.setTitle(NSLocalizedString("play", comment: ""), for: .normal)
        playButton.titleLabel?.font = UIFont.boldSystemFont(ofSize: 25)
        playButton.setTitleColor(PenteColors.actionBlue, for: .normal)
        playButton.addTarget(self, action: #selector(play), for: .touchUpInside)
        renjuPassButton.setTitle(NSLocalizedString("PASS", comment: ""), for: .normal)
        renjuPassButton.titleLabel?.font = UIFont.boldSystemFont(ofSize: 20)
        renjuPassButton.setTitleColor(PenteColors.actionBlue, for: .normal)
        renjuPassButton.addTarget(self, action: #selector(renjuPass), for: .touchUpInside)
        renjuDrawButton.setTitle(NSLocalizedString("DRAW?", comment: ""), for: .normal)
        renjuDrawButton.titleLabel?.font = UIFont.boldSystemFont(ofSize: 20)
        renjuDrawButton.setTitleColor(PenteColors.actionBlue, for: .normal)
        renjuDrawButton.addTarget(self, action: #selector(toggleDrawOffer), for: .touchUpInside)

        let optionsItem = UIBarButtonItem(image: UIImage(named: "cancel"), style: .plain, target: self, action: #selector(showOptions))
        if !isArenaTable {
            let settingsItem = UIBarButtonItem(image: UIImage(named: "gamesettings"), style: .plain, target: self, action: #selector(showSettings))
            let onlineUsersItem = UIBarButtonItem(image: UIImage(named: "onlineUsers"), style: .plain, target: self, action: #selector(showPlayersOptions))
            navigationItem.setRightBarButtonItems([settingsItem,
                                                   optionsItem,
                                                   onlineUsersItem], animated: true)
        } else {
            navigationItem.setRightBarButtonItems([optionsItem], animated: true)
        }
    }

    required init(coder aDecoder: NSCoder) {
        board = LiveBoard(table: Table(table: -1))
        zoomedBoard = LiveBoard(table: Table(table: -1))
        setupView = TableSetupView(coder: aDecoder)
        tablesAndPlayers = TablesAndPlayer()
        me = "guest"
        isKid = false
        super.init(coder: aDecoder)!
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        // Do any additional setup after loading the view.
        let width = view.frame.width
        board.frame = CGRect(x: 0, y: 0, width: width, height: width)
        cellSize = CGFloat(width / 19)
        zoomedCellSize = zoomFactor * cellSize
        view.addSubview(board)
        zoomedBoard.frame = CGRect(x: 0, y: 0, width: zoomFactor * width, height: zoomFactor * width)
        view.addSubview(zoomedBoard)
        zoomedBoard.isHidden = true
        var frame = view.frame
        frame.origin.y = board.frame.origin.y + board.frame.size.height
        frame.size.height = 44
        seatsView = SeatsView(frame: frame)
        view.addSubview(seatsView)
        seatsView.seat1Label.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(sitStand(sender:))))
        seatsView.seat2Label.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(sitStand(sender:))))
        frame = playButton.frame
        frame = seatsView.ratedTimerLabel.frame
        frame.origin.y = seatsView.frame.origin.y
        playButton.frame = frame
        playButton.isHidden = true
        view.addSubview(playButton)
        // Live renju PASS + DRAW? buttons split the playButton-row slot (derived from the same
        // frame, so it scales on iPhone and iPad). Hidden until it is my post-opening renju turn.
        var renjuButtonFrame = frame
        renjuButtonFrame.size.width = frame.size.width / 2
        renjuPassButton.frame = renjuButtonFrame
        renjuButtonFrame.origin.x = frame.origin.x + frame.size.width / 2
        renjuDrawButton.frame = renjuButtonFrame
        renjuPassButton.isHidden = true
        renjuDrawButton.isHidden = true
        view.addSubview(renjuPassButton)
        view.addSubview(renjuDrawButton)
        let gestureRecognizer = UILongPressGestureRecognizer(target: self, action: #selector(boardTouch(gestureReconizer:)))
//        let gestureRecognizer = UILongPressGestureRecognizer(target: self, action: #selector(self.boardTouch))
        gestureRecognizer.minimumPressDuration = 0.05
        gestureRecognizer.delaysTouchesBegan = true
        gestureRecognizer.delegate = self
        board.addGestureRecognizer(gestureRecognizer)
        horizontalLine.frame = CGRect(x: 0, y: 0, width: width, height: 10)
        horizontalLine.center = board.center
        horizontalLine.backgroundColor = UIColor.clear
        view.addSubview(horizontalLine)
        horizontalLine.isHidden = true
        verticalLine.frame = CGRect(x: 0, y: 0, width: 10, height: width)
        verticalLine.center = board.center
        view.addSubview(verticalLine)
        verticalLine.isHidden = true
        verticalLine.backgroundColor = UIColor.clear
//        stone = LiveStone(size: cellSize)
//        self.view.addSubview(stone)
//        stone.isHidden = true
        zoomedStone = LiveStone(size: zoomedCellSize)
        zoomedStone.isHidden = true
        view.addSubview(zoomedStone)

        renjuOfferCounterLabel.textAlignment = .center
        renjuOfferCounterLabel.font = UIFont.boldSystemFont(ofSize: 17)
        renjuOfferCounterLabel.textColor = UIColor.white
        renjuOfferCounterLabel.backgroundColor = UIColor(white: 0, alpha: 0.55)
        renjuOfferCounterLabel.layer.cornerRadius = 6
        renjuOfferCounterLabel.clipsToBounds = true
        renjuOfferCounterLabel.isHidden = true
        renjuOfferCounterLabel.frame = CGRect(x: width - 80, y: width - 38, width: 72, height: 30)
        view.addSubview(renjuOfferCounterLabel)

        if !isArenaTable {
            setupView?.frame = CGRect(x: 0, y: 0, width: 4 * width / 5, height: 314)
        } else {
            arenaJoinRequestView!.frame = CGRect(x: 0, y: 0, width: 4 * width / 5, height: 214)
        }
    }

    @objc func boardTouch(gestureReconizer: UILongPressGestureRecognizer) {
        if me != table.currentPlayerName() || table.state.state != .started {
            return
        }
        let currentPoint = gestureReconizer.location(in: board)
//        print(currentPoint)
        var i = 0, j = 0

        if gestureReconizer.state == .began {
            offSet = currentPoint
            if table.isGo() {
//                stone.color = StoneColor(rawValue: 3-table.currentPlayer())!
                if table.state.goState == .markStones {
                    zoomedStone.color = StoneColor.red
                } else {
                    zoomedStone.color = StoneColor(rawValue: 3 - table.currentPlayer())!
                }
            } else {
//                stone.color = StoneColor(rawValue: table.currentPlayer())!
                zoomedStone.color = table.isRenju() ? StoneColor(rawValue: 2 - (table.moves.count % 2))! : StoneColor(rawValue: table.currentPlayer())!
            }
//            stone.setNeedsDisplay()
            zoomedStone.setNeedsDisplay()
        }
        zoomedBoard.center = CGPoint(x: offSet.x - zoomFactor * (offSet.x - board.center.x) - (currentPoint.x - offSet.x), y: offSet.y - zoomFactor * (offSet.y - board.center.y) - (currentPoint.y - offSet.y))
        let zoomedPoint = board.convert(currentPoint, to: zoomedBoard)
        i = Int(zoomedPoint.y / zoomedCellSize); j = Int(zoomedPoint.x / zoomedCellSize)
        let zoomedGridPoint = CGPoint(x: CGFloat(j) * zoomedCellSize + zoomedCellSize / 2, y: CGFloat(i) * zoomedCellSize + zoomedCellSize / 2)
        let gridPoint = zoomedBoard.convert(zoomedGridPoint, to: board)
        zoomedStone.center = gridPoint
        var center = horizontalLine.center
        center.y = gridPoint.y
        horizontalLine.center = center
        center = verticalLine.center
        center.x = gridPoint.x
        verticalLine.center = center

//        switch gestureReconizer.state {
//            case .began:
//                print("began")
//                break
//            case .changed:
//                print("changed")
//                break
//            case .ended:
//                print("ended")
//                break
//            default: break
//        }

        let hideBoard = gestureReconizer.state == .ended
        var hideStone = false
        let gridSize = table.gridSize
        if i >= 0 && i < gridSize && j >= 0 && j < gridSize {
            if table.isGo(), table.state.goState == .markStones {
                hideStone = table.abstractBoard[i][j] == 0
            } else {
                hideStone = table.abstractBoard[i][j] != 0
            }
            // During Renju white-selection only the 10 offered cells are selectable; hide the
            // zoomed ghost stone (and crosshair) elsewhere so the board reads as "pick one of these".
            if table.isRenju(), renjuBoardMode == .selecting {
                hideStone = !table.state.renju.offered.contains(i * gridSize + j)
            }
            if hideBoard, !hideStone {
//                stone.isHidden = false
//                stone.center = CGPoint(x: CGFloat(j)*cellSize + cellSize/2, y: CGFloat(i)*cellSize+cellSize/2)
                if !((currentPoint.x <= 0) || (currentPoint.x >= board.bounds.size.width) || (currentPoint.y <= 0) || (currentPoint.y >= board.bounds.size.height)) {
                    let idx = i * gridSize + j
                    if table.isRenju() && renjuBoardMode != .idle {
                        switch renjuBoardMode {
                        case .placing:
                            if withinRenjuBox(idx, radius: renjuBoxRadius(table.moves.count)) {
                                sendRenjuSwap(swap: false, move: idx)
                                renjuPendingSig = renjuSig()
                                renjuBoardMode = .idle
                            }
                        case .offering:
                            if table.stone(at: idx) == 0 {
                                let stab = RenjuLiveSymmetry.stabilizer({ self.table.stone(at: $0) })
                                if let removeIdx = renjuPicks.firstIndex(of: idx) {
                                    renjuPicks.remove(at: removeIdx)
                                } else if !RenjuLiveSymmetry.isOfferDup(idx, offers: renjuPicks, stab: stab) {
                                    renjuPicks.append(idx)
                                }
                                board.renjuCandidateColor = 2 - (table.moves.count % 2)
                                zoomedBoard.renjuCandidateColor = 2 - (table.moves.count % 2)
                                board.renjuCandidates = renjuPicks
                                zoomedBoard.renjuCandidates = renjuPicks
                                renjuOfferCounterLabel.text = "\(renjuPicks.count)/10"
                                renjuOfferCounterLabel.isHidden = false
                                if renjuPicks.count == 10 {
                                    // Keep the 10 candidates visible (don't clear) — they persist
                                    // through SELECTION; stateChanged reaffirms them on the echo.
                                    sendRenjuOffer10(moves: renjuPicks)
                                    renjuPendingSig = renjuSig()
                                    renjuBoardMode = .idle
                                    renjuPicks = []
                                    renjuOfferCounterLabel.isHidden = true
                                }
                            }
                        case .selecting:
                            if table.state.renju.offered.contains(idx) {
                                sendRenjuSelect1(move: idx)
                                renjuPendingSig = renjuSig()
                                renjuBoardMode = .idle
                                // Candidates stay (phase-driven) until the move-5 echo completes
                                // the opening, then the display logic clears them.
                            }
                        case .idle:
                            break
                        }
                    } else if table.isRenju() && renjuBoxRadius(table.moves.count) > 0 {
                        if withinRenjuBox(idx, radius: renjuBoxRadius(table.moves.count)) {
                            sendMove(move: idx)
                        }
                    } else {
                        sendMove(move: idx, drawOffer: drawArmed)
                        setDrawArmed(false)
                    }
                }
            } else {
//                stone.isHidden = true
            }
        }
        horizontalLine.isHidden = hideBoard || hideStone
        verticalLine.isHidden = hideBoard || hideStone
        zoomedStone.isHidden = hideBoard || hideStone
        zoomedBoard.isHidden = hideBoard
    }

    override func didReceiveMemoryWarning() {
        super.didReceiveMemoryWarning()
        // Dispose of any resources that can be recreated.
    }

    @objc func backToMainRoom(sender _: UIBarButtonItem) {
        exitTable()
    }

    @objc func exitTableFromArena() {
        dismissArenaJoinRequest()
        exitTable()
    }

    func exitTable() {
        if table.state.state == GameState.State.started {
            return
        }
        print("leaving table")
        let eventDictionary = ["dsgExitTableEvent": ["forced": false, "table": table.table, "booted": false, "time": 0] as [String: Any]]
        socket.sendEvent(eventDictionary: eventDictionary)
    }

    func disconnected() {
        _ = navigationController?.popViewController(animated: true)
    }

//    override func willMove(toParentViewController parent: UIViewController?) {
//        if table.state.state == GameState.State.started {
//            return
//        }
//        super.willMove(toParentViewController: parent)
//        if parent == nil {
//            // The back button was pressed or interactive gesture used
//            print("leaving table")
//            let eventDictionary = ["dsgExitTableEvent":["forced":false,"table":table.table,"booted":false, "time":0]]
//            socket.sendEvent(eventDictionary: eventDictionary)
//        }
//    }
    override func viewDidAppear(_: Bool) {
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillShowHide), name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
        var bottomOffset: CGFloat = 0
        if UIDevice.current.userInterfaceIdiom == .phone, Int(UIScreen.main.nativeBounds.size.height) == 2436 {
            bottomOffset = 34.0
        }
        var frame = seatsView.frame
        frame.origin.y = frame.origin.y + frame.size.height
        frame.size.height = view.frame.size.height - board.frame.size.height - seatsView.frame.size.height - bottomOffset
        textView.frame = frame
        frame.origin.y = view.frame.size.height
        frame.size.height = 40
        textField.frame = frame
        let backBtn = UIBarButtonItem(title: NSLocalizedString("Exit", comment: ""), style: UIBarButtonItem.Style.plain, target: self, action: #selector(backToMainRoom))
        navigationItem.leftBarButtonItem = backBtn
        updateArenaJoinRequestPresentation()
    }

    private var arenaPresentRetryScheduled = false

    /// Shows the request popover while the owner's list has rows and hides it when the
    /// list is empty (spec C2). Safe to call any number of times.
    func updateArenaJoinRequestPresentation() {
        guard isArenaTable, let requestView = arenaJoinRequestView else { return }
        // isViewLoaded first: a snapshot can arrive before the view loads, and view.window would load it.
        let step = ArenaJoinRequestListModel.popoverStep(hasRows: requestView.model.isVisible,
                                                         isPresented: arenaJoinRequestVC != nil,
                                                         isOnScreen: isViewLoaded && view.window != nil,
                                                         isAnotherPresentationUp: isViewLoaded && presentedViewController != nil)
        switch step {
        case .nothing:
            return
        case .dismiss:
            arenaJoinRequestVC?.dismiss(animated: true)
            arenaJoinRequestVC = nil
        case .retryLater:
            // Another sheet, or our own popover's dismissal, is still up: try again shortly.
            guard !arenaPresentRetryScheduled else { return }
            arenaPresentRetryScheduled = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.arenaPresentRetryScheduled = false
                self?.updateArenaJoinRequestPresentation()
            }
        case .present:
            presentArenaJoinRequest(requestView)
        }
    }

    /// Anchor at the board's top-right. Recomputed on rotation (popoverPresentationController(_:willRepositionPopoverTo:in:)).
    func arenaJoinRequestSourceRect() -> CGRect {
        return CGRect(x: view.bounds.size.width - 20, y: board.frame.origin.y, width: 0, height: 0)
    }

    private func presentArenaJoinRequest(_ requestView: ArenaJoinRequestList) {
        // Capped so the popover does not stretch across an iPad screen.
        let contentWidth = min(4 * view.frame.width / 5, 420)
        let contentHeight: CGFloat = 214
        let buttonHeight: CGFloat = 44

        let requestVC = UIViewController()
        requestVC.preferredContentSize = CGSize(width: contentWidth, height: contentHeight)
        let exitButton = UIButton(type: .system)
        exitButton.setTitle(NSLocalizedString("Exit Table", comment: ""), for: .normal)
        exitButton.setTitleColor(.red, for: .normal)
        exitButton.titleLabel?.font = UIFont.boldSystemFont(ofSize: 22)
        exitButton.addTarget(self, action: #selector(exitTableFromArena), for: .touchUpInside)
        ArenaJoinRequestList.layOutPopoverContent(list: requestView, overlay: requestView.freezeOverlay, footer: exitButton,
                                                  footerHeight: buttonHeight, in: requestVC.view)

        requestVC.modalPresentationStyle = .popover
        requestVC.isModalInPresentation = true
        if let popover = requestVC.popoverPresentationController {
            popover.delegate = self
            popover.sourceView = view
            popover.sourceRect = arenaJoinRequestSourceRect()
            popover.permittedArrowDirections = .up
        }
        arenaJoinRequestVC = requestVC
        // Presenting can come after the opening freeze ended (retried or deferred to viewDidAppear):
        // freeze again so no row is tappable the instant it appears (ruling: present = freeze start).
        requestView.model.freezeForPresenting()
        present(requestVC, animated: true)
    }

    func dismissArenaJoinRequest() {
        arenaJoinRequestView?.model.reset()
        updateArenaJoinRequestPresentation()
    }
    
    override func viewDidDisappear(_: Bool) {
        NotificationCenter.default.removeObserver(self)
    }

    @objc func showSettings() {
        if me == table.owner, table.state.state == .notStarted {
            setupView?.reloadData()
            if let setupView = setupView {
                PentePopover.showContentView(setupView, title: nil, at: CGPoint(x: view.bounds.size.width - 20, y: board.frame.origin.y), in: view, onDismiss: nil)
            }
        }
    }

    func showScore() {
        table.getTerritories()
        board.goDeadStones = table.goDeadStonesByPlayer; zoomedBoard.goDeadStones = table.goDeadStonesByPlayer
        board.goTerritory = table.goTerritoryByPlayer; zoomedBoard.goTerritory = table.goTerritoryByPlayer
        board.setNeedsDisplay(); zoomedBoard.setNeedsDisplay()

        PenteBanner.showNotification(in: self, title: "score", subtitle: table.getGoScoreString(), image: nil, type: PenteBannerType.message, duration: TimeInterval(PenteBannerDuration.endless.rawValue), callback: {
            PenteBanner.dismissActiveNotification()
            if self.table.state.goState == .play {
                self.board.clearGoStructures(); self.zoomedBoard.clearGoStructures()
                self.board.setNeedsDisplay(); self.zoomedBoard.setNeedsDisplay()
            }
        }, buttonTitle: NSLocalizedString("dismiss", comment: ""), buttonCallback: {
            PenteBanner.dismissActiveNotification()
            if self.table.state.goState == .play {
                self.board.clearGoStructures(); self.zoomedBoard.clearGoStructures()
                self.board.setNeedsDisplay(); self.zoomedBoard.setNeedsDisplay()
            }
        }, at: PenteBannerPosition.bottom, canBeDismissedByUser: true)
    }

    @objc func showOptions() {
        if table.state.state == .started, table.amIseated(i: me) {
            let alertController = UIAlertController(title: nil, message: nil, preferredStyle: .actionSheet)

            if table.isGo() {
                let scoreAction = UIAlertAction(title: NSLocalizedString("score Go game", comment: ""), style: .default) { _ in
                    self.showScore()
                }
                alertController.addAction(scoreAction)
            }
            if table.currentPlayerName() != me || (table.state.goState == .markStones && table.currentPlayerName() == me) {
                let undoAction = UIAlertAction(title: NSLocalizedString("request undo", comment: ""), style: .default) { _ in
                    let event = ["dsgUndoRequestTableEvent": ["player": self.me, "table": self.table.table, "time": 0] as [String: Any]]
                    self.socket.sendEvent(eventDictionary: event)
                }
                alertController.addAction(undoAction)
            }
            let cancelAction = UIAlertAction(title: NSLocalizedString("request game/set cancellation", comment: ""), style: .default) { _ in
                let event = ["dsgCancelRequestTableEvent": ["player": self.me, "table": self.table.table, "time": 0] as [String: Any]]
                self.socket.sendEvent(eventDictionary: event)
            }
            alertController.addAction(cancelAction)
            let resignAction = UIAlertAction(title: NSLocalizedString("resign game", comment: ""), style: .destructive) { _ in
                self.confirmResign()
            }
            alertController.addAction(resignAction)
            let dismissAction = UIAlertAction(title: NSLocalizedString("dismiss", comment: ""), style: .cancel) { _ in
            }
            alertController.addAction(dismissAction)
            if let popoverController = alertController.popoverPresentationController {
                popoverController.barButtonItem = navigationItem.rightBarButtonItems?[isArenaTable ? 0 : 1]
            }
//            self.presentViewController(alertController, animated: true, completion: nil)
            present(alertController, animated: true)
//            print("kitten")
        }
    }

    /// X7: resigning is final, so ask once more. The server decides the result;
    /// this only sends the same dsgResignTableEvent after a second tap.
    func confirmResign() {
        let opponent = table.seats.values.map(\.name).first { $0 != me }
        let title = opponent.map { String(format: NSLocalizedString("Resign vs %@?", comment: ""), $0) }
            ?? NSLocalizedString("Resign this game?", comment: "")
        let alert = UIAlertController(title: title,
                                      message: NSLocalizedString("This counts as a loss.", comment: ""),
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: NSLocalizedString("Keep playing", comment: ""), style: .cancel))
        alert.addAction(UIAlertAction(title: NSLocalizedString("Resign", comment: ""), style: .destructive) { _ in
            let event = ["dsgResignTableEvent": ["player": self.me, "table": self.table.table, "time": 0] as [String: Any]]
            self.socket.sendEvent(eventDictionary: event)
        })
        present(alert, animated: true)
    }

    @objc func showPlayersOptions() {
        if table.owner == me {
            let alertController = UIAlertController(title: NSLocalizedString("Options", comment: ""), message: nil, preferredStyle: .alert)
            let inviteAction = UIAlertAction(title: NSLocalizedString("invite player", comment: ""), style: .default) { _ in
                self.showInvitationDialog()
            }
            alertController.addAction(inviteAction)
            let bootAction = UIAlertAction(title: NSLocalizedString("boot player", comment: ""), style: .destructive) { _ in
                self.showBootDialog()
            }
            alertController.addAction(bootAction)
            let viewAction = UIAlertAction(title: NSLocalizedString("view table players", comment: ""), style: .default) { _ in
                self.showTablePlayers()
            }
            let dismissAction = UIAlertAction(title: NSLocalizedString("dismiss", comment: ""), style: .cancel) { _ in
            }
            alertController.addAction(dismissAction)
            alertController.addAction(viewAction)
            if let popoverController = alertController.popoverPresentationController {
                popoverController.barButtonItem = navigationItem.rightBarButtonItems?[isArenaTable ? 0 : 1]
            }

            present(alertController, animated: true)
        } else {
            showTablePlayers()
        }
    }

    func showTablePlayers() {
        let playerView = TablePlayers(frame: CGRect(x: 0, y: 0, width: 260, height: view.frame.size.height * 2 / 3), style: .plain)
        playerView.pentePlayer = pentePlayer
        playerView.game = table.game
        playerView.players = Array(table.players.values)
        playerView.delegate = playerView
        playerView.dataSource = playerView
        playerView.layer.borderWidth = 1.0
        playerView.layer.cornerRadius = 1.0
        playerView.reloadData()
        PentePopover.showContentView(playerView, title: nil, at: CGPoint(x: view.bounds.size.width - 20, y: board.frame.origin.y), in: view, onDismiss: nil)
    }

    func showInvitationDialog() {
        DispatchQueue.main.async {
            self.invitablePlayers = self.tablesAndPlayers.invitablePlayersFor(tableId: self.table.table)
            self.inviteAlertController = UIAlertController(title: NSLocalizedString("invite player", comment: ""), message: nil, preferredStyle: .alert)
            if !self.isKid {
                self.inviteAlertController?.addTextField { (textField: UITextField!) in
                    textField.placeholder = NSLocalizedString("optional message", comment: "")
                }
            }
            self.inviteAlertController?.addTextField { (textField: UITextField!) in
                textField.placeholder = NSLocalizedString("player", comment: "")
                let playerPicker = UIPickerView()
                let pickerToolbar = UIToolbar(frame: CGRect(x: 0, y: 0, width: self.view.frame.size.width, height: 44))
                pickerToolbar.isTranslucent = true
                let extraSpace = UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil)
                let doneButton = UIBarButtonItem(title: NSLocalizedString("Done", comment: ""), style: .done, target: textField, action: #selector(textField.resignFirstResponder)) // method
                pickerToolbar.setItems([extraSpace, doneButton], animated: true)
                playerPicker.delegate = self
                playerPicker.dataSource = self
                playerPicker.tag = 2
                textField.inputView = playerPicker
                textField.tag = 1
                textField.delegate = self
                textField.inputAccessoryView = pickerToolbar
            }
            let sendAction = UIAlertAction(title: NSLocalizedString("send invitation", comment: ""), style: .default) { _ in
                let player = (self.inviteAlertController!.textFields!.last! as UITextField).text!
                let message = self.isKid ? "" : (self.inviteAlertController!.textFields![0] as UITextField).text!
                if player != "" {
                    let event = ["dsgInviteTableEvent": ["toInvite": player, "inviteText": message, "player": self.me, "table": self.table.table, "time": 0] as [String: Any]]
                    self.socket.sendEvent(eventDictionary: event)
                }
            }
            self.inviteAlertController?.addAction(sendAction)
            let cancelAction = UIAlertAction(title: NSLocalizedString("cancel", comment: ""), style: .cancel) { _ in
            }
            self.inviteAlertController?.addAction(cancelAction)
            if let popoverController = self.inviteAlertController?.popoverPresentationController {
                popoverController.sourceView = self.playButton
            }
            self.present(self.inviteAlertController!, animated: true)
        }
    }
    
    /// Applies an owner snapshot (dsgArenaJoinRequestsEvent). Returns true when it names a new requester.
    func arenaJoinRequestsEvent(requests: [ArenaJoinRequest]) -> Bool {
        guard let requestView = arenaJoinRequestView else { return false }
        return requestView.model.receive(requests)
    }

    func showBootDialog() {
        DispatchQueue.main.async {
            self.invitablePlayers = self.tablesAndPlayers.bootablePlayersFor(tableId: self.table.table)
            self.inviteAlertController = UIAlertController(title: NSLocalizedString("boot player", comment: ""), message: nil, preferredStyle: .alert)
//            self.inviteAlertController?.addTextField { (textField : UITextField!) -> Void in
//                textField.placeholder = NSLocalizedString("optional message", comment: "")
//                textField.isHidden = true
//            }
            self.inviteAlertController?.addTextField { (textField: UITextField!) in
                textField.placeholder = NSLocalizedString("player", comment: "")
                let playerPicker = UIPickerView()
                let pickerToolbar = UIToolbar(frame: CGRect(x: 0, y: 0, width: self.view.frame.size.width, height: 44))
                pickerToolbar.isTranslucent = true
                let extraSpace = UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil)
                let doneButton = UIBarButtonItem(title: NSLocalizedString("Done", comment: ""), style: .done, target: textField, action: #selector(textField.resignFirstResponder)) // method
                pickerToolbar.setItems([extraSpace, doneButton], animated: true)
                playerPicker.delegate = self
                playerPicker.dataSource = self
                playerPicker.tag = 2
                textField.inputView = playerPicker
                textField.tag = 1
                textField.delegate = self
                textField.inputAccessoryView = pickerToolbar
            }
            let bootAction = UIAlertAction(title: NSLocalizedString("boot player", comment: ""), style: .destructive) { _ in
                let player = (self.inviteAlertController!.textFields![0] as UITextField).text!
                if player != "" {
                    let event = ["dsgBootTableEvent": ["toBoot": player, "player": self.me, "table": self.table.table, "time": 0] as [String: Any]]
                    self.socket.sendEvent(eventDictionary: event)
                }
            }
            self.inviteAlertController?.addAction(bootAction)
            let cancelAction = UIAlertAction(title: NSLocalizedString("cancel", comment: ""), style: .cancel) { _ in
            }
            self.inviteAlertController?.addAction(cancelAction)
            if let popoverController = self.inviteAlertController?.popoverPresentationController {
                popoverController.sourceView = self.playButton
            }
            self.present(self.inviteAlertController!, animated: true)
        }
    }

    func sendMove(move: Int, drawOffer: Bool = false) {
        var inner: [String: Any] = ["move": move, "moves": [move], "player": me, "table": table.table, "time": 0]
        if drawOffer { inner["drawOffer"] = true }
        let event = ["dsgMoveTableEvent": inner]
        socket.sendEvent(eventDictionary: event)
    }

    // MARK: - Live renju PASS / DRAW? buttons

    @objc func renjuPass() {
        guard renjuPostOpeningMyTurn() else { return }
        sendMove(move: table.gridSize * table.gridSize, drawOffer: drawArmed)
        setDrawArmed(false)
    }

    @objc func toggleDrawOffer() {
        setDrawArmed(!drawArmed)
        if drawArmed {
            PenteBanner.showNotification(in: self,
                                       title: NSLocalizedString("Draw offer", comment: ""),
                                       subtitle: NSLocalizedString("Draw offer will be sent with your move", comment: ""),
                                       type: PenteBannerType.message,
                                       duration: TimeInterval(PenteBannerDuration.automatic.rawValue),
                                       canBeDismissedByUser: true)
        }
    }

    func setDrawArmed(_ armed: Bool) {
        drawArmed = armed
        renjuDrawButton.backgroundColor = armed ? UIColor.systemGreen : UIColor.clear
        // Black on systemGreen is ~9-10:1 in both modes; the unarmed blue is too faint on green.
        renjuDrawButton.setTitleColor(armed ? UIColor.black : PenteColors.actionBlue, for: .normal)
    }

    // Live, post-opening renju position where it is my move: PASS/DRAW? are meaningful.
    func renjuPostOpeningMyTurn() -> Bool {
        return table.isRenju() && table.state.state == .started
            && table.state.renju.complete && table.currentPlayerName() == me
    }

    // Refresh PASS/DRAW? visibility; disarm any pending draw when the game is not live.
    func updateRenjuDrawButtons() {
        let show = renjuPostOpeningMyTurn()
        renjuPassButton.isHidden = !show
        renjuDrawButton.isHidden = !show
        if table.state.state != .started {
            setDrawArmed(false)
        }
    }

    func sendRenjuSwap(swap: Bool, move: Int) {
        socket.sendEvent(eventDictionary: RenjuWire.swap(swap: swap, move: move, player: me, table: table.table))
    }
    func sendRenjuOffer10(moves: [Int]) {
        socket.sendEvent(eventDictionary: RenjuWire.offer10(moves: moves, player: me, table: table.table))
    }
    func sendRenjuSelect1(move: Int) {
        socket.sendEvent(eventDictionary: RenjuWire.select1(move: move, player: me, table: table.table))
    }

    func renjuDecisionRejected(error: Int) {
        renjuBoardMode = .idle
        renjuPicks = []
        board.renjuCandidates = []; zoomedBoard.renjuCandidates = []
        renjuOfferCounterLabel.isHidden = true
        addText(text: "* Renju move rejected (\(error)) — try again")
        renjuPendingSig = nil
        stateChanged()
    }

    // Identity of the current opening decision (move count + derived phase). Suppresses
    // re-presenting the same decision sheet / clearing candidates until the echo advances it.
    private func renjuSig() -> String {
        return "\(table.moves.count):\(renjuPhase(table.moves.count, table.state.renju))"
    }

    private func withinRenjuBox(_ idx: Int, radius: Int) -> Bool {
        if radius == 0 { return true }
        let x = idx % table.gridSize, y = idx / table.gridSize
        return abs(x - 7) <= radius && abs(y - 7) <= radius
    }

    func stateChanged() {
        // Don't reload the setup view while one of its pickers is being edited: a change echo
        // (e.g. the game-type change we just sent) would rebuild the cell that owns the active
        // picker/first-responder, crashing with EXC_BAD_ACCESS (no exception logged). The values
        // refresh on the next stateChanged once editing ends. Mirrors keyboardWillShowHide's check.
        let editingSetupPicker = (setupView?.gameCell?.textField.isFirstResponder ?? false)
            || (setupView?.initialMinutesCell?.textField.isFirstResponder ?? false)
            || (setupView?.incrementalSecondsCell?.textField.isFirstResponder ?? false)
        if !editingSetupPicker {
            setupView?.reloadData()
        }
        board.backgroundColor = table.gameColor(); zoomedBoard.backgroundColor = table.gameColor()
        board.go = table.isGo(); zoomedBoard.go = table.isGo()
        if table.game == 22 || table.game == 21 {
            table.gridSize = 9
        } else if table.game == 23 || table.game == 24 {
            table.gridSize = 13
        } else if table.isRenju() {
            table.gridSize = 15
        } else {
            table.gridSize = 19
        }
        board.gridSize = table.gridSize; zoomedBoard.gridSize = table.gridSize
        cellSize = CGFloat(view.bounds.width / CGFloat(table.gridSize))
        zoomedCellSize = zoomFactor * cellSize
        zoomedStone.resize(size: zoomedCellSize); zoomedStone.setNeedsDisplay(); board.setNeedsDisplay(); zoomedBoard.setNeedsDisplay()

        if let player = table.seats[1] {
            seatsView.sit(player: player.getNameString(), seat: 1)
        } else {
            seatsView.stand(seat: 1)
        }
        if let player = table.seats[2] {
            seatsView.sit(player: player.getNameString(), seat: 2)
        } else {
            seatsView.stand(seat: 2)
        }
        seatsView.setRatedTimer(rated: table.rated, timed: table.timed, initialMinutes: table.timer["initialMinutes"]!, incrementalSeconds: table.timer["incrementalSeconds"]!)
        if table.isGo(), table.state.state == .started, table.currentPlayerName() == me {
            playButton.isHidden = false; playButton.setTitle(NSLocalizedString("PASS", comment: ""), for: .normal)
        } else {
            playButton.setTitle(NSLocalizedString("PLAY", comment: ""), for: .normal)
            playButton.isHidden = (table.seats.count < 2 || !table.amIseated(i: me)) || (table.state.state != GameState.State.notStarted && table.state.state != GameState.State.halfSet)
        }
        if playButton.isHidden {
            seatsView.ratedTimerLabel.alpha = 1
        } else {
            seatsView.ratedTimerLabel.alpha = 0.3
        }
        updateRenjuDrawButtons()
        seatsView.setTimers(timers: table.state.timers)
        if table.isDPente() {
            if table.seats[2] != nil, me == table.seats[2]?.name, table.moves.count == 4, table.state.dPenteState == .noChoice {
                let alertController = UIAlertController(title: NSLocalizedString("Continue play as", comment: ""), message: nil, preferredStyle: .actionSheet)
                let p1Action = UIAlertAction(title: NSLocalizedString("Player 1 (white)", comment: ""), style: .default) { _ in
                    let event = ["dsgSwapSeatsTableEvent": ["swap": true, "silent": false, "player": self.me, "table": self.table.table, "time": 0] as [String: Any]]
                    self.socket.sendEvent(eventDictionary: event)
                }
                alertController.addAction(p1Action)
                let p2Action = UIAlertAction(title: NSLocalizedString("Player 2 (black)", comment: ""), style: .default) { _ in
                    let event = ["dsgSwapSeatsTableEvent": ["swap": false, "silent": false, "player": self.me, "table": self.table.table, "time": 0] as [String: Any]]
                    self.socket.sendEvent(eventDictionary: event)
                }
                alertController.addAction(p2Action)
                if let popoverController = alertController.popoverPresentationController {
                    // Anchor the action sheet to the bottom-centre so it doesn't cover the board.
                    popoverController.sourceView = self.view
                    popoverController.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.maxY, width: 0, height: 0)
                    popoverController.permittedArrowDirections = []
                }
                present(alertController, animated: true)
            }
        }
        if table.isSwap2() {
            if table.isSwap2ChoiceWithPassOption(), table.seats[2] != nil, me == table.seats[2]?.name {
                let alertController = UIAlertController(title: NSLocalizedString("Continue play as", comment: ""), message: nil, preferredStyle: .actionSheet)
                let p1Action = UIAlertAction(title: NSLocalizedString("Player 1 (white)", comment: ""), style: .default) { _ in
                    let event = ["dsgSwapSeatsTableEvent": ["swap": true, "silent": false, "player": self.me, "table": self.table.table, "time": 0] as [String: Any]]
                    self.socket.sendEvent(eventDictionary: event)
                }
                alertController.addAction(p1Action)
                let p2Action = UIAlertAction(title: NSLocalizedString("Player 2 (black)", comment: ""), style: .default) { _ in
                    let event = ["dsgSwapSeatsTableEvent": ["swap": false, "silent": false, "player": self.me, "table": self.table.table, "time": 0] as [String: Any] as [String: Any]]
                    self.socket.sendEvent(eventDictionary: event)
                }
                alertController.addAction(p2Action)
                let passAction = UIAlertAction(title: NSLocalizedString("Pass Decision", comment: ""), style: .default) { _ in
                    let event = ["dsgSwap2PassTableEvent": ["silent": false, "player": self.me, "table": self.table.table, "time": 0] as [String: Any]]
                    self.socket.sendEvent(eventDictionary: event)
                }
                alertController.addAction(passAction)
                if let popoverController = alertController.popoverPresentationController {
                    // Anchor the action sheet to the bottom-centre so it doesn't cover the board.
                    popoverController.sourceView = self.view
                    popoverController.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.maxY, width: 0, height: 0)
                    popoverController.permittedArrowDirections = []
                }
                present(alertController, animated: true)
            } else if table.isSwap2ChoiceWithoutPassOption(), table.seats[1] != nil, me == table.seats[1]?.name {
                let alertController = UIAlertController(title: NSLocalizedString("Continue play as", comment: ""), message: nil, preferredStyle: .actionSheet)
                let p1Action = UIAlertAction(title: NSLocalizedString("Player 1 (white)", comment: ""), style: .default) { _ in
                    let event = ["dsgSwapSeatsTableEvent": ["swap": false, "silent": false, "player": self.me, "table": self.table.table, "time": 0] as [String: Any] as [String: Any]]
                    self.socket.sendEvent(eventDictionary: event)
                }
                alertController.addAction(p1Action)
                let p2Action = UIAlertAction(title: NSLocalizedString("Player 2 (black)", comment: ""), style: .default) { _ in
                    let event = ["dsgSwapSeatsTableEvent": ["swap": true, "silent": false, "player": self.me, "table": self.table.table, "time": 0] as [String: Any]]
                    self.socket.sendEvent(eventDictionary: event)
                }
                alertController.addAction(p2Action)
                if let popoverController = alertController.popoverPresentationController {
                    // Anchor the action sheet to the bottom-centre so it doesn't cover the board.
                    popoverController.sourceView = self.view
                    popoverController.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.maxY, width: 0, height: 0)
                    popoverController.permittedArrowDirections = []
                }
                present(alertController, animated: true)
            }
        }
        if table.isRenju() {
            let n = table.moves.count
            let t = table.state.renju
            let started = table.state.state == .started
            let atDecision = isRenjuSwapChoice(n, t, started) || isRenjuBranchChoice(n, t, started)
            let atSelection = isRenjuSelection(n, t, started)
            // A sent decision is no longer pending once the state (moveCount:phase) advances.
            if let sig = renjuPendingSig, sig != renjuSig() { renjuPendingSig = nil }
            // Reset a board sub-mode once the opening advances past it.
            if (renjuBoardMode == .placing || renjuBoardMode == .offering) && !atDecision {
                renjuBoardMode = .idle; renjuPicks = []
                renjuOfferCounterLabel.isHidden = true
            }
            if renjuBoardMode == .selecting && !atSelection {
                renjuBoardMode = .idle; renjuPicks = []
            }
            // Candidate stones (translucent), driven by phase so BOTH players see them:
            //  - SELECTION: the 10 offered moves stay visible to the offerer AND the selector
            //    until white picks one (the offerer must keep seeing what they offered).
            //  - OFFERING: boardTouch manages the offerer's in-progress picks.
            //  - otherwise: cleared.
            let candColor = 2 - (n % 2)
            if atSelection {
                if board.renjuCandidates != t.offered { board.renjuCandidateColor = candColor; board.renjuCandidates = t.offered }
                if zoomedBoard.renjuCandidates != t.offered { zoomedBoard.renjuCandidateColor = candColor; zoomedBoard.renjuCandidates = t.offered }
            } else if renjuBoardMode != .offering && renjuPendingSig == nil {
                if !board.renjuCandidates.isEmpty { board.renjuCandidates = [] }
                if !zoomedBoard.renjuCandidates.isEmpty { zoomedBoard.renjuCandidates = [] }
            }
            if table.currentPlayerName() == me {
                if atDecision {
                    // Present once: not while a sheet is up, the board is armed, or a just-sent
                    // decision is still awaiting its echo (renjuPendingSig).
                    if presentedViewController == nil && renjuBoardMode == .idle && renjuPendingSig == nil {
                        let alertController = UIAlertController(title: nil, message: nil, preferredStyle: .actionSheet)
                        let buttons = renjuModalButtons(n, t, started)
                        if buttons.swap {
                            let takeOverAction = UIAlertAction(title: NSLocalizedString("swap", comment: ""), style: .default) { _ in
                                self.sendRenjuSwap(swap: true, move: -1)
                                self.renjuPendingSig = self.renjuSig()
                            }
                            alertController.addAction(takeOverAction)
                        }
                        if buttons.declinePlace {
                            // Pure swap windows show "no swap"; the post-take-over BRANCH (no swap
                            // option) keeps a descriptive label for placing the 5th move.
                            let declineTitle = buttons.swap
                                ? NSLocalizedString("no swap", comment: "")
                                : NSLocalizedString("Place 5th move", comment: "")
                            let declinePlaceAction = UIAlertAction(title: declineTitle, style: .default) { _ in
                                if n == 5 {
                                    self.sendRenjuSwap(swap: false, move: -1)
                                    self.renjuPendingSig = self.renjuSig()
                                } else {
                                    self.renjuBoardMode = .placing
                                }
                            }
                            alertController.addAction(declinePlaceAction)
                        }
                        if buttons.offer10 {
                            let offer10Action = UIAlertAction(title: NSLocalizedString("offer 10", comment: ""), style: .default) { _ in
                                self.renjuBoardMode = .offering
                                self.renjuPicks = []
                                self.renjuOfferCounterLabel.text = "0/10"
                                self.renjuOfferCounterLabel.isHidden = false
                            }
                            alertController.addAction(offer10Action)
                        }
                        // Mandatory choice: don't let an outside tap dismiss it.
                        alertController.isModalInPresentation = true
                        if let popoverController = alertController.popoverPresentationController {
                            // Anchor the action sheet to the bottom-centre so it doesn't cover the board.
                            popoverController.sourceView = self.view
                            popoverController.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.maxY, width: 0, height: 0)
                            popoverController.permittedArrowDirections = []
                            popoverController.delegate = self
                        }
                        present(alertController, animated: true)
                    }
                } else if atSelection {
                    // Only the selector (white) can tap; the candidate display is handled above.
                    if renjuBoardMode != .selecting {
                        renjuBoardMode = .selecting
                        addText(text: NSLocalizedString("Pick one of the 10 offered moves", comment: ""))
                    }
                }
            }
        }
    }

    func gameStateChanged() {
        if table.state.state == .started {
            var color = 2
            if !table.isGo() {
                if let player = table.seats[1] {
                    if player.name == me {
                        color = 1
                    }
                }
            } else {
                if let player = table.seats[2] {
                    if player.name == me {
                        color = 1
                    }
                }
            }
//            stone.color = StoneColor(rawValue: color)!
            zoomedStone.color = StoneColor(rawValue: color)!
//            stone.setNeedsDisplay()
            if table.state.goState == .play {
                board.clearGoStructures(); zoomedBoard.clearGoStructures()
            }
            zoomedStone.setNeedsDisplay(); board.setNeedsDisplay(); zoomedBoard.setNeedsDisplay()
            if table.timed {
                timer = Timer.scheduledTimer(timeInterval: 0.01, target: self, selector: #selector(countDownTimer), userInfo: nil, repeats: true)
            }
            if waitTimer != nil {
                waitTimer?.invalidate()
            }
            if waitAlertController != nil {
                waitAlertController?.dismiss(animated: true, completion: nil)
            }
        } else {
            timer?.invalidate()
            if table.state.state == .paused, table.amIseated(i: me) {
                waitAlertController = UIAlertController(title: NSLocalizedString("Opponent disconnected", comment: ""), message: NSLocalizedString("You can resign the game now or choose to wait. If your opponent does not return in 7 minutes, you can choose to cancel the game, or force resign your opponent", comment: ""), preferredStyle: .actionSheet)

                let resignAction = UIAlertAction(title: NSLocalizedString("resign game", comment: ""), style: .destructive) { _ in
                    let event = ["dsgResignTableEvent": ["player": self.me, "table": self.table.table, "time": 0] as [String: Any]]
                    self.socket.sendEvent(eventDictionary: event)
                }
                waitAlertController?.addAction(resignAction)
                let dismissAction = UIAlertAction(title: NSLocalizedString("dismiss", comment: ""), style: .cancel) { _ in
                    self.waitTimer?.invalidate()
                }
                waitAlertController?.addAction(dismissAction)
                if let popoverController = waitAlertController?.popoverPresentationController {
                    popoverController.barButtonItem = navigationItem.rightBarButtonItems?[isArenaTable ? 0 : 1]
                }
                present(waitAlertController!, animated: true)
                waitSeconds = 1 * 60
                waitTimer = Timer.scheduledTimer(timeInterval: 1, target: self, selector: #selector(countDownWait), userInfo: nil, repeats: true)
            }
        }
//        playButton.isHidden = (table.seats.count < 2 || !table.amIseated(i: me)) || (table.state.state != GameState.State.notStarted && table.state.state != GameState.State.halfSet)
//        if playButton.isHidden {
//            seatsView.ratedTimerLabel.alpha = 1
//        } else {
//            seatsView.ratedTimerLabel.alpha = 0.3
//        }
    }

    @objc func countDownWait() {
        waitSeconds = waitSeconds - 1
        if waitSeconds == 0 {
            waitTimer?.invalidate()
            waitAlertController?.dismiss(animated: true, completion: nil)
        }
        let waitMins = waitSeconds / 60
        let waitSecs = waitSeconds % 60
        waitAlertController?.setValue(NSLocalizedString(NSLocalizedString("Opponent disconnected: \(waitMins):\(waitSecs)", comment: ""), comment: ""), forKey: "title")
    }

    func waitingPlayerReturnTimeUp() {
        waitTimer?.invalidate()
        waitAlertController?.dismiss(animated: true, completion: nil)
        waitAlertController = UIAlertController(title: NSLocalizedString("Opponent unavailable", comment: ""), message: NSLocalizedString("You now can choose to resign, cancel the game, or force resign your opponent", comment: ""), preferredStyle: .actionSheet)

        let resignAction = UIAlertAction(title: NSLocalizedString("resign game", comment: ""), style: .destructive) { _ in
            let event = ["dsgResignTableEvent": ["player": self.me, "table": self.table.table, "time": 0] as [String: Any]]
            self.socket.sendEvent(eventDictionary: event)
        }
        waitAlertController?.addAction(resignAction)
        let cancelAction = UIAlertAction(title: NSLocalizedString("cancel game", comment: ""), style: .default) { _ in
            let event = ["dsgForceCancelResignTableEvent": ["action": 1, "player": self.me, "table": self.table.table, "time": 0] as [String: Any]]
            self.socket.sendEvent(eventDictionary: event)
        }
        waitAlertController?.addAction(cancelAction)
        let forceResignAction = UIAlertAction(title: NSLocalizedString("force resign opponent", comment: ""), style: .destructive) { _ in
            let event = ["dsgForceCancelResignTableEvent": ["action": 2, "player": self.me, "table": self.table.table, "time": 0] as [String: Any]]
            self.socket.sendEvent(eventDictionary: event)
        }
        waitAlertController?.addAction(forceResignAction)
        let dismissAction = UIAlertAction(title: NSLocalizedString("keep waiting", comment: ""), style: .cancel) { _ in
        }
        waitAlertController?.addAction(dismissAction)

        if let popoverController = waitAlertController?.popoverPresentationController {
            popoverController.barButtonItem = navigationItem.rightBarButtonItems?[isArenaTable ? 0 : 1]
        }
        present(waitAlertController!, animated: true)
    }

    func addMove(move: Int) {
        table.addMove(move: move)
        if table.state.goState != .markStones {
            board.clearGoStructures(); zoomedBoard.clearGoStructures()
        }
        board.setNeedsDisplay()
        zoomedBoard.setNeedsDisplay()
//        stone.isHidden = true
        if table.gameHasCaptures() {
            navigationItem.title = "\u{25CF} x \(table.blackCaptures) - \u{25CB} x \(table.whiteCaptures)"
            if #available(iOS 13.0, *) {
                if UITraitCollection.current.userInterfaceStyle == .dark {
                    navigationItem.title = "\u{25CB} x \(table.blackCaptures) - \u{25CF} x \(table.whiteCaptures)"
                }
            }
        } else {
            navigationItem.title = ""
        }
        if table.isGo(), table.state.state == .started, table.currentPlayerName() == me {
            playButton.isHidden = false; playButton.setTitle(NSLocalizedString("PASS", comment: ""), for: .normal)
        } else {
            playButton.isHidden = true
        }
        updateRenjuDrawButtons()
        showGoDialog()
    }

    func addMoves(moves: [Int]) {
        table.addMoves(moves: moves)
        if table.state.goState != .markStones {
            board.clearGoStructures(); zoomedBoard.clearGoStructures()
        }
        //        board.lastMove = move
        //        zoomedBoard.lastMove = move
        board.setNeedsDisplay()
        zoomedBoard.setNeedsDisplay()
//        stone.isHidden = true
        if table.gameHasCaptures() {
            navigationItem.title = "\u{25CF} x \(table.blackCaptures) - \u{25CB} x \(table.whiteCaptures)"
        } else {
            navigationItem.title = ""
        }
        if table.isGo(), table.state.state == .started, table.currentPlayerName() == me {
            playButton.isHidden = false; playButton.setTitle(NSLocalizedString("PASS", comment: ""), for: .normal)
        }
        updateRenjuDrawButtons()
        showGoDialog()
    }

    func rejectDeadStones() {
        table.rejectDeadStones()
        board.clearGoStructures(); zoomedBoard.clearGoStructures()
        board.setNeedsDisplay()
        zoomedBoard.setNeedsDisplay()
        navigationItem.title = "\u{25CF} x \(table.blackCaptures) - \u{25CB} x \(table.whiteCaptures)"
        if table.isGo(), table.state.state == .started, table.currentPlayerName() == me {
            playButton.isHidden = false; playButton.setTitle(NSLocalizedString("PASS", comment: ""), for: .normal)
        } else {
            playButton.isHidden = true
        }
        updateRenjuDrawButtons()
    }

    func showGoDialog() {
//        return
//        print("showGoDialog")
        if table.state.goState == .markStones || table.state.goState == .evaluateStones {
            table.getTerritories()
            board.goDeadStones = table.goDeadStonesByPlayer
            board.goTerritory = table.goTerritoryByPlayer
        }
        if table.showMarkStones(player: me) {
            PenteBanner.showNotification(in: self, title: NSLocalizedString("Double pass", comment: ""), subtitle: NSLocalizedString("Your opponent made a pass as well, mark dead stones and end with a pass", comment: ""), image: nil, type: PenteBannerType.message, duration: TimeInterval(PenteBannerDuration.endless.rawValue), callback: {
                PenteBanner.dismissActiveNotification()
            }, buttonTitle: NSLocalizedString("dismiss", comment: ""), buttonCallback: {
                PenteBanner.dismissActiveNotification()
            }, at: PenteBannerPosition.bottom, canBeDismissedByUser: true)

        } else if table.showEvaluateStones(player: me) {
//            print("showGoDialog evaluate")
            let alertController = UIAlertController(title: NSLocalizedString("Accept score?", comment: ""), message: table.getGoScoreString(), preferredStyle: .alert)

            let acceptAction = UIAlertAction(title: NSLocalizedString("accept", comment: ""), style: .default) { _ in
                self.sendMove(move: self.table.gridSize * self.table.gridSize)
            }
            let rejectAction = UIAlertAction(title: NSLocalizedString("continue play", comment: ""), style: .destructive) { _ in
                let event = ["dsgRejectGoStateEvent": ["player": self.me, "table": self.table.table, "time": 0] as [String: Any]]
                self.socket.sendEvent(eventDictionary: event)
            }
            alertController.addAction(acceptAction)
            alertController.addAction(rejectAction)

            if let popoverController = alertController.popoverPresentationController {
                popoverController.sourceView = playButton
            }
            present(alertController, animated: true)
        }
    }

    func requestUndo(player: String) {
        if me != player, table.amIseated(i: me) {
            let alertController = UIAlertController(title: NSLocalizedString("\(player) requested to undo his last move", comment: ""), message: nil, preferredStyle: .alert)

            let p1Action = UIAlertAction(title: NSLocalizedString("accept undo", comment: ""), style: .default) { _ in
                let event = ["dsgUndoReplyTableEvent": ["accepted": true, "player": self.me, "table": self.table.table, "time": 0] as [String: Any]]
                self.socket.sendEvent(eventDictionary: event)
            }
            alertController.addAction(p1Action)
            let p2Action = UIAlertAction(title: NSLocalizedString("deny undo", comment: ""), style: .destructive) { _ in
                let event = ["dsgUndoReplyTableEvent": ["accepted": false, "player": self.me, "table": self.table.table, "time": 0] as [String: Any]]
                self.socket.sendEvent(eventDictionary: event)
            }
            alertController.addAction(p2Action)
            if let popoverController = alertController.popoverPresentationController {
                popoverController.barButtonItem = navigationItem.rightBarButtonItems?[isArenaTable ? 0 : 1]
            }
            present(alertController, animated: true)
        }
    }

    func drawOffered(player: String) {
        if me != player, table.amIseated(i: me) {
            let alertController = UIAlertController(title: NSLocalizedString("\(player) offered a draw", comment: ""), message: nil, preferredStyle: .alert)

            let acceptAction = UIAlertAction(title: NSLocalizedString("accept draw", comment: ""), style: .default) { _ in
                let event = ["dsgRenjuAcceptDrawTableEvent": ["player": self.me, "table": self.table.table, "time": 0] as [String: Any]]
                self.socket.sendEvent(eventDictionary: event)
            }
            alertController.addAction(acceptAction)
            let rejectAction = UIAlertAction(title: NSLocalizedString("decline draw", comment: ""), style: .destructive) { _ in
                let event = ["dsgRenjuRejectDrawTableEvent": ["player": self.me, "table": self.table.table, "time": 0] as [String: Any]]
                self.socket.sendEvent(eventDictionary: event)
            }
            alertController.addAction(rejectAction)
            if let popoverController = alertController.popoverPresentationController {
                popoverController.barButtonItem = navigationItem.rightBarButtonItems?[isArenaTable ? 0 : 1]
            }
            present(alertController, animated: true)
        }
    }

    func drawRejected(player _: String) {
        setDrawArmed(false)
        addText(text: NSLocalizedString("* draw offer declined *", comment: ""))
    }

    func drawAccepted(player _: String) {
        addText(text: NSLocalizedString("* draw accepted *", comment: ""))
        // game end arrives via the game-state event
    }

    func requestUndoReply(player _: String, accepted: Bool) {
        if accepted {
            table.undoLastMove()
            showGoDialog()
            board.setNeedsDisplay()
            zoomedBoard.setNeedsDisplay()
            addText(text: NSLocalizedString("* undo accepted *", comment: ""))
            if table.gameHasCaptures() {
                navigationItem.title = "\u{25CF} x \(table.blackCaptures) - \u{25CB} x \(table.whiteCaptures)"
            } else {
                navigationItem.title = ""
            }
        } else {
            addText(text: NSLocalizedString("* undo denied *", comment: ""))
        }
    }

    func requestCancel(player: String) {
        if me != player, table.amIseated(i: me) {
            let alertController = UIAlertController(title: NSLocalizedString("\(player) is requesting to cancel the game", comment: ""), message: nil, preferredStyle: .actionSheet)

            let acceptAction = UIAlertAction(title: NSLocalizedString("accept", comment: ""), style: .default) { _ in
                let event = ["dsgCancelReplyTableEvent": ["accepted": true, "player": self.me, "table": self.table.table, "time": 0] as [String: Any]]
                self.socket.sendEvent(eventDictionary: event)
            }
            alertController.addAction(acceptAction)
            let declineAction = UIAlertAction(title: NSLocalizedString("decline", comment: ""), style: .destructive) { _ in
                let event = ["dsgCancelReplyTableEvent": ["accepted": false, "player": self.me, "table": self.table.table, "time": 0] as [String: Any]]
                self.socket.sendEvent(eventDictionary: event)
            }
            alertController.addAction(declineAction)
            if let popoverController = alertController.popoverPresentationController {
                popoverController.barButtonItem = navigationItem.rightBarButtonItems?[isArenaTable ? 0 : 1]
            }
            present(alertController, animated: true)
        }
    }

    @objc func countDownTimer() {
        if !table.shouldTimerRun() {
            return
        }
        var seat = table.currentPlayer()
        if table.game == 7 || table.game == 8 || table.game == 17 || table.game == 18 {
            if table.moves.count < 4 {
                seat = 1
            } else if table.moves.count == 4, table.state.dPenteState == .noChoice {
                seat = 2
            }
        }

        var timers = table.state.timers
        let seatTimer = timers[seat]!
        let millis = seatTimer["millis"]
        var startTime = seatTimer["startTime"] ?? 0
        if startTime == 0 {
            startTime = Int(Date().timeIntervalSince1970 * 1000)
            table.state.timers[seat]!.updateValue(startTime, forKey: "startTime")
        }
        let millisElapsed = Int(Date().timeIntervalSince1970 * 1000) - startTime
        var millisLeft = millis! - millisElapsed
        if millisLeft <= 0 {
            millisLeft = 0
            timer?.invalidate()
            table.state.timers[seat]!.updateValue(0, forKey: "startTime")
        }
        timers[seat]!.updateValue(millisLeft, forKey: "millis")
        seatsView.setTimers(timers: timers)
    }

    @objc func sitStand(sender: UITapGestureRecognizer) {
        let seat = sender.view!.tag
        var event: [String: Any]
        event = ["dsgStandTableEvent": ["table": table.table, "time": 0]]
        if table.seats[seat] != nil {
        } else {
            event = ["dsgSitTableEvent": ["seat": seat, "table": table.table, "time": 0]]
        }
        socket.sendEvent(eventDictionary: event)
    }

    @objc func play() {
        if table.isGo(), table.state.state == .started, table.currentPlayerName() == me {
            sendMove(move: table.gridSize * table.gridSize)
        } else {
            socket.sendEvent(eventDictionary: ["dsgPlayTableEvent": ["table": table.table, "time": 0]])
            playButton.isHidden = true
            table.resetTimers()
        }
    }

    func tableExitEvent(event: [String: Any]) {
        let playerName = event["player"] as! String
        addText(text: NSLocalizedString("\(playerName) has left the table", comment: ""))
        if playerName == me {
            _ = navigationController?.popViewController(animated: true)
        }
    }

    func tableJoinEvent(event: [String: Any]) {
        let playerName = event["player"] as! String
        addText(text: NSLocalizedString("\(playerName) has joined the table", comment: ""))
        if isArenaTable && table.players.count == 2 {
            dismissArenaJoinRequest()
        }
    }

    func bootEvent(player: String, by: String) {
        if by != me {
            addText(text: NSLocalizedString("\(player) was booted from this table by \(by) and cannot return for 5 minutes", comment: ""))
        }
    }

    func addText(text: String) {
        textView.text = "\(textView.text!)\(text)\n"
        textView.scrollRangeToVisible(NSRange(location: textView.text.count - 1, length: 1))
    }

    @objc func enterText() {
        textField.text = ""
        textField.becomeFirstResponder()
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        if textField.text! != "" {
            let eventDictionary = ["dsgTextTableEvent": ["text": textField.text!, "table": table.table, "time": 0] as [String: Any]]
            socket.sendEvent(eventDictionary: eventDictionary)
        }
        return false
    }

    @objc func keyboardWillShowHide(notification: NSNotification) {
        if inviteAlertController != nil, (inviteAlertController?.isBeingPresented)! {
            return
        }
        if invitationAlertController != nil, (invitationAlertController?.isBeingPresented)! {
            return
        }
        if setupView?.gameCell != nil, (setupView?.gameCell?.textField.isFirstResponder)! {
            return
        }
        if setupView?.initialMinutesCell != nil, (setupView?.initialMinutesCell?.textField.isFirstResponder)! {
            return
        }
        if setupView?.incrementalSecondsCell != nil, (setupView?.incrementalSecondsCell?.textField.isFirstResponder)! {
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
            frame.origin.y = board.frame.origin.y + board.frame.size.height + seatsView.frame.height
        } else {
            frame.origin.y = view.frame.height - keyboardHeight - frame.height - textField.frame.height + bottomOffset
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

    func numberOfComponents(in _: UIPickerView) -> Int {
        return 1
    }

    func pickerView(_: UIPickerView, numberOfRowsInComponent _: Int) -> Int {
        return invitablePlayers.count
    }

    func pickerView(_: UIPickerView, attributedTitleForRow row: Int, forComponent _: Int) -> NSAttributedString? {
        let player = tablesAndPlayers.player(name: invitablePlayers[row])
        return player?.getNameString()
    }

    func pickerView(_: UIPickerView, didSelectRow row: Int, inComponent _: Int) {
        if row < (invitablePlayers.count), row >= 0 {
            var textField = inviteAlertController!.textFields![0] as UITextField?
            if textField != nil, textField!.tag == 1 {
                textField!.text = invitablePlayers[row]
            } else {
                textField = inviteAlertController!.textFields![1] as UITextField?
                if textField != nil, textField!.tag == 1 {
                    textField!.text = invitablePlayers[row]
                }
            }
        }
    }
}

extension TableViewController: UIPopoverPresentationControllerDelegate {
    func adaptivePresentationStyle(for _: UIPresentationController) -> UIModalPresentationStyle {
        return .none
    }

    func popoverPresentationControllerShouldDismissPopover(_: UIPopoverPresentationController) -> Bool {
        return false
    }

    func popoverPresentationController(_ popoverPresentationController: UIPopoverPresentationController, willRepositionPopoverTo rect: UnsafeMutablePointer<CGRect>, in _: AutoreleasingUnsafeMutablePointer<UIView>) {
        // The anchor is computed from the view's width, which changes on an iPad rotation.
        if popoverPresentationController.presentedViewController === arenaJoinRequestVC {
            rect.pointee = arenaJoinRequestSourceRect()
        }
    }
}
