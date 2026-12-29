#import "SparkConsole.h"

NSNotificationName const SparkConsoleDidAppendNotification = @"SparkConsoleDidAppendNotification";

@implementation SparkLogEntry
@end

@interface SparkConsole ()
@property (nonatomic, strong) NSMutableArray<SparkLogEntry *> *mutableEntries;
@property (nonatomic, strong) NSDateFormatter *formatter;
@property (nonatomic, strong) dispatch_queue_t syncQueue;
@end

@implementation SparkConsole

+ (instancetype)shared {
    static SparkConsole *instance;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[SparkConsole alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _mutableEntries = [NSMutableArray array];
        _formatter = [[NSDateFormatter alloc] init];
        _formatter.dateFormat = @"HH:mm:ss";
        _syncQueue = dispatch_queue_create("dev.spark.console.queue", DISPATCH_QUEUE_SERIAL);
    }
    return self;
}

- (NSArray<SparkLogEntry *> *)entries {
    __block NSArray<SparkLogEntry *> *copy;
    dispatch_sync(self.syncQueue, ^{
        copy = [self.mutableEntries copy];
    });
    return copy;
}

- (void)log:(NSString *)message source:(SparkLogSource)source level:(SparkLogLevel)level {
    if (!message) return;
    dispatch_async(self.syncQueue, ^{
        SparkLogEntry *entry = [SparkLogEntry new];
        entry.timestamp = [self.formatter stringFromDate:[NSDate date]];
        entry.message = message;
        entry.source = source;
        entry.level = level;

        if (self.mutableEntries.count >= 1500) {
            [self.mutableEntries removeObjectAtIndex:0];
        }
        [self.mutableEntries addObject:entry];

        dispatch_async(dispatch_get_main_queue(), ^{
            [[NSNotificationCenter defaultCenter] postNotificationName:SparkConsoleDidAppendNotification object:entry];
        });
    });
}

- (void)info:(NSString *)message {
    [self log:message source:SparkLogSourceSpark level:SparkLogLevelOutput];
}

- (void)warn:(NSString *)message {
    [self log:message source:SparkLogSourceSpark level:SparkLogLevelWarning];
}

- (void)error:(NSString *)message {
    [self log:message source:SparkLogSourceSpark level:SparkLogLevelError];
}

- (void)clear {
    dispatch_async(self.syncQueue, ^{
        [self.mutableEntries removeAllObjects];
        dispatch_async(dispatch_get_main_queue(), ^{
            [[NSNotificationCenter defaultCenter] postNotificationName:SparkConsoleDidAppendNotification object:nil];
        });
    });
}

- (NSUInteger)countForSource:(NSInteger)sourceFilter level:(NSInteger)levelFilter {
    __block NSUInteger count = 0;
    dispatch_sync(self.syncQueue, ^{
        for (SparkLogEntry *e in self.mutableEntries) {
            if (sourceFilter >= 0 && e.source != sourceFilter) continue;
            if (levelFilter >= 0 && e.level != levelFilter) continue;
            count++;
        }
    });
    return count;
}

@end
