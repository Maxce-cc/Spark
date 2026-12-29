#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface SparkFS : NSObject

+ (instancetype)shared;

@property (nonatomic, copy, readonly) NSString *rootPath;
@property (nonatomic, copy, readonly) NSString *autoexecPath;
@property (nonatomic, copy, readonly) NSString *scriptsPath;
@property (nonatomic, copy, readonly) NSString *workspacePath;
@property (nonatomic, copy, readonly) NSString *crashlogsPath;

- (void)ensureDirectories;

// Sandboxed path resolution (returns nil if path escapes root/workspace)
- (nullable NSString *)resolveWorkspacePath:(NSString *)relativePath;
- (nullable NSString *)resolveRootRelativePath:(NSString *)relativePath;

// Workspace & Script File Operations
- (BOOL)fileExists:(NSString *)relativePath inWorkspace:(BOOL)inWorkspace;
- (BOOL)folderExists:(NSString *)relativePath inWorkspace:(BOOL)inWorkspace;
- (nullable NSString *)readTextFile:(NSString *)relativePath inWorkspace:(BOOL)inWorkspace error:(NSError **)error;
- (nullable NSData *)readDataFile:(NSString *)relativePath inWorkspace:(BOOL)inWorkspace error:(NSError **)error;
- (BOOL)writeTextFile:(NSString *)relativePath content:(NSString *)content inWorkspace:(BOOL)inWorkspace error:(NSError **)error;
- (BOOL)appendTextFile:(NSString *)relativePath content:(NSString *)content inWorkspace:(BOOL)inWorkspace error:(NSError **)error;
- (BOOL)makeFolder:(NSString *)relativePath inWorkspace:(BOOL)inWorkspace error:(NSError **)error;
- (BOOL)deleteItem:(NSString *)relativePath inWorkspace:(BOOL)inWorkspace error:(NSError **)error;
- (NSArray<NSString *> *)listFilesInFolder:(NSString *)relativePath inWorkspace:(BOOL)inWorkspace;

// Autoexec helper
- (NSArray<NSString *> *)autoexecFilePaths;

@end

NS_ASSUME_NONNULL_END
