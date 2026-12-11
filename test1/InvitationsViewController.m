//
//  InvitationsViewController.m
//  test1
//
//  Created by rainwolf on 31/12/12.
//  Copyright (c) 2012 Triade. All rights reserved.
//

#import "InvitationsViewController.h"
#import "PenteAlert.h"
#import "PenteNavigationViewController.h"
#import "PenteBanner.h"
#import "penteLive-Swift.h"
#import <QuartzCore/QuartzCore.h>

#define IS_IPHONE_5                                                            \
    (fabs((double)[[UIScreen mainScreen] bounds].size.height - (double)568) <  \
     DBL_EPSILON)

@interface InvitationsViewController ()

@end

@implementation InvitationsViewController
@synthesize games;
@synthesize colors;
@synthesize moveDurations;
@synthesize gameCell;
@synthesize timeCell;
@synthesize opponentCell;
@synthesize ratedSwitch;
@synthesize privateSwitch;
@synthesize playAsCell;
@synthesize playAsLabel;
@synthesize playAsDetailLabel;
@synthesize privateCell;
@synthesize privateCellLabel;
@synthesize ratedLabel, sendLabel;
@synthesize spinner;
@synthesize challengedOpponent;
@synthesize game;
@synthesize openInvitationOnly;
@synthesize restrictionCell;
@synthesize restrictions;

- (id)initWithStyle:(UITableViewStyle)style {
    self = [super initWithStyle:style];
    if (self) {
        // Custom initialization
    }
    return self;
}

- (BOOL)shouldAutorotate {
    UIInterfaceOrientation interfaceOrientation =
        self.view.window.windowScene.interfaceOrientation;
    return (
        (interfaceOrientation != UIInterfaceOrientationPortraitUpsideDown) &&
        (interfaceOrientation != UIInterfaceOrientationLandscapeLeft) &&
        (interfaceOrientation != UIInterfaceOrientationLandscapeRight));
}
- (UIInterfaceOrientationMask)supportedInterfaceOrientations {
    return UIInterfaceOrientationMaskPortrait;
    //    return UIInterfaceOrientationLandscapeLeft |
    //    UIInterfaceOrientationLandscapeRight | UIInterfaceOrientationPortrait;
}

- (void)viewDidLoad {
    [super viewDidLoad];

    // Uncomment the following line to preserve selection between presentations.
    // self.clearsSelectionOnViewWillAppear = NO;

    // Uncomment the following line to display an Edit button in the navigation
    // bar for this view controller. self.navigationItem.rightBarButtonItem =
    // self.editButtonItem;
    [self setTitle:NSLocalizedString(@"Send invitation", nil)];

    games = [[NSArray alloc]
        initWithObjects:@"Pente", @"Keryo-Pente", @"Gomoku", @"D-Pente",
                        @"G-Pente", @"Poof-Pente", @"Connect6", @"Boat-Pente",
                        @"DK-Pente", @"Go", @"Go (9x9)", @"Go (13x13)",
                        @"O-Pente", @"Swap2-Pente", @"Swap2-Keryo", @"Renju",
                        nil];
    colors =
        [[NSArray alloc] initWithObjects:NSLocalizedString(@"white", nil),
                                         NSLocalizedString(@"black", nil), nil];
    restrictions = [[NSArray alloc]
        initWithObjects:NSLocalizedString(@"beginners", nil),
                        NSLocalizedString(@"of any rating", nil),
                        NSLocalizedString(@"not already playing", nil),
                        NSLocalizedString(@"of lower rating", nil),
                        NSLocalizedString(@"of higher rating", nil),
                        NSLocalizedString(@"of similar rating", nil),
                        NSLocalizedString(@"in the same rating class", nil),
                        nil];
    moveDurations = [[NSMutableArray alloc] init];
    for (int i = 1; i < 31; ++i) {
        [moveDurations addObject:[NSString stringWithFormat:@"%i", i]];
    }

    //    invitationMessageView = [[UITextView alloc]
    //    initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width - 40, 44)];
    //    [invitationMessageView setFont:[UIFont systemFontOfSize:15]]; CGRect
    //    frame = invitationMessageView.frame; if (IS_IPHONE_5)
    //        frame.size.height = invitationMessageView.font.lineHeight*13;
    //    else
    //        frame.size.height = invitationMessageView.font.lineHeight*8;
    //    [invitationMessageView setAlpha:0.90];
    //    [invitationMessageView setEditable:YES];
    //    invitationMessageView.clipsToBounds = YES;
    //    invitationMessageView.layer.cornerRadius = 5.0f;
    ////    invitationMessageView.contentInset =
    ///UIEdgeInsetsMake(-7.0,0.0,0,0.0);
    //    [invitationMessageView setFrame:frame];
    //    [invitationMessageView
    //    setAutocapitalizationType:UITextAutocapitalizationTypeNone];
    //    [invitationMessageView
    //    setAutocorrectionType:UITextAutocorrectionTypeNo];
    //    [invitationMessageView setReturnKeyType:UIReturnKeyDone];
    //    [invitationMessageView setDelegate:self];
    //    invitationMessageView.layer.borderWidth = 2.0f;
    //    invitationMessageView.layer.borderColor = [[UIColor grayColor]
    //    CGColor]; self.invitationMessage = @"";
    opponentCell.textField.text = @"";
    challengedOpponent = @"";
    //    game = @"";
    [self.tableView setSeparatorColor:[UIColor blueColor]];
    [self.tableView setSeparatorStyle:UITableViewCellSeparatorStyleSingleLine];

    opponentCell.textLabel.text = NSLocalizedString(@"Opponent:", nil);
    gameCell.textLabel.text = NSLocalizedString(@"Game:", nil);
    timeCell.textLabel.text = NSLocalizedString(@"Days per move:", nil);
    ratedLabel.text = NSLocalizedString(@"Rated", nil);
    restrictionCell.textLabel.text = NSLocalizedString(@"To players", nil);
    playAsCell.textLabel.text = NSLocalizedString(@"Play as", nil);
    privateCellLabel.text = NSLocalizedString(@"Private game", nil);
    sendLabel.text = NSLocalizedString(@"send invitation", nil);

    [self.tableView setContentInset:UIEdgeInsetsMake(-20, 0, 400, 0)];
}

- (void)viewWillDisappear:(BOOL)animated {
    [opponentCell.textField resignFirstResponder];
    [gameCell resign];
    [timeCell resign];
    [playAsCell resign];
    [restrictionCell resign];
    opponentCell.textField.text = @"";
    PenteNavigationViewController *navController =
        (PenteNavigationViewController *)self.navigationController;
    [navController setChallengedUser:@""];
    challengedOpponent = @"";
    game = nil;
    [super viewWillDisappear:animated];
}

- (void)viewWillAppear:(BOOL)animated {
    [spinner setHidden:YES];
    opponentCell.textField.placeholder =
        NSLocalizedString(@"blank to invite anyone", nil);
    //    [super viewWillAppear:animated];
}

- (void)viewDidAppear:(BOOL)animated {
    [self.tableView setScrollEnabled:NO];
    PenteNavigationViewController *navController =
        (PenteNavigationViewController *)self.navigationController;
    [navController setChallengeCancelled:YES];
    self.opponentCell.textField.text = navController.challengedUser;
    [self.opponentCell setNeedsLayout];

    //    if (self.openInvitationOnly) {
    //        NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    //        if (![defaults boolForKey:@"stopGamesLimitHassle"]) {
    //            UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"New
    //            account limit reached." message:@"You cannot accept more
    //            games. You can, however, play more games by posting open
    //            invitations.
    //            \n This limit will gradually increase as you finish more
    //            games." delegate:self cancelButtonTitle:@"Got it."
    //            otherButtonTitles:@"Do not remind me again.", nil]; [alert
    //            setTag: 0]; [alert show];
    //        }
    //
    //        [self.opponentCell setUserInteractionEnabled:NO];
    ////        NSLog(@"kitty no");
    //    } else {
    ////        NSLog(@"kitty yes");
    //        [self.opponentCell setUserInteractionEnabled:YES];
    //    }

    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    gameCell.datarray = games;
    [gameCell.picker reloadAllComponents];

    //    NSLog(@"peep 1%@1", game);
    NSString *cellString = [defaults objectForKey:@"lastInvitedGame"];
    if ((game != nil) && ![game isEqualToString:@""]) {
        [gameCell.detailTextLabel setText:game];
    } else if (cellString) {
        [gameCell.detailTextLabel setText:cellString];
    }
    if ([defaults objectForKey:@"lastInvitedTimeLimit"]) {
        [timeCell.detailTextLabel
            setText:[defaults objectForKey:@"lastInvitedTimeLimit"]];
    }
    [restrictionCell.detailTextLabel
        setText:NSLocalizedString(@"of any rating", nil)];
    if ([defaults objectForKey:@"lastInvitationRestriction"]) {
        NSString *str = [defaults objectForKey:@"lastInvitationRestriction"];
        if ([restrictions indexOfObject:str] != NSNotFound) {
            [restrictionCell.detailTextLabel setText:str];
            [restrictionCell.picker selectRow:[restrictions indexOfObject:str]
                                  inComponent:0
                                     animated:NO];
        }
    }
    [ratedSwitch setOn:![defaults boolForKey:@"lastInvitationRated"]
              animated:YES];
    // playAs (color choice) is enabled for unrated games always, and for rated games only when
    // the server honors the chosen color: Go (TB_GO/TB_GO9/TB_GO13) and Renju (TB_RENJU).
    if (!ratedSwitch.on || [self colorChoiceGameSelected]) {
        playAsCell.userInteractionEnabled = YES;
        playAsLabel.alpha = 1;
        playAsDetailLabel.alpha = 1;
    } else {
        playAsCell.userInteractionEnabled = NO;
        playAsLabel.alpha = 0.5;
        playAsDetailLabel.alpha = 0.5;
    }
    // Private game stays rated-only, independent of game type.
    if (!ratedSwitch.on) {
        privateCell.userInteractionEnabled = YES;
        privateCellLabel.alpha = 1;
        privateSwitch.alpha = 1;
    } else {
        privateCell.userInteractionEnabled = NO;
        privateCellLabel.alpha = 0.5;
        privateSwitch.alpha = 0.5;
        [privateSwitch setOn:NO animated:YES];
    }
    if ([defaults objectForKey:@"lastInvitedColor"]) {
        [playAsCell.detailTextLabel
            setText:[defaults objectForKey:@"lastInvitedColor"]];
    }
    [privateSwitch setOn:[defaults boolForKey:@"lastInvitationPrivate"]];
    [super viewDidAppear:animated];
}

- (void)didReceiveMemoryWarning {
    [super didReceiveMemoryWarning];
    // Dispose of any resources that can be recreated.
}

#pragma mark - Table view data source

//- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView
//{
//    // Return the number of sections.
//}
//
//- (NSInteger)tableView:(UITableView *)tableView
// numberOfRowsInSection:(NSInteger)section
//{
//    // Return the number of rows in the section.
//}
//
//- (UITableViewCell *)tableView:(UITableView *)tableView
// cellForRowAtIndexPath:(NSIndexPath *)indexPath
//{
//}

/*
// Override to support conditional editing of the table view.
- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath
*)indexPath
{
    // Return NO if you do not want the specified item to be editable.
    return YES;
}
*/

/*
// Override to support editing the table view.
- (void)tableView:(UITableView *)tableView
commitEditingStyle:(UITableViewCellEditingStyle)editingStyle
forRowAtIndexPath:(NSIndexPath *)indexPath
{
    if (editingStyle == UITableViewCellEditingStyleDelete) {
        // Delete the row from the data source
        [tableView deleteRowsAtIndexPaths:@[indexPath]
withRowAnimation:UITableViewRowAnimationFade];
    }
    else if (editingStyle == UITableViewCellEditingStyleInsert) {
        // Create a new instance of the appropriate class, insert it into the
array, and add a new row to the table view
    }
}
*/

/*
// Override to support rearranging the table view.
- (void)tableView:(UITableView *)tableView moveRowAtIndexPath:(NSIndexPath
*)fromIndexPath toIndexPath:(NSIndexPath *)toIndexPath
{
}
*/

/*
// Override to support conditional rearranging of the table view.
- (BOOL)tableView:(UITableView *)tableView canMoveRowAtIndexPath:(NSIndexPath
*)indexPath
{
    // Return NO if you do not want the item to be re-orderable.
    return YES;
}
*/

#pragma mark - Table view delegate

//- (BOOL)becomeFirstResponder
//{
//    NSLog(@"kittyResponds");
//    return [super becomeFirstResponder];
//}

- (void)tableView:(UITableView *)tableView
    didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    //    CGFloat tableVisibleHeight = UIScreen.mainScreen.bounds.size.height -
    //    self.navigationController.navigationBar.frame.size.height -
    //    [UIApplication sharedApplication].statusBarFrame.size.height;
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];

    if (indexPath.section == 0) {
        if (indexPath.row == 0) {
            [gameCell doResign];
            [timeCell doResign];
            [playAsCell doResign];
            [restrictionCell doResign];
            CGFloat insetY = -((UITableView *)tableView).contentInset.top;
            [tableView scrollRectToVisible:CGRectMake(0, insetY, 1, 1)
                                  animated:YES];
            [tableView deselectRowAtIndexPath:indexPath animated:NO];
            //            [tableView scrollToRowAtIndexPath:indexPath
            //            atScrollPosition:UITableViewScrollPositionTop
            //            animated:YES];
            [tableView setScrollEnabled:NO];
        }
        if (indexPath.row == 1) {
            [opponentCell.textField resignFirstResponder];
            [timeCell doResign];
            [playAsCell doResign];
            [restrictionCell doResign];
            //            [tableView scrollToRowAtIndexPath:indexPath
            //            atScrollPosition:UITableViewScrollPositionTop
            //            animated:YES];
            gameCell.datarray = games;
            [gameCell.picker reloadAllComponents];

            NSString *cellString = [defaults objectForKey:@"lastInvitedGame"];
            if (cellString) {
                for (int i = 0; i < [games count]; ++i) {
                    if ([[games objectAtIndex:i] isEqualToString:cellString]) {
                        [gameCell.picker selectRow:i
                                       inComponent:0
                                          animated:YES];
                        break;
                    }
                }
            } else {
                [gameCell.picker selectRow:0 inComponent:0 animated:NO];
            }
            [tableView deselectRowAtIndexPath:indexPath animated:NO];

            CGFloat insetY = -((UITableView *)tableView).contentInset.top;
            [tableView scrollRectToVisible:CGRectMake(0, insetY, 1, 1)
                                  animated:YES];
            [tableView setScrollEnabled:YES];
        }
        if (indexPath.row == 2) {
            [gameCell doResign];
            [playAsCell doResign];
            [opponentCell.textField resignFirstResponder];
            [restrictionCell doResign];

            timeCell.datarray = moveDurations;
            [timeCell.picker reloadAllComponents];

            NSString *cellString =
                [defaults objectForKey:@"lastInvitedTimeLimit"];

            if (cellString) {
                for (int i = 0; i < [moveDurations count]; ++i) {
                    if ([[moveDurations objectAtIndex:i]
                            isEqualToString:cellString]) {
                        [timeCell.picker selectRow:i
                                       inComponent:0
                                          animated:YES];
                        break;
                    }
                }
            } else {
                [timeCell.picker selectRow:6 inComponent:0 animated:NO];
            }

            [tableView deselectRowAtIndexPath:indexPath animated:NO];

            [tableView setScrollEnabled:YES];
            //            [tableView scrollToRowAtIndexPath:indexPath
            //            atScrollPosition:UITableViewScrollPositionTop
            //            animated:YES]; CGFloat scrollY = [tableView
            //            rectForRowAtIndexPath:indexPath].origin.y + [tableView
            //            rectForRowAtIndexPath:indexPath].size.height;
            CGFloat scrollY =
                [tableView rectForRowAtIndexPath:indexPath].origin.y;
            [tableView scrollRectToVisible:CGRectMake(0, scrollY, 1, 1)
                                  animated:YES];
        }
        if (indexPath.row == 3) {
            [opponentCell.textField resignFirstResponder];
            [gameCell doResign];
            [timeCell doResign];
            [playAsCell doResign];
            [restrictionCell doResign];

            [ratedSwitch setOn:!ratedSwitch.on animated:YES];
            [self flipRatedSwitch:self];
            CGFloat insetY = -((UITableView *)tableView).contentInset.top;
            [tableView scrollRectToVisible:CGRectMake(0, insetY, 1, 1)
                                  animated:YES];
            [tableView setScrollEnabled:NO];
        }
        if (indexPath.row == 4) {
            [opponentCell.textField resignFirstResponder];
            [gameCell doResign];
            [timeCell doResign];
            [playAsCell doResign];
            restrictionCell.datarray = restrictions;
            [restrictionCell.picker reloadAllComponents];
            [restrictionCell.picker selectRow:0 inComponent:0 animated:YES];

            [tableView setScrollEnabled:YES];
            //            CGFloat scrollY = [tableView
            //            rectForRowAtIndexPath:indexPath].origin.y; [tableView
            //            scrollRectToVisible:CGRectMake(0, scrollY, 1, 1)
            //            animated:YES];
            [tableView
                scrollRectToVisible:[tableView rectForRowAtIndexPath:indexPath]
                           animated:YES];
        }
        if (indexPath.row == 5) {
            [opponentCell.textField resignFirstResponder];
            [gameCell doResign];
            [timeCell doResign];
            [restrictionCell doResign];

            playAsCell.datarray = colors;
            [playAsCell.picker reloadAllComponents];
            [playAsCell.picker
                  selectRow:([playAsCell.detailTextLabel.text
                                 isEqualToString:NSLocalizedString(@"white",
                                                                   nil)]
                                 ? 0
                                 : 1)
                inComponent:0
                   animated:YES];

            [tableView setScrollEnabled:YES];
            CGFloat scrollY =
                [tableView rectForRowAtIndexPath:indexPath].origin.y;
            [tableView scrollRectToVisible:CGRectMake(0, scrollY, 1, 1)
                                  animated:YES];
        }
        if (indexPath.row == 6) {
            [opponentCell.textField resignFirstResponder];
            [gameCell doResign];
            [timeCell doResign];
            [playAsCell doResign];
            [restrictionCell doResign];

            [privateSwitch setOn:!privateSwitch.on animated:YES];
            [self flipPrivateSwitch:self];
            CGFloat insetY = -((UITableView *)tableView).contentInset.top;
            [tableView scrollRectToVisible:CGRectMake(0, insetY, 1, 1)
                                  animated:YES];
            [tableView setScrollEnabled:NO];
        }
    }
    if (indexPath.section == 1) {

        CGFloat insetY = -((UITableView *)tableView).contentInset.top;
        [tableView scrollRectToVisible:CGRectMake(0, insetY, 1, 1)
                              animated:YES];
        [tableView setScrollEnabled:NO];
        [opponentCell.textField resignFirstResponder];
        [gameCell doResign];
        [timeCell doResign];
        [playAsCell doResign];
        [restrictionCell doResign];

        [spinner setHidden:NO];
        [spinner startAnimating];
        [tableView deselectRowAtIndexPath:indexPath animated:NO];
        [NSThread detachNewThreadSelector:@selector(submitInvitation)
                                 toTarget:self
                               withObject:nil];
    }
}

- (void)submitInvitation {

    //    NSLog(@"testkitty %@, %@, %@, %@", opponentCell.detailTextLabel.text,
    //    gameCell.detailTextLabel.text, timeCell.detailTextLabel.text ,
    //    (ratedSwitch.on) ? @"YES" : @"NO");

    NSString *gameString;
    if ([gameCell.detailTextLabel.text isEqualToString:@"Pente"]) {
        gameString = @"51";
    }
    if ([gameCell.detailTextLabel.text isEqualToString:@"Gomoku"]) {
        gameString = @"55";
    }
    if ([gameCell.detailTextLabel.text isEqualToString:@"D-Pente"]) {
        gameString = @"57";
    }
    if ([gameCell.detailTextLabel.text isEqualToString:@"G-Pente"]) {
        gameString = @"59";
    }
    if ([gameCell.detailTextLabel.text isEqualToString:@"Boat-Pente"]) {
        gameString = @"65";
    }
    if ([gameCell.detailTextLabel.text isEqualToString:@"Poof-Pente"]) {
        gameString = @"61";
    }
    if ([gameCell.detailTextLabel.text isEqualToString:@"Connect6"]) {
        gameString = @"63";
    }
    if ([gameCell.detailTextLabel.text isEqualToString:@"Keryo-Pente"]) {
        gameString = @"53";
    }
    if ([gameCell.detailTextLabel.text isEqualToString:@"DK-Pente"]) {
        gameString = @"67";
    }
    if ([gameCell.detailTextLabel.text isEqualToString:@"Go"]) {
        gameString = @"69";
    }
    if ([gameCell.detailTextLabel.text isEqualToString:@"Go (9x9)"]) {
        gameString = @"71";
    }
    if ([gameCell.detailTextLabel.text isEqualToString:@"Go (13x13)"]) {
        gameString = @"73";
    }
    if ([gameCell.detailTextLabel.text isEqualToString:@"O-Pente"]) {
        gameString = @"75";
    }
    if ([gameCell.detailTextLabel.text isEqualToString:@"Swap2-Pente"]) {
        gameString = @"77";
    }
    if ([gameCell.detailTextLabel.text isEqualToString:@"Swap2-Keryo"]) {
        gameString = @"79";
    }
    if ([gameCell.detailTextLabel.text isEqualToString:@"Renju"]) {
        gameString = @"81";
    }

    NSString *restrictString = @"A";
    if ([restrictionCell.detailTextLabel.text
            isEqualToString:NSLocalizedString(@"of any rating", nil)]) {
        restrictString = @"A";
    }
    if ([restrictionCell.detailTextLabel.text
            isEqualToString:NSLocalizedString(@"not already playing", nil)]) {
        restrictString = @"N";
    }
    if ([restrictionCell.detailTextLabel.text
            isEqualToString:NSLocalizedString(@"of lower rating", nil)]) {
        restrictString = @"L";
    }
    if ([restrictionCell.detailTextLabel.text
            isEqualToString:NSLocalizedString(@"of higher rating", nil)]) {
        restrictString = @"H";
    }
    if ([restrictionCell.detailTextLabel.text
            isEqualToString:NSLocalizedString(@"of similar rating", nil)]) {
        restrictString = @"S";
    }
    if ([restrictionCell.detailTextLabel.text
            isEqualToString:NSLocalizedString(@"in the same rating class",
                                              nil)]) {
        restrictString = @"C";
    }
    if ([restrictionCell.detailTextLabel.text
            isEqualToString:NSLocalizedString(@"beginners", nil)]) {
        restrictString = @"B";
    }

    //    NSLog(@"kitty hi? %@", opponentCell.textField.text);
    NSString *post = [NSString
        stringWithFormat:@"invitationRestriction=%@&invitee=%@&game=%@&"
                         @"daysPerMove=%@&rated=%@"
                         @"&playAs=%@&privateGame=%@&inviterMessage=&mobile=",
                         restrictString, opponentCell.textField.text,
                         gameString, timeCell.detailTextLabel.text,
                         (ratedSwitch.on) ? @"Y" : @"N",
                         ([playAsDetailLabel.text
                             isEqualToString:NSLocalizedString(@"white", nil)])
                             ? @"1"
                             : @"2",
                         (privateSwitch.on) ? @"Y" : @"N"];
    NSData *postData = [post dataUsingEncoding:NSASCIIStringEncoding
                          allowLossyConversion:YES];
    NSString *postLength =
        [NSString stringWithFormat:@"%lu", (unsigned long)[postData length]];

    NSMutableURLRequest *request = [[NSMutableURLRequest alloc] init];
    NSURL *url =
        [NSURL URLWithString:@"https://www.pente.org/gameServer/tb/newGame"];
    if (development) {
        url = [NSURL URLWithString:@"https://localhost/gameServer/tb/newGame"];
    }
    [request setURL:url];
    [request setHTTPMethod:@"POST"];
    [request setValue:postLength forHTTPHeaderField:@"Content-Length"];
    [request setValue:@"application/x-www-form-urlencoded"
        forHTTPHeaderField:@"Content-Type"];
    [request setHTTPBody:postData];
    [request setTimeoutInterval:7.0];
    [PenteHTTPClient sendRequest:request completion:^(NSData *responseData, NSURLResponse *response, NSError *error) {
        NSString *dashboardString =
            responseData ? [[NSString alloc] initWithData:responseData
                                                 encoding:NSUTF8StringEncoding]
                         : @"";
        NSString *invitee = opponentCell.textField.text;

        [spinner stopAnimating];

        if (error && [PenteErrors wasCertainlyNotSent:error]) {
            // X4: the request never reached the server, so Retry is safe.
            [PenteAlert showWithTitle:NSLocalizedString(@"Invitation not sent", nil)
                              message:[PenteErrors messageFor:error]
                    cancelButtonTitle:NSLocalizedString(@"Cancel", nil)
                    otherButtonTitles:@[ NSLocalizedString(@"Retry", nil) ]
                              handler:^(NSInteger buttonIndex) {
                                  if (buttonIndex == 1) {
                                      [spinner setHidden:NO];
                                      [spinner startAnimating];
                                      [self submitInvitation];
                                  }
                              }];
            return;
        } else if (error && ![PenteErrors isHTTPStatusError:error response:response]) {
            // X4: timeout or dropped connection: the invitation may exist now.
            // No Retry (it could create a duplicate); home shows server truth.
            [PenteAlert showWithTitle:NSLocalizedString(@"Invitation not confirmed", nil)
                              message:NSLocalizedString(@"pente.org did not answer in time. Check "
                                                        @"your sent invitations before sending "
                                                        @"it again.",
                                                        nil)
                    cancelButtonTitle:NSLocalizedString(@"OK", nil)];
            return;
        } else if ([dashboardString
                       rangeOfString:[NSString
                                         stringWithFormat:@"Player not found: %@",
                                                          invitee]]
                       .length != 0) {
            [PenteAlert
                    showWithTitle:NSLocalizedString(@"Error", nil)
                          message:
                              [NSString
                                  stringWithFormat:
                                      NSLocalizedString(
                                          @"The username %@ does not exist.",
                                          nil),
                                      invitee]
                cancelButtonTitle:NSLocalizedString(@"OK", nil)];
        } else if (error ||
                   ![PenteErrors isMobileSuccessWithBody:dashboardString
                                                     url:response.URL]) {
            // X4: server refusals (self-invite, ignored, KotH limits, expired
            // session, any HTTP error status) used to look like success. Show
            // the server's own text. (error here is an HTTP status error.)
            NSString *serverText =
                [PenteErrors serverFailureTextIn:dashboardString
                                          prefix:@"Creating set failed:"];
            [PenteAlert showWithTitle:NSLocalizedString(@"Invitation not sent", nil)
                              message:serverText
                                          ?: NSLocalizedString(@"pente.org could not create "
                                                               @"this invitation. Please try "
                                                               @"again.",
                                                               nil)
                    cancelButtonTitle:NSLocalizedString(@"OK", nil)];
        } else {
            PenteNavigationViewController *navController =
                (PenteNavigationViewController *)self.navigationController;
            [navController setDidMove:YES];
            [navController setChallengeCancelled:YES];

            NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
            if ([invitee length] == 0) {
                // Open-invitation credit, now only after the server accepted it.
                long openInvitationsLimit =
                    [defaults integerForKey:@"openInvitationsLimit"];
                [defaults setInteger:openInvitationsLimit + 2
                              forKey:@"openInvitationsLimit"];
            }
            if ([invitee length] > 0) {
                NSString *opponent = [invitee lowercaseString];
                NSMutableArray *invitedHistory =
                    [[defaults objectForKey:@"invitedHistory"] mutableCopy];
                if (invitedHistory) {
                    int i = 0;
                    for (i = 0; i < [invitedHistory count]; ++i) {
                        if ([[invitedHistory objectAtIndex:i]
                                localizedCaseInsensitiveCompare:invitee] ==
                            NSOrderedDescending)
                            break;
                    }
                    if (![invitedHistory containsObject:opponent]) {
                        [invitedHistory insertObject:opponent atIndex:i];
                    }
                } else {
                    invitedHistory = [NSMutableArray arrayWithObject:opponent];
                }
                [defaults setObject:invitedHistory forKey:@"invitedHistory"];
                [opponentCell setInvitedHistory:invitedHistory];
            }
            [defaults setObject:gameCell.detailTextLabel.text
                         forKey:@"lastInvitedGame"];
            [defaults setObject:restrictionCell.detailTextLabel.text
                         forKey:@"lastInvitationRestriction"];
            [defaults setObject:timeCell.detailTextLabel.text
                         forKey:@"lastInvitedTimeLimit"];
            [defaults setBool:!ratedSwitch.on forKey:@"lastInvitationRated"];
            [defaults setObject:playAsCell.detailTextLabel.text
                         forKey:@"lastInvitedColor"];
            [defaults setBool:privateSwitch.on forKey:@"lastInvitationPrivate"];

            NSString *confirmation =
                [invitee length] > 0
                    ? [NSString stringWithFormat:NSLocalizedString(@"Invitation sent to %@", nil),
                                                 invitee]
                    : NSLocalizedString(@"Open invitation posted", nil);
            [navController popViewControllerAnimated:NO];
            [PenteBanner showNotificationInViewController:navController
                                                    title:confirmation
                                                 subtitle:nil
                                                     type:PenteBannerTypeSuccess
                                                 duration:PenteBannerDurationAutomatic
                                     canBeDismissedByUser:YES];
            [NotificationPermission askInContext];
        }
    }];
}

//- (NSString *)tableView:(UITableView *)tableView
// titleForHeaderInSection:(NSInteger)section
//{
//}

- (IBAction)flipPrivateSwitch:(id)sender {
    CGFloat insetY = -((UITableView *)self.tableView).contentInset.top;
    [self.tableView scrollRectToVisible:CGRectMake(0, insetY, 1, 1)
                               animated:YES];
    [self.tableView setScrollEnabled:NO];
    [opponentCell.textField resignFirstResponder];
    [gameCell doResign];
    [timeCell doResign];
    [playAsCell doResign];
    [restrictionCell doResign];
}

// Games whose chosen color the server honors even for RATED invites (single game with the chosen
// color): Go and Renju. Matched by the game cell's display string (no game id at gating time).
- (BOOL)colorChoiceGameSelected {
    NSString *g = gameCell.detailTextLabel.text;
    return [g isEqualToString:@"Go"] ||
           [g isEqualToString:@"Go (9x9)"] ||
           [g isEqualToString:@"Go (13x13)"] ||
           [g isEqualToString:@"Renju"];
}

- (IBAction)flipRatedSwitch:(id)sender {
    CGFloat insetY = -((UITableView *)self.tableView).contentInset.top;
    [self.tableView scrollRectToVisible:CGRectMake(0, insetY, 1, 1)
                               animated:YES];
    [self.tableView setScrollEnabled:NO];
    // playAs (color choice) is enabled for unrated games always, and for rated games only when
    // the server honors the chosen color: Go (TB_GO/TB_GO9/TB_GO13) and Renju (TB_RENJU).
    if (!ratedSwitch.on || [self colorChoiceGameSelected]) {
        playAsCell.userInteractionEnabled = YES;
        playAsLabel.alpha = 1;
        playAsDetailLabel.alpha = 1;
    } else {
        playAsCell.userInteractionEnabled = NO;
        playAsLabel.alpha = 0.5;
        playAsDetailLabel.alpha = 0.5;
    }
    // Private game stays rated-only, independent of game type.
    if (!ratedSwitch.on) {
        privateCell.userInteractionEnabled = YES;
        privateCellLabel.alpha = 1;
        privateSwitch.alpha = 1;
    } else {
        privateCell.userInteractionEnabled = NO;
        privateCellLabel.alpha = 0.5;
        privateSwitch.alpha = 0.5;
        [privateSwitch setOn:NO animated:YES];
    }
    [opponentCell.textField resignFirstResponder];
    [self.gameCell doResign];
    [timeCell doResign];
    [playAsCell doResign];
    [restrictionCell doResign];
}

- (NSString *)URLEncodedString_ch:(NSString *)input {
    NSMutableString *output = [NSMutableString string];
    const unsigned char *source = (const unsigned char *)[input UTF8String];
    int sourceLen = (int)strlen((const char *)source);
    for (int i = 0; i < sourceLen; ++i) {
        const unsigned char thisChar = source[i];
        if (thisChar == ' ') {
            [output appendString:@"+"];
        } else if (thisChar == '.' || thisChar == '-' || thisChar == '_' ||
                   thisChar == '~' || (thisChar >= 'a' && thisChar <= 'z') ||
                   (thisChar >= 'A' && thisChar <= 'Z') ||
                   (thisChar >= '0' && thisChar <= '9')) {
            [output appendFormat:@"%c", thisChar];
        } else {
            [output appendFormat:@"%%%02X", thisChar];
        }
    }
    return output;
}

@end
