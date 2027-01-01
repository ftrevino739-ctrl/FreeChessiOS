#import "EngineObjC.h"
#import "engine.h"

@implementation FCEngineLine
@end

@implementation FCEngine

+ (void)start {
    EngineStart();
}

+ (void)goWithFEN:(NSString *)fen
            depth:(int)depth
              elo:(int)elo
          multipv:(int)multipv
       completion:(FCEngineLinesBlock)completion {
    EngineStart();
    if (depth < 1) depth = 1;
    if (depth > 30) depth = 30;
    if (elo < 0) elo = 0;
    if (elo > 3500) elo = 3500;
    if (multipv < 1) multipv = 1;
    if (multipv > 8) multipv = 8;

    const char *cfen = fen.UTF8String ?: "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1";

    EngineGo(cfen, depth, elo, multipv, ^(const EngineLine *lines, int count) {
        NSMutableArray<FCEngineLine *> *arr = [NSMutableArray arrayWithCapacity:(NSUInteger)count];
        for (int i = 0; i < count; i++) {
            FCEngineLine *L = [FCEngineLine new];
            L.move = [NSString stringWithUTF8String:lines[i].move] ?: @"";
            L.hasScore = lines[i].hasScore;
            L.isMate = lines[i].isMate;
            L.score = lines[i].score;
            if (L.move.length > 0) [arr addObject:L];
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) completion(arr);
        });
    });
}

@end
