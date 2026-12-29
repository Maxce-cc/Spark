#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, SparkBridgeState) {
    SparkBridgeStateOffsetsUnset = 0,
    SparkBridgeStateAttaching = 1,
    SparkBridgeStateReady = 2,
    SparkBridgeStateError = 3,
};

@interface SparkExecutionResult : NSObject
@property (nonatomic, assign) BOOL success;
@property (nonatomic, copy) NSString *diagnostic;
@end

@interface LuauBridge : NSObject

+ (instancetype)shared;

@property (nonatomic, assign, readonly) SparkBridgeState state;
@property (nonatomic, copy, readonly) NSString *statusText;
@property (nonatomic, strong, readonly) NSDate *sessionStartDate;

- (void)initializeBridge;
- (SparkExecutionResult *)executeScript:(NSString *)source chunkName:(NSString *)chunkName;
- (void)runAutoexec;

@end

NS_ASSUME_NONNULL_END
