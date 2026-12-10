//
//  GamesTableViewController.h
//  test1
//
//  Created by rainwolf on 12/12/12.
//  Copyright (c) 2012 Triade. All rights reserved.
//

#import "BoardViewController.h"
#import "MessagesViewController.h"
#import "PentePlayer.h"
#import "UIPullToReloadTableViewController.h"
#import <UIKit/UIKit.h>
// #import "IASKAppSettingsViewController.h"
#import "PenteSpinnerOverlay.h"
#import "InvitationsViewController.h"
#import "SettingsViewController.h"
#import "PentePopover.h"

// Row icon PNG drawn clipped to its circle (no opaque square on dark rows).
UIKIT_EXTERN UIImage *PenteCircleRowIcon(NSString *name);

@interface GameTableViewCell : UITableViewCell {
    UILabel *ratingLabel;
}
@property(nonatomic, retain, readwrite) UILabel *ratingLabel;

@end

@interface GamesTableViewController
    : UIPullToReloadTableViewController <UIGestureRecognizerDelegate,
                                         NSURLConnectionDelegate> {
    PentePlayer *player;
    Game *selectedGame;
    BoardViewController *boardController;
    MessagesViewController *messagesViewController;
    InvitationsViewController *invitationsViewController;
    NSString *username, *password;
    NSIndexPath *selectedInvitationIndexPath,
        *selectedPublicInvitationIndexPath;
    UIButton *acceptButton, *cancelButton, *rejectButton, *blockButton;
    BOOL messagesCollapsed, invitationsReceivedCollapsed, activeGamesCollapsed,
        publicInvitationsCollapsed, sentInvitationsCollapsed,
        nonActiveGamesCollapsed, tournamentsCollapsed, kothCollapsed;
    GameTableViewCell *selectedInvitationCell, *selectedPublicInvitationCell;
    BOOL alreadyAskedAboutInvitations;
    int gamesLimit;
    PentePopover *actionPopover;
    PenteSpinnerOverlay *progressView;
    SettingsViewController *settingsViewController;
}
@property(nonatomic, retain) PentePlayer *player;
@property(nonatomic, retain) Game *selectedGame;
@property(nonatomic, retain) BoardViewController *boardController;
@property(nonatomic, retain) MessagesViewController *messagesViewController;
@property(nonatomic, retain)
    InvitationsViewController *invitationsViewController;
@property(nonatomic, retain) NSString *username;
@property(nonatomic, retain) NSString *password;
@property(nonatomic, retain) NSIndexPath *selectedInvitationIndexPath,
    *selectedPublicInvitationIndexPath;
@property(nonatomic, retain) UIButton *acceptButton;
@property(nonatomic, retain) UIButton *rejectButton;
@property(nonatomic, retain) UIButton *cancelButton;
@property(atomic) BOOL messagesCollapsed, invitationsReceivedCollapsed,
    activeGamesCollapsed, publicInvitationsCollapsed, sentInvitationsCollapsed,
    nonActiveGamesCollapsed, alreadyAskedAboutInvitations, tournamentsCollapsed,
    kothCollapsed;
@property(atomic) int gamesLimit;
@property(nonatomic, retain) GameTableViewCell *selectedInvitationCell,
    *selectedPublicInvitationCell;
@property(nonatomic, retain, readwrite) PentePopover *actionPopover;
@property(strong, nonatomic) PenteSpinnerOverlay *progressView;
@property(nonatomic, retain) SettingsViewController *settingsViewController;

- (void)tableView:(UITableView *)tableView
    didSelectRowAtIndexPath:(NSIndexPath *)indexPath;
- (void)sectionTap:(UIGestureRecognizer *)gestureRecognizer;
//- (void) addSectionTapRecogniser: (UITapGestureRecognizer *)
// sectionTapRecogniser toSubViewsOf: (UIView *) headerView;
//- (void) headerTapped: (UIButton*) sender;
- (UIView *)tableView:(UITableView *)tableView
    viewForHeaderInSection:(NSInteger)section;
//- (void)adViewWillLeaveApplication:(GADBannerView *)bannerView;
- (void)refreshDashboard;
- (void)parseMessages;
- (void)toInvitationsWithPlayer:(NSString *)playerName;
/// Dismisses actionPopover (if any), then runs `then` once it is gone.
- (void)dismissActionPopoverThen:(void (^)(void))then;
/// X5: sends a decline still in its undo window now, then calls completion on
/// the main queue once no decline POST is in flight. Settings calls this before
/// logging out or in, so the POST never goes out under another account.
- (void)flushPendingDeclineWithCompletion:(void (^)(void))completion;

@end
