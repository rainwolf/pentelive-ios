//
//  PentePlayer.m
//  test1
//
//  Created by rainwolf on 14/12/12.
//  Copyright (c) 2012 Triade. All rights reserved.
//

#import "PentePlayer.h"
#import <UIKit/UIKit.h>
#import "penteLive-Swift.h"

// Reads the compile-time `development` macro (PentePlayer.h) so Swift, which
// can't import the macro, derives the same flag via `developmentEnabled()`.
BOOL developmentEnabled(void) { return development; }

@interface Game () {
    GameKind *_gameKindCache;
}
@end

@implementation Game
@synthesize setID;
@synthesize gameID;
@synthesize gameType;
@synthesize opponentName;
@synthesize opponentRating;
@synthesize myColor;
@synthesize remainingTime;
@synthesize localizedTime;
@synthesize ratedNot;
@synthesize localizedRatedNot;
@synthesize privateGame;
@synthesize nameColor;
@synthesize crown;

// Derived from `gameType` on read and rebuilt whenever the cached raw string no
// longer equals the current one, so every writer (setter, Swift property set,
// KVC, direct ivar) is covered and the kind can never be stale. A nil gameType
// maps to "": every legacy check on nil was NO, and every check on "" is NO.
- (GameKind *)gameKind {
    @synchronized(self) {
        NSString *raw = gameType ?: @"";
        if (_gameKindCache == nil ||
            ![_gameKindCache.rawGameType isEqualToString:raw]) {
            _gameKindCache = [[GameKind alloc] initWithGameType:raw];
        }
        return _gameKindCache;
    }
}

- (NSString *)localizedTimeString {
    if (!localizedTime) {
        if ([remainingTime containsString:@"minutes"]) {
            NSArray<NSString *> *splitTime =
                [remainingTime componentsSeparatedByString:@" "];
            NSString *hour = [splitTime objectAtIndex:0],
                     *minutes = [splitTime objectAtIndex:2];
            if ([hour isEqualToString:@"1"] && [minutes isEqualToString:@"1"]) {
                localizedTime = [NSString
                    stringWithFormat:NSLocalizedString(@"%@ hour, %@ minute",
                                                       nil),
                                     hour, minutes];
            } else if ([hour isEqualToString:@"1"]) {
                localizedTime = [NSString
                    stringWithFormat:NSLocalizedString(@"%@ hour, %@ minutes",
                                                       nil),
                                     hour, minutes];
            } else if ([minutes isEqualToString:@"1"]) {
                localizedTime = [NSString
                    stringWithFormat:NSLocalizedString(@"%@ hours, %@ minute",
                                                       nil),
                                     hour, minutes];
            } else {
                localizedTime = [NSString
                    stringWithFormat:NSLocalizedString(@"%@ hours, %@ minutes",
                                                       nil),
                                     hour, minutes];
            }
        } else if ([remainingTime containsString:@"hours"]) {
            NSArray<NSString *> *splitTime =
                [remainingTime componentsSeparatedByString:@" "];
            NSString *hour = [splitTime objectAtIndex:2],
                     *days = [splitTime objectAtIndex:0];
            if ([hour isEqualToString:@"1"] && [days isEqualToString:@"1"]) {
                localizedTime = [NSString
                    stringWithFormat:NSLocalizedString(@"%@ day, %@ hour", nil),
                                     days, hour];
            } else if ([hour isEqualToString:@"1"]) {
                localizedTime = [NSString
                    stringWithFormat:NSLocalizedString(@"%@ days, %@ hour",
                                                       nil),
                                     days, hour];
            } else if ([days isEqualToString:@"1"]) {
                localizedTime = [NSString
                    stringWithFormat:NSLocalizedString(@"%@ day, %@ hours",
                                                       nil),
                                     days, hour];
            } else {
                localizedTime = [NSString
                    stringWithFormat:NSLocalizedString(@"%@ days, %@ hours",
                                                       nil),
                                     days, hour];
            }
        } else {
            NSString *days = [remainingTime
                substringToIndex:[remainingTime rangeOfString:@"days"]
                                     .location];
            if ([days isEqualToString:@"1"]) {
                localizedTime = [NSString
                    stringWithFormat:NSLocalizedString(@"%@ day per move", nil),
                                     days];
            } else {
                localizedTime = [NSString
                    stringWithFormat:NSLocalizedString(@"%@ days per move",
                                                       nil),
                                     days];
            }
        }
    }
    return localizedTime;
}
- (NSString *)localizedRatedNot {
    if (!localizedRatedNot) {
        if ([ratedNot isEqualToString:@"Rated"]) {
            localizedRatedNot = NSLocalizedString(@"Rated", nil);
        } else if ([ratedNot isEqualToString:@"Not Rated"]) {
            localizedRatedNot = NSLocalizedString(@"Not Rated", nil);
        } else if ([ratedNot isEqualToString:@"KotH"]) {
            localizedRatedNot = NSLocalizedString(@"KotH", nil);
        } else if ([ratedNot isEqualToString:@"Tournament"]) {
            localizedRatedNot = NSLocalizedString(@"Tournament", nil);
        } else if ([ratedNot isEqualToString:@"Rated, beginner"]) {
            localizedRatedNot = NSLocalizedString(@"Rated, beginner", nil);
        } else if ([ratedNot isEqualToString:@"Not Rated, beginner"]) {
            localizedRatedNot = NSLocalizedString(@"Not Rated, beginner", nil);
        }
    }
    return localizedRatedNot;
}

- (NSAttributedString *)attributedName {
    NSMutableAttributedString *txtStr;
    if ([opponentName isEqualToString:@"Anyone"]) {
        txtStr = [[NSMutableAttributedString alloc]
            initWithString:NSLocalizedString(@"Anyone", nil)];
    } else {
        txtStr =
            [[NSMutableAttributedString alloc] initWithString:opponentName];
    }
    if (![nameColor isEqual:UIColorFromRGB(0)]) {
        [txtStr addAttribute:NSFontAttributeName
                       value:[UIFont fontWithName:@"HelveticaNeue-Bold" size:16]
                       range:NSMakeRange(0, [txtStr length])];
        // V12: same donor hue, lightness adjusted for the current background.
        [txtStr addAttribute:NSForegroundColorAttributeName
                       value:[PenteColors readableNameColor:nameColor]
                       range:NSMakeRange(0, [txtStr length])];
    } else {
        [txtStr addAttribute:NSFontAttributeName
                       value:[UIFont fontWithName:@"HelveticaNeue" size:16]
                       range:NSMakeRange(0, [txtStr length])];
    }
    [txtStr appendAttributedString:[[NSMutableAttributedString alloc]
                                       initWithString:@" "]];
    if (crown > 0) {
        NSTextAttachment *textAttachment = [[NSTextAttachment alloc] init];
        switch (crown) {
        case 1:
            textAttachment.image = [UIImage imageNamed:@"crown.gif"];
            break;
        case 2:
            textAttachment.image = [UIImage imageNamed:@"scrown.gif"];
            break;
        case 3:
            textAttachment.image = [UIImage imageNamed:@"bcrown.gif"];
            break;
        default:
            if (crown > 3) {
                textAttachment.image = [UIImage
                    imageNamed:[NSString
                                   stringWithFormat:@"kothcrown%i", crown - 3]];
            }
            break;
        }
        NSAttributedString *crownStr =
            [NSAttributedString attributedStringWithAttachment:textAttachment];
        [txtStr appendAttributedString:crownStr];
    }
    return txtStr;
}

- (NSAttributedString *)ratingString {
    int ratingInt = [opponentRating intValue];
    UIColor *ratingColor;
    if (ratingInt >= 1900) {
        ratingColor = [UIColor redColor];
    } else if (ratingInt >= 1700) {
        ratingColor = [UIColor colorWithRed:0.98
                                      green:0.96
                                       blue:0.03
                                      alpha:1.0];
    } else if (ratingInt >= 1400) {
        ratingColor = [UIColor blueColor];
    } else if (ratingInt >= 1000) {
        ratingColor = [UIColor colorWithRed:30.0 / 255
                                      green:130.0 / 255
                                       blue:76.0 / 255
                                      alpha:1.0];
    } else {
        ratingColor = [UIColor grayColor];
    }
    NSMutableAttributedString *txtStr =
        [[NSMutableAttributedString alloc] initWithString:@"\u25A0 "];
    [txtStr addAttribute:NSForegroundColorAttributeName
                   value:ratingColor
                   range:NSMakeRange(0, 1)];
    if ([opponentRating length] < 4) {
        [txtStr appendAttributedString:[[NSAttributedString alloc]
                                           initWithString:@"  "]];
    }
    [txtStr addAttribute:NSFontAttributeName
                   value:[UIFont fontWithName:@"HelveticaNeue-Bold" size:12.f]
                   range:NSMakeRange(0, 1)];
    [txtStr appendAttributedString:[[NSAttributedString alloc]
                                       initWithString:opponentRating]];
    return txtStr;
}

@end

@implementation Message
@synthesize messageID;
@synthesize author;
@synthesize subject;
@synthesize timeStamp;
@synthesize unread;
@synthesize nameColor;
@synthesize crown;
- (NSAttributedString *)attributedName {
    NSMutableAttributedString *txtStr;
    txtStr = [[NSMutableAttributedString alloc] initWithString:author];
    if (![nameColor isEqual:UIColorFromRGB(0)]) {
        [txtStr addAttribute:NSFontAttributeName
                       value:[UIFont fontWithName:@"HelveticaNeue-Bold" size:16]
                       range:NSMakeRange(0, [txtStr length])];
        // V12: same donor hue, lightness adjusted for the current background.
        [txtStr addAttribute:NSForegroundColorAttributeName
                       value:[PenteColors readableNameColor:nameColor]
                       range:NSMakeRange(0, [txtStr length])];
    } else {
        [txtStr addAttribute:NSFontAttributeName
                       value:[UIFont fontWithName:@"HelveticaNeue" size:16]
                       range:NSMakeRange(0, [txtStr length])];
    }
    [txtStr appendAttributedString:[[NSMutableAttributedString alloc]
                                       initWithString:@" "]];
    if (crown > 0) {
        NSTextAttachment *textAttachment = [[NSTextAttachment alloc] init];
        switch (crown) {
        case 1:
            textAttachment.image = [UIImage imageNamed:@"crown.gif"];
            break;
        case 2:
            textAttachment.image = [UIImage imageNamed:@"scrown.gif"];
            break;
        case 3:
            textAttachment.image = [UIImage imageNamed:@"bcrown.gif"];
            break;
        default:
            if (crown > 3) {
                textAttachment.image = [UIImage
                    imageNamed:[NSString
                                   stringWithFormat:@"kothcrown%i", crown - 3]];
            }
            break;
        }
        NSAttributedString *crownStr =
            [NSAttributedString attributedStringWithAttachment:textAttachment];
        [txtStr appendAttributedString:crownStr];
    }
    return txtStr;
}

+ (NSString *)replaceSmileys:(NSString *)message {
    NSString *tmpStrComma = [message stringByReplacingOccurrencesOfString:@"\\1"
                                                               withString:@","];
    NSString *tmpStrQuote =
        [tmpStrComma stringByReplacingOccurrencesOfString:@"\\2"
                                               withString:@"\""];
    NSString *tmpStrAmp =
        [tmpStrQuote stringByReplacingOccurrencesOfString:@"&amp;#38;"
                                               withString:@"&"];
    NSString *tmpStrSmiley =
        [tmpStrAmp stringByReplacingOccurrencesOfString:
                       @"<img border='0' "
                       @"src='http://[host]/gameServer/forums/images/emoticons/"
                       @"happy.gif' alt=''>"
                                             withString:@":)"];
    NSString *tmpStrWink =
        [tmpStrSmiley stringByReplacingOccurrencesOfString:
                          @"<img border='0' "
                          @"src='http://[host]/gameServer/forums/images/"
                          @"emoticons/wink.gif' alt=''>"
                                                withString:@";)"];
    NSString *tmpStrTongue = [tmpStrWink
        stringByReplacingOccurrencesOfString:
            @"<img border='0' "
            @"src='http://[host]/gameServer/forums/images/emoticons/"
            @"silly.gif' alt=''>"
                                  withString:@":p"];
    NSString *tmpStrGrin =
        [tmpStrTongue stringByReplacingOccurrencesOfString:
                          @"<img border='0' "
                          @"src='http://[host]/gameServer/forums/images/"
                          @"emoticons/grin.gif' alt=''>"
                                                withString:@":D"];
    NSString *tmpStrSad =
        [tmpStrGrin stringByReplacingOccurrencesOfString:
                        @"<img border='0' "
                        @"src='http://[host]/gameServer/forums/"
                        @"images/emoticons/sad.gif' alt=''>"
                                              withString:@":("];
    NSString *tmpStrLove =
        [tmpStrSad stringByReplacingOccurrencesOfString:
                       @"<img border='0' "
                       @"src='http://[host]/gameServer/forums/"
                       @"images/emoticons/love.gif' alt=''>"
                                             withString:@"<3"];
    NSString *tmpStrMischief = [tmpStrLove
        stringByReplacingOccurrencesOfString:
            @"<img border='0' "
            @"src='http://[host]/gameServer/forums/images/emoticons/"
            @"mischief.gif' alt=''>"
                                  withString:@";\\"];
    NSString *tmpStrCool =
        [tmpStrMischief stringByReplacingOccurrencesOfString:
                            @"<img border='0' "
                            @"src='http://[host]/gameServer/forums/images/"
                            @"emoticons/cool.gif' alt=''>"
                                                  withString:@"B)"];
    NSString *tmpStrDevil = [tmpStrCool
        stringByReplacingOccurrencesOfString:
            @"<img border='0' "
            @"src='http://[host]/gameServer/forums/images/emoticons/"
            @"devil.gif' alt=''>"
                                  withString:@">:)"];
    NSString *tmpStrAngry = [tmpStrDevil
        stringByReplacingOccurrencesOfString:
            @"<img border='0' "
            @"src='http://[host]/gameServer/forums/images/emoticons/"
            @"angry.gif' alt=''>"
                                  withString:@"X("];
    NSString *tmpStrLaugh = [tmpStrAngry
        stringByReplacingOccurrencesOfString:
            @"<img border='0' "
            @"src='http://[host]/gameServer/forums/images/emoticons/"
            @"laugh.gif' alt=''>"
                                  withString:@":^O"];
    NSString *tmpStrBlush = [tmpStrLaugh
        stringByReplacingOccurrencesOfString:
            @"<img border='0' "
            @"src='http://[host]/gameServer/forums/images/emoticons/"
            @"blush.gif' alt=''>"
                                  withString:@":8)"];
    NSString *tmpStrCry = [tmpStrBlush
        stringByReplacingOccurrencesOfString:
            @"<img border='0' "
            @"src='http://[host]/gameServer/forums/images/emoticons/"
            @"cry.gif' alt=''>"
                                  withString:@":'("];
    NSString *tmpStrConfused =
        [tmpStrCry stringByReplacingOccurrencesOfString:
                       @"<img border='0' "
                       @"src='http://[host]/gameServer/forums/images/emoticons/"
                       @"confused.gif' alt=''>"
                                             withString:@"?:|"];
    NSString *tmpStrShocked =
        [tmpStrConfused stringByReplacingOccurrencesOfString:
                            @"<img border='0' "
                            @"src='http://[host]/gameServer/forums/images/"
                            @"emoticons/shocked.gif' alt=''>"
                                                  withString:@":O"];
    NSString *tmpStrPlain =
        [tmpStrShocked stringByReplacingOccurrencesOfString:
                           @"<img border='0' "
                           @"src='http://[host]/gameServer/forums/images/"
                           @"emoticons/plain.gif' alt=''>"
                                                 withString:@":|"];
    return [tmpStrPlain stringByReplacingOccurrencesOfString:@"\\1"
                                                  withString:@","];
}
@end

@implementation RatingStat
@synthesize game, rating, totalGames, lastPlayed;
@synthesize crown, gameId;
@end

@implementation Tournament
@synthesize name, tournamentID, tournamentState, date, round, game;
@end

@implementation KingOfTheHill
@synthesize game, numPlayers, currentKing;
@synthesize member, king, canSendOpen;
@synthesize gameId;

@end

@implementation PentePlayer
@synthesize playerName;
@synthesize invitations, sentInvitations, activeGames, nonActiveGames,
    publicInvitations, messages, ratingStats, tournaments, hills;
//@synthesize showAds, subscriber;
@synthesize dbAccess, emailMe, personalizeAds;
@synthesize avatars;
@synthesize pendingAvatarChecks;
@synthesize myColor;
@synthesize tbHills, tbRatings;
@synthesize onlinePlayers;

- (id)init {
    self = [super init];
    if (self) {
        invitations = [[NSMutableArray alloc] init];
        sentInvitations = [[NSMutableArray alloc] init];
        activeGames = [[NSMutableArray alloc] init];
        nonActiveGames = [[NSMutableArray alloc] init];
        publicInvitations = [[NSMutableArray alloc] init];
        messages = [[NSMutableArray alloc] init];
        ratingStats = [[NSMutableArray alloc] init];
        tournaments = [[NSMutableArray alloc] init];
        hills = [[NSMutableArray alloc] init];
        avatars = [[NSMutableDictionary alloc] init];
        showAds = YES;
        subscriber = NO;
        dbAccess = NO;
        emailMe = YES;
        playerName = @"guest";

        pendingAvatarChecks = [[NSMutableArray alloc] init];

        onlinePlayers = [[NSDictionary alloc] init];
    }
    return self;
}

- (void)addUser:(NSString *)username {
    if ([pendingAvatarChecks containsObject:username]) {
        return;
    }
    [pendingAvatarChecks addObject:username];

    NSCharacterSet *allowed = [NSCharacterSet URLQueryAllowedCharacterSet];
    NSString *encodedName =
        [username stringByAddingPercentEncodingWithAllowedCharacters:allowed];
    NSURL *url = [NSURL
        URLWithString:[NSString
                          stringWithFormat:
                              @"https://www.pente.org/gameServer/avatar?name=%@",
                              encodedName]];
    NSURLRequest *avatarRequest = [NSURLRequest requestWithURL:url];
    // Same image scale AFImageResponseSerializer used.
    CGFloat imageScale = [[UIScreen mainScreen] scale];
    NSSet *imageContentTypes = [NSSet
        setWithObjects:@"image/tiff", @"image/jpeg", @"image/gif", @"image/png",
                       @"image/ico", @"image/x-icon", @"image/bmp",
                       @"image/x-bmp", @"image/x-xbitmap", @"image/x-win-bitmap",
                       nil];

    __weak typeof(self) weakSelf = self;
    NSURLSessionDataTask *task = [[NSURLSession sharedSession]
        dataTaskWithRequest:avatarRequest
          completionHandler:^(NSData *data, NSURLResponse *response,
                              NSError *error) {
                    __strong typeof(weakSelf) strongSelf = weakSelf;
                    if (!strongSelf) {
                        return;
                    }
                    // Mirrors AFImageResponseSerializer: no image on a
                    // transport error or a non-image body; otherwise decode
                    // at screen scale.
                    UIImage *responseObject = nil;
                    if (!error && data.length > 0 &&
                        [imageContentTypes containsObject:response.MIMEType]) {
                        UIImage *decoded = [UIImage imageWithData:data];
                        if (decoded.images || !decoded.CGImage) {
                            responseObject = decoded;
                        } else {
                            responseObject = [UIImage
                                imageWithCGImage:decoded.CGImage
                                           scale:imageScale
                                     orientation:decoded.imageOrientation];
                        }
                    }
                    dispatch_async(dispatch_get_main_queue(), ^{
                        [strongSelf.pendingAvatarChecks removeObject:username];
                        if ([responseObject isKindOfClass:[UIImage class]]) {
                            [strongSelf.avatars setObject:responseObject
                                                   forKey:username];
                            if (strongSelf.onAvatarLoaded) {
                                strongSelf.onAvatarLoaded(username);
                            }
//                        } else {
//                            NSLog(@"Avatar for %@ failed: %@", username, error);
                        }
                    });
                }];
    [task resume];
}

- (NSAttributedString *)markIfOnline:(NSString *)name
                   andAttributedName:(NSAttributedString *)attributedString {
    if ([onlinePlayers objectForKey:name]) {
        NSMutableAttributedString *tmpStr = [[NSMutableAttributedString alloc]
            initWithAttributedString:attributedString];
        [tmpStr appendAttributedString:
                    [[NSMutableAttributedString alloc]
                        initWithString:[NSString stringWithFormat:@" \u25CF"]]];
        [tmpStr addAttribute:NSForegroundColorAttributeName
                       value:[UIColor greenColor]
                       range:NSMakeRange([tmpStr length] - 1, 1)];
        return tmpStr;
    }
    return attributedString;
}

- (BOOL)showAds {
    if (development) {
        return YES;
    }
    return showAds;
}
- (BOOL)subscriber {
    //    return NO;
    if (development) {
        return NO;
    }
    return subscriber;
}
- (void)setShowAds:(BOOL)showAdss {
    showAds = showAdss;
}
- (void)setSubscriber:(BOOL)subscribers {
    subscriber = subscribers;
}

@end
