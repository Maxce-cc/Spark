#import "SparkFS.h"

@interface SparkFS ()
@property (nonatomic, copy, readwrite) NSString *rootPath;
@property (nonatomic, copy, readwrite) NSString *autoexecPath;
@property (nonatomic, copy, readwrite) NSString *scriptsPath;
@property (nonatomic, copy, readwrite) NSString *workspacePath;
@property (nonatomic, copy, readwrite) NSString *crashlogsPath;
@end

@implementation SparkFS

+ (instancetype)shared {
    static SparkFS *instance;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[SparkFS alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject ?: NSTemporaryDirectory();
        self.rootPath = [docs stringByAppendingPathComponent:@"Spark"];
        self.autoexecPath = [self.rootPath stringByAppendingPathComponent:@"autoexec"];
        self.scriptsPath = [self.rootPath stringByAppendingPathComponent:@"scripts"];
        self.workspacePath = [self.rootPath stringByAppendingPathComponent:@"workspace"];
        self.crashlogsPath = [self.rootPath stringByAppendingPathComponent:@"crashlogs"];
        [self ensureDirectories];
    }
    return self;
}

- (void)ensureDirectories {
    NSFileManager *fm = [NSFileManager defaultManager];
    for (NSString *dir in @[self.rootPath, self.autoexecPath, self.scriptsPath, self.workspacePath, self.crashlogsPath]) {
        if (![fm fileExistsAtPath:dir]) {
            [fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
        }
    }

    NSString *defaultMain = [self.scriptsPath stringByAppendingPathComponent:@"main.luau"];
    if (![fm fileExistsAtPath:defaultMain]) {
        NSString *starter = @"-- Spark | Luau Executor\n"
                            @"-- Press Execute to run this script.\n\n"
                            @"local Players = game:GetService(\"Players\")\n"
                            @"local LocalPlayer = Players.LocalPlayer\n\n"
                            @"print(string.format(\"Hello, %s!\", LocalPlayer.Name))\n"
                            @"print(\"Running on:\", identifyexecutor())\n";
        [starter writeToFile:defaultMain atomically:YES encoding:NSUTF8StringEncoding error:nil];
    }
}

- (nullable NSString *)sanitizeAndResolve:(NSString *)relativePath base:(NSString *)base {
    if (!relativePath || relativePath.length == 0) return base;
    NSString *normalized = [relativePath stringByReplacingOccurrencesOfString:@"\\" withString:@"/"];
    while ([normalized hasPrefix:@"/"]) {
        normalized = [normalized substringFromIndex:1];
    }
    NSString *joined = [[base stringByAppendingPathComponent:normalized] stringByStandardizingPath];
    NSString *stdBase = [base stringByStandardizingPath];
    if (![joined isEqualToString:stdBase] && ![joined hasPrefix:[stdBase stringByAppendingString:@"/"]]) {
        return nil; // Blocks path traversal outside sandbox
    }
    return joined;
}

- (nullable NSString *)resolveWorkspacePath:(NSString *)relativePath {
    return [self sanitizeAndResolve:relativePath base:self.workspacePath];
}

- (nullable NSString *)resolveRootRelativePath:(NSString *)relativePath {
    return [self sanitizeAndResolve:relativePath base:self.rootPath];
}

- (nullable NSString *)targetPath:(NSString *)relativePath inWorkspace:(BOOL)inWorkspace {
    return inWorkspace ? [self resolveWorkspacePath:relativePath] : [self resolveRootRelativePath:relativePath];
}

- (BOOL)fileExists:(NSString *)relativePath inWorkspace:(BOOL)inWorkspace {
    NSString *full = [self targetPath:relativePath inWorkspace:inWorkspace];
    if (!full) return NO;
    BOOL isDir = NO;
    return [[NSFileManager defaultManager] fileExistsAtPath:full isDirectory:&isDir] && !isDir;
}

- (BOOL)folderExists:(NSString *)relativePath inWorkspace:(BOOL)inWorkspace {
    NSString *full = [self targetPath:relativePath inWorkspace:inWorkspace];
    if (!full) return NO;
    BOOL isDir = NO;
    return [[NSFileManager defaultManager] fileExistsAtPath:full isDirectory:&isDir] && isDir;
}

- (nullable NSString *)readTextFile:(NSString *)relativePath inWorkspace:(BOOL)inWorkspace error:(NSError **)error {
    NSString *full = [self targetPath:relativePath inWorkspace:inWorkspace];
    if (!full) return nil;
    return [NSString stringWithContentsOfFile:full encoding:NSUTF8StringEncoding error:error];
}

- (nullable NSData *)readDataFile:(NSString *)relativePath inWorkspace:(BOOL)inWorkspace error:(NSError **)error {
    NSString *full = [self targetPath:relativePath inWorkspace:inWorkspace];
    if (!full) return nil;
    return [NSData dataWithContentsOfFile:full options:0 error:error];
}

- (BOOL)writeTextFile:(NSString *)relativePath content:(NSString *)content inWorkspace:(BOOL)inWorkspace error:(NSError **)error {
    NSString *full = [self targetPath:relativePath inWorkspace:inWorkspace];
    if (!full) return NO;
    NSString *parent = [full stringByDeletingLastPathComponent];
    [[NSFileManager defaultManager] createDirectoryAtPath:parent withIntermediateDirectories:YES attributes:nil error:nil];
    return [content writeToFile:full atomically:YES encoding:NSUTF8StringEncoding error:error];
}

- (BOOL)appendTextFile:(NSString *)relativePath content:(NSString *)content inWorkspace:(BOOL)inWorkspace error:(NSError **)error {
    NSString *full = [self targetPath:relativePath inWorkspace:inWorkspace];
    if (!full) return NO;
    if (![[NSFileManager defaultManager] fileExistsAtPath:full]) {
        return [self writeTextFile:relativePath content:content inWorkspace:inWorkspace error:error];
    }
    NSFileHandle *fh = [NSFileHandle fileHandleForWritingAtPath:full];
    if (!fh) return NO;
    [fh seekToEndOfFile];
    NSData *data = [content dataUsingEncoding:NSUTF8StringEncoding];
    if (data) [fh writeData:data];
    [fh closeFile];
    return YES;
}

- (BOOL)makeFolder:(NSString *)relativePath inWorkspace:(BOOL)inWorkspace error:(NSError **)error {
    NSString *full = [self targetPath:relativePath inWorkspace:inWorkspace];
    if (!full) return NO;
    return [[NSFileManager defaultManager] createDirectoryAtPath:full withIntermediateDirectories:YES attributes:nil error:error];
}

- (BOOL)deleteItem:(NSString *)relativePath inWorkspace:(BOOL)inWorkspace error:(NSError **)error {
    NSString *full = [self targetPath:relativePath inWorkspace:inWorkspace];
    if (!full) return NO;
    return [[NSFileManager defaultManager] removeItemAtPath:full error:error];
}

- (NSArray<NSString *> *)listFilesInFolder:(NSString *)relativePath inWorkspace:(BOOL)inWorkspace {
    NSString *full = [self targetPath:relativePath inWorkspace:inWorkspace];
    if (!full) return @[];
    NSArray<NSString *> *items = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:full error:nil];
    if (!items) return @[];
    NSMutableArray<NSString *> *result = [NSMutableArray arrayWithCapacity:items.count];
    for (NSString *item in items) {
        if ([item hasPrefix:@"."]) continue;
        [result addObject:(relativePath.length ? [relativePath stringByAppendingPathComponent:item] : item)];
    }
    return [result sortedArrayUsingSelector:@selector(localizedCaseInsensitiveCompare:)];
}

- (NSArray<NSString *> *)autoexecFilePaths {
    NSArray<NSString *> *items = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:self.autoexecPath error:nil];
    NSMutableArray<NSString *> *paths = [NSMutableArray array];
    for (NSString *name in [items sortedArrayUsingSelector:@selector(localizedCaseInsensitiveCompare:)]) {
        if ([name hasSuffix:@".lua"] || [name hasSuffix:@".luau"] || [name hasSuffix:@".txt"]) {
            [paths addObject:[self.autoexecPath stringByAppendingPathComponent:name]];
        }
    }
    return paths;
}

@end
