import Foundation

@objc final class DashboardFlags: NSObject {
    @objc let myColorRGB: Int
    @objc let playerName: String
    @objc let showAds: Bool
    @objc let subscriber: Bool
    @objc let dbAccess: Bool
    @objc let emailMe: Bool
    @objc let tbHills: Int
    @objc let tbRatings: Int
    @objc let livePlayers: String
    @objc let onlineFollowing: String
    @objc let isKid: Bool
    @objc let nameEffectChoice: Int
    @objc let canChooseNameEffect: Bool

    @objc init(myColorRGB: Int, playerName: String, showAds: Bool, subscriber: Bool,
               dbAccess: Bool, emailMe: Bool, tbHills: Int, tbRatings: Int,
               livePlayers: String, onlineFollowing: String,
                     isKid: Bool = false, nameEffectChoice: Int = 0, canChooseNameEffect: Bool = false) {
        self.myColorRGB = myColorRGB
        self.playerName = playerName
        self.showAds = showAds
        self.subscriber = subscriber
        self.dbAccess = dbAccess
        self.emailMe = emailMe
        self.tbHills = tbHills
        self.tbRatings = tbRatings
        self.livePlayers = livePlayers
        self.onlineFollowing = onlineFollowing
        self.isKid = isKid
        self.nameEffectChoice = nameEffectChoice
        self.canChooseNameEffect = canChooseNameEffect
    }
}

@objc final class Dashboard: NSObject {
    @objc let sentInvitations: [Game]
    @objc let invitations: [Game]
    @objc let activeGames: [Game]
    @objc let nonActiveGames: [Game]
    @objc let publicInvitations: [Game]
    @objc let messages: [Message]
    @objc let tournaments: [Tournament]
    @objc let hills: [KingOfTheHill]
    @objc let ratingStats: [RatingStat]
    // keyed by username; value is reserved (currently empty string)
    @objc let onlinePlayers: [String: String]
    @objc let avatarUsernames: [String]
    @objc let flags: DashboardFlags

    @objc init(sentInvitations: [Game], invitations: [Game], activeGames: [Game],
               nonActiveGames: [Game], publicInvitations: [Game], messages: [Message],
               tournaments: [Tournament], hills: [KingOfTheHill], ratingStats: [RatingStat],
               onlinePlayers: [String: String], avatarUsernames: [String], flags: DashboardFlags) {
        self.sentInvitations = sentInvitations
        self.invitations = invitations
        self.activeGames = activeGames
        self.nonActiveGames = nonActiveGames
        self.publicInvitations = publicInvitations
        self.messages = messages
        self.tournaments = tournaments
        self.hills = hills
        self.ratingStats = ratingStats
        self.onlinePlayers = onlinePlayers
        self.avatarUsernames = avatarUsernames
        self.flags = flags
    }
}
