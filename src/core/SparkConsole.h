#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, SparkLogSource) {
    SparkLogSourceSpark = 0,
    SparkLogSourceRoblox = 1,
};

typedef NS_ENUM(NSInteger, SparkLogLevel) {
    SparkLogLevelOutput = 0,
    SparkLogLevelWarning = 1,
    SparkLogLevelError = 2,
};

@interface SparkLogEntry : NSObject
@property (nonatomic, copy) NSString *timestamp;
@property (nonatomic, copy) NSString *message;
@property (nonatomic, assign) SparkLogSource source;
@property (nonatomic, assign) SparkLogLevel level;
@end

extern NSNotificationName const SparkConsoleDidAppendNotification;

@interface SparkConsole : NSObject

+ (instancetype)shared;

@property (nonatomic, strong, readonly) NSArray<SparkLogEntry *> *entries;

- (void)log:(NSString *)message source:(SparkLogSource)source level:(SparkLogLevel)level;
- (void)info:(NSString *)message;
- (void)warn:(NSString *)message;
- (void)error:(NSString *)message;
- (void)clear;

- (NSUInteger)countForSource:(NSInteger)sourceFilter level:(NSInteger)levelFilter;

@end

NS_ASSUME_NONNULL_END
