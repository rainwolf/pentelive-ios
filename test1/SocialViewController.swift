//
//  SocialViewController.swift
//  penteLive
//
//  Created by rainwolf on 31/01/2017.
//  Copyright © 2017 Triade. All rights reserved.
//

import UIKit

// class PlayerTableCell: UITableViewCell {
//    override func layoutSubviews() {
//        super.layoutSubviews()
//        frame.size.height = 44
//    }
// }

class SocialViewController: UIViewController, UITableViewDelegate, UITableViewDataSource, UIPickerViewDelegate, UIPickerViewDataSource {
    let segmentControl = UISegmentedControl(items: [NSLocalizedString("following", comment: ""), NSLocalizedString("followers", comment: "")])
    var refreshControl = UIRefreshControl()
    var tableView: UITableView = .init()
    var pentePlayer: PentePlayer!
    var wantsToSeeAvatars = UserDefaults.standard.bool(forKey: "wantToSeeAvatars")

    var followers = [LivePlayer]()
    var following = [LivePlayer]()
    let nameEffects = NameEffects()

    let gameNames = ["Pente": 1, "Keryo-Pente": 3, "Gomoku": 5, "D-Pente": 7, "G-Pente": 9, "Poof-Pente": 11, "Connect6": 13,
                     "Boat-Pente": 15, "DK-Pente": 17, "Go": 19, "Go (9x9)": 21, "Go (13x13)": 23, "O-Pente": 25,
                     "Speed Pente": 2, "Speed Keryo-Pente": 4, "Speed Gomoku": 6, "Speed D-Pente": 8,
                     "Speed G-Pente": 10, "Speed Poof-Pente": 12, "Speed Connect6": 14, "Speed Boat-Pente": 16, "Speed DK-Pente": 18,
                     "Speed Go": 20, "Speed Go (9x9)": 22, "Speed Go (13x13)": 24, "Speed O-Pente": 26,
                     "Turn-based Pente": 51, "Turn-based Keryo-Pente": 53, "Turn-based Gomoku": 55, "Turn-based D-Pente": 57,
                     "Turn-based G-Pente": 59, "Turn-based Poof-Pente": 61, "Turn-based Connect6": 63, "Turn-based Boat-Pente": 65, "Turn-based DK-Pente": 67,
                     "Turn-based Go": 69, "Turn-based Go (9x9)": 71, "Turn-based Go (13x13)": 73, "Turn-based O-Pente": 75,
                     "Renju": 31, "Speed Renju": 32, "Turn-based Renju": 81]
    let gameNamesArray = ["Turn-based Pente", "Turn-based Keryo-Pente", "Turn-based Gomoku", "Turn-based D-Pente",
                          "Turn-based G-Pente", "Turn-based Poof-Pente", "Turn-based Connect6", "Turn-based Boat-Pente", "Turn-based DK-Pente",
                          "Turn-based Go", "Turn-based Go (9x9)", "Turn-based Go (13x13)", "Turn-based O-Pente", "Turn-based Renju",
                          "Pente", "Keryo-Pente", "Gomoku", "D-Pente", "G-Pente", "Poof-Pente", "Connect6",
                          "Boat-Pente", "DK-Pente", "Go", "Go (9x9)", "Go (13x13)", "O-Pente", "Renju",
                          "Speed Pente", "Speed Keryo-Pente", "Speed Gomoku", "Speed D-Pente",
                          "Speed G-Pente", "Speed Poof-Pente", "Speed Connect6", "Speed Boat-Pente", "Speed DK-Pente",
                          "Speed Go", "Speed Go (9x9)", "Speed Go (13x13)", "Speed O-Pente", "Speed Renju"]
    let textField = UITextField()

    var gameString: String?

    @objc init(player: PentePlayer) {
        pentePlayer = player
        super.init(nibName: nil, bundle: nil)
        tableView.delegate = self
        tableView.dataSource = self
        tableView.tableHeaderView = segmentControl
        segmentControl.selectedSegmentIndex = 0
        segmentControl.addTarget(tableView, action: #selector(tableView.reloadData), for: UIControl.Event.valueChanged)
        view.addSubview(tableView)
        navigationItem.title = NSLocalizedString("Social", comment: "")

        refreshControl.attributedTitle = NSAttributedString(string: NSLocalizedString("Pull to refresh", comment: ""))
        refreshControl.addTarget(self, action: #selector(refresh), for: UIControl.Event.valueChanged)
        tableView.addSubview(refreshControl)

        let addButton = UIBarButtonItem(barButtonSystemItem: UIBarButtonItem.SystemItem.add, target: self, action: #selector(addFollowing))
        let settingsItem = UIBarButtonItem(image: UIImage(named: "gamesettings"), style: .plain, target: self, action: #selector(selectGame))
        navigationItem.rightBarButtonItems = [addButton, settingsItem]
    }

    required init(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)!
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        // Do any additional setup after loading the view.
        gameString = UserDefaults.standard.string(forKey: "socialGame")
        if gameString == nil {
            gameString = "Pente"
        }
        loadFollowersing()
    }

    @objc func refresh(sender _: AnyObject) {
        loadFollowersing()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        var frame = view.frame
        frame.origin = CGPoint(x: 0, y: 0)
        tableView.frame = frame
    }

    override func viewDidAppear(_: Bool) {
        view.addSubview(textField)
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

    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int {
        segmentControl.setTitle("\(NSLocalizedString("following", comment: "")) (\(following.count))", forSegmentAt: 0)
        segmentControl.setTitle("\(NSLocalizedString("followers", comment: "")) (\(followers.count))", forSegmentAt: 1)
        if segmentControl.selectedSegmentIndex == 1 {
            return followers.count
        } else {
            return following.count
        }
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "playerCell") ?? PlayerTableCell(style: .value1, reuseIdentifier: "playerCell")
        let player: LivePlayer
        if segmentControl.selectedSegmentIndex == 1 {
            player = followers[indexPath.row]
        } else {
            player = following[indexPath.row]
        }
        cell.textLabel?.font = UIFont(name: "HelveticaNeue", size: 16)
        cell.textLabel?.textAlignment = .center
        cell.textLabel?.attributedText = pentePlayer.markIfOnline(player.name, andAttributedName: player.getNameString())
        nameEffects.bind(cell.textLabel, name: player.name, row: nil, effect: player.nameEffect, hasColor: player.subscriber && player.hasColor)
        cell.textLabel?.numberOfLines = 0
//        cell.detailTextLabel?.attributedText = player.getRatingString(game: 1)
        cell.selectionStyle = .none
        cell.accessoryType = .disclosureIndicator
        let game = gameNames[gameString!]!
        cell.detailTextLabel?.attributedText = player.getRatingString(game: game)
        if wantsToSeeAvatars {
            if let image = pentePlayer.avatars.object(forKey: player.name) as? UIImage {
                cell.imageView?.image = image
            } else {
                cell.imageView?.image = nil
            }
        } else {
            cell.imageView?.image = nil
        }
        return cell
    }

    func tableView(_: UITableView, willDisplay cell: UITableViewCell, forRowAt _: IndexPath) {
        nameEffects.willDisplay(cell.textLabel)
    }

    func tableView(_: UITableView, didEndDisplaying cell: UITableViewCell, forRowAt _: IndexPath) {
        nameEffects.didEndDisplaying(cell.textLabel)
    }

    func tableView(_: UITableView, didSelectRowAt indexPath: IndexPath) {
        var playerName: String
        if segmentControl.selectedSegmentIndex == 1 {
            playerName = followers[indexPath.row].name
        } else {
            playerName = following[indexPath.row].name
        }
        let vc = PenteWebViewController(address: "https://www.pente.org/gameServer/profile?viewName=\(playerName)")
        navigationController?.pushViewController(vc, animated: true)
    }

    func tableView(_: UITableView, canEditRowAt _: IndexPath) -> Bool {
        if segmentControl.selectedSegmentIndex == 0 {
            return true
        }
        return false
    }

    func tableView(_: UITableView, commit _: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        do {
            _ = try String(contentsOf: URL(string: "https://www.pente.org/gameServer/social?unfollow=\(following[indexPath.row].name)")!, encoding: String.Encoding.utf8)
        } catch {
            showErrorAlert(alertMessage: NSLocalizedString("There was an error unfollowing. Reason: \(error.localizedDescription)", comment: ""))
        }
        loadFollowersing()
    }

    func tableView(_: UITableView, titleForDeleteConfirmationButtonForRowAt _: IndexPath) -> String? {
        return NSLocalizedString("unfollow", comment: "")
    }

    func UIColorFromRGB(rgbValue: Int) -> UIColor {
        return UIColor(
            red: CGFloat((rgbValue & 0xFF0000) >> 16) / 255.0,
            green: CGFloat((rgbValue & 0x00FF00) >> 8) / 255.0,
            blue: CGFloat(rgbValue & 0x0000FF) / 255.0,
            alpha: CGFloat(1.0)
        )
    }

    @objc func addFollowing() {
        let alertController = UIAlertController(title: NSLocalizedString("follow player", comment: ""), message: nil, preferredStyle: .alert)
        alertController.addTextField { (textField: UITextField!) in
            textField.placeholder = NSLocalizedString("player name", comment: "")
        }
        let addAction = UIAlertAction(title: NSLocalizedString("add player", comment: ""), style: .default) { _ in
            let player = (alertController.textFields![0] as UITextField).text!
            do {
                let htmlString = try String(contentsOf: URL(string: "https://www.pente.org/gameServer/social?follow=\(player)&mobile=")!, encoding: String.Encoding.utf8)
                if htmlString.contains("non-subscribers. Subscribers can follow an unlimited number of players.") {
                    self.showErrorAlert(alertMessage: NSLocalizedString("Non-subscribers can only follow 5 players or less.", comment: ""))
                } else if htmlString.contains("database error, try again later") {
                    self.showErrorAlert(alertMessage: NSLocalizedString("Database error, please try again later.", comment: ""))
                } else if htmlString.contains("player not found") {
                    self.showErrorAlert(alertMessage: NSLocalizedString("No such username", comment: ""))
                } else {
                    self.loadFollowersing()
                }
//                print(htmlString)
            } catch {
                self.showErrorAlert(alertMessage: NSLocalizedString("There was an error following. Reason: \(error.localizedDescription)", comment: ""))
            }
        }
        alertController.addAction(addAction)
        let cancelAction = UIAlertAction(title: NSLocalizedString("cancel", comment: ""), style: .cancel) { _ in
        }
        alertController.addAction(cancelAction)
        present(alertController, animated: true)
    }

    func showErrorAlert(alertMessage: String) {
        let alertController = UIAlertController(title: NSLocalizedString("Error", comment: ""), message: alertMessage, preferredStyle: .alert)
        alertController.addAction(UIAlertAction(title: NSLocalizedString("Dismiss", comment: ""), style: .default, handler: nil))
        present(alertController, animated: true, completion: nil)
    }

    func loadFollowersing() {
        do {
            let game = gameNames[gameString!]!
            followers.removeAll()
            following.removeAll()
            let followersing = try String(contentsOf: URL(string: "https://www.pente.org/gameServer/mobile/followers.jsp?game=\(game)")!, encoding: String.Encoding.utf8)
            //            let activeServers = try String(contentsOf: URL(string: "https://localhost/gameServer/activeServers")!, encoding: String.Encoding.utf8)
//                        print(followersing)
            let followerLines = followersing.components(separatedBy: "\n")
            for line in followerLines {
                let splitLine: [String] = line.components(separatedBy: ";")
                if splitLine.count > 5 {
                    let player = LivePlayer(name: splitLine[1])
                    player.subscriber = (splitLine[2] == "1")
                    player.crown = Int(splitLine[4])!
                    player.color = UIColorFromRGB(rgbValue: Int(splitLine[3])!)
                    player.ratings = [game: Int(splitLine[5])!]
                    player.nameEffect = NameEffect.id(in: splitLine, at: 6)
                    if splitLine[0] == "1" {
                        following.append(player)
                    } else {
                        followers.append(player)
                    }
                    if wantsToSeeAvatars, player.subscriber {
                        pentePlayer.addUser(player.name)
                    }
                }
            }
            followers.sort { p1, p2 -> Bool in
                return p1.ratings[game]! > p2.ratings[game]!
            }
            following.sort { p1, p2 -> Bool in
                return p1.ratings[game]! > p2.ratings[game]!
            }
        } catch {
            showErrorAlert(alertMessage: NSLocalizedString("There was an error loading followers. Reason: \(error.localizedDescription)", comment: ""))
        }
        tableView.reloadData()
        if refreshControl.isRefreshing {
            refreshControl.endRefreshing()
        }
    }

    @objc func selectGame() {
        let gamePicker = UIPickerView()
        let pickerToolbar = UIToolbar(frame: CGRect(x: 0, y: 0, width: view.frame.size.width, height: 44))
        pickerToolbar.barStyle = .black
        pickerToolbar.isTranslucent = true
        let extraSpace = UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil)
        let doneButton = UIBarButtonItem(title: NSLocalizedString("Done", comment: ""), style: .done, target: self, action: #selector(dismissPicker)) // method
        pickerToolbar.setItems([extraSpace, doneButton], animated: true)
        gamePicker.delegate = self
        gamePicker.dataSource = self
        gamePicker.tag = 1
//        var game = table.game
//        if game%2 == 0 {
//            game = game - 1
//        }
        gamePicker.selectRow(gameNamesArray.firstIndex(of: gameString!)!, inComponent: 0, animated: true)

        textField.inputView = gamePicker
        textField.tag = 1
//        textField.delegate = self
        textField.inputAccessoryView = pickerToolbar

        textField.becomeFirstResponder()
    }

    @objc func dismissPicker() {
        textField.resignFirstResponder()
        loadFollowersing()
    }

    func numberOfComponents(in _: UIPickerView) -> Int {
        return 1
    }

    func pickerView(_: UIPickerView, numberOfRowsInComponent _: Int) -> Int {
        return gameNamesArray.count
    }

    func pickerView(_: UIPickerView, titleForRow row: Int, forComponent _: Int) -> String? {
        return gameNamesArray[row]
    }

    func pickerView(_: UIPickerView, didSelectRow row: Int, inComponent _: Int) {
        gameString = gameNamesArray[row]
        UserDefaults.standard.set(gameString, forKey: "socialGame")
    }
}
