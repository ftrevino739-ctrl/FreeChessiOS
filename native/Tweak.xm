#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import "engine.h"

// Minimal FreeChess native tweak skeleton.
// Stockfish linked via engine.mm (bridge from chess-assistant).
// Full board FEN/arrows/auto-move need Chess.com private hooks (upstream Tweak.xm).

static UIWindow *gWin;
static UILabel *gStatus;

static void setStatus(NSString *s) {
    dispatch_async(dispatch_get_main_queue(), ^{
        gStatus.text = s;
    });
}

@interface FCAssist : NSObject
@end
@implementation FCAssist
+ (void)onTap {
    EngineStart();
    const char *fen = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1";
    setStatus(@"Stockfish searching...");
    EngineGo(fen, 12, 1500, 1, ^(const EngineLine *lines, int count) {
        if (count < 1) {
            setStatus(@"No move");
            return;
        }
        NSString *msg = [NSString stringWithFormat:@"best %s  score=%d%s",
            lines[0].move, lines[0].score, lines[0].isMate ? " mate" : " cp"];
        setStatus(msg);
    });
}
@end

static void ensureUI(void) {
    if (gWin) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (gWin) return;
        UIWindowScene *scene = nil;
        for (UIScene *sc in UIApplication.sharedApplication.connectedScenes) {
            if ([sc isKindOfClass:[UIWindowScene class]]) { scene = (UIWindowScene *)sc; break; }
        }
        if (scene) gWin = [[UIWindow alloc] initWithWindowScene:scene];
        else gWin = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
        gWin.windowLevel = UIWindowLevelAlert + 1;
        gWin.backgroundColor = [UIColor clearColor];
        gWin.userInteractionEnabled = YES;
        gWin.hidden = NO;

        UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
        btn.frame = CGRectMake(UIScreen.mainScreen.bounds.size.width - 64,
                               UIScreen.mainScreen.bounds.size.height - 120, 52, 52);
        btn.backgroundColor = [[UIColor blackColor] colorWithAlphaComponent:0.85];
        btn.layer.cornerRadius = 26;
        btn.layer.borderWidth = 1.5;
        btn.layer.borderColor = [UIColor colorWithRed:0.49 green:0.66 blue:0.32 alpha:1].CGColor;
        [btn setTitle:@"FC" forState:UIControlStateNormal];
        [btn setTitleColor:[UIColor colorWithRed:0.49 green:0.66 blue:0.32 alpha:1] forState:UIControlStateNormal];
        btn.titleLabel.font = [UIFont boldSystemFontOfSize:14];
        [btn addTarget:[FCAssist class] action:@selector(onTap) forControlEvents:UIControlEventTouchUpInside];
        [gWin addSubview:btn];

        gStatus = [[UILabel alloc] initWithFrame:CGRectMake(12,
            UIScreen.mainScreen.bounds.size.height - 160,
            UIScreen.mainScreen.bounds.size.width - 90, 36)];
        gStatus.textColor = [UIColor whiteColor];
        gStatus.font = [UIFont monospacedSystemFontOfSize:10 weight:UIFontWeightRegular];
        gStatus.numberOfLines = 2;
        gStatus.text = @"FreeChess native - Stockfish idle";
        [gWin addSubview:gStatus];
    });
}

%ctor {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        ensureUI();
        EngineStart();
        setStatus(@"Engine started - tap FC to test Stockfish");
    });
}
