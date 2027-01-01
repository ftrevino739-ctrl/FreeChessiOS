#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// One multipv line from Stockfish (Swift-friendly).
@interface FCEngineLine : NSObject
@property (nonatomic, copy) NSString *move;
@property (nonatomic, assign) BOOL hasScore;
@property (nonatomic, assign) BOOL isMate;
@property (nonatomic, assign) int score;
@end

typedef void (^FCEngineLinesBlock)(NSArray<FCEngineLine *> *lines);

@interface FCEngine : NSObject
+ (void)start;
+ (void)goWithFEN:(NSString *)fen
            depth:(int)depth
              elo:(int)elo
          multipv:(int)multipv
       completion:(FCEngineLinesBlock)completion;
@end

NS_ASSUME_NONNULL_END
