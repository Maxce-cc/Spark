#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface SparkSettings : NSObject

+ (instancetype)shared;

@property (nonatomic, assign) BOOL autoExecute;
@property (nonatomic, assign) BOOL autoScrollConsole;
@property (nonatomic, assign) BOOL lineNumbers;
@property (nonatomic, assign) BOOL syntaxHighlight;
@property (nonatomic, assign) BOOL confirmClearEditor;
@property (nonatomic, assign) CGFloat editorFontSize;
@property (nonatomic, assign) CGFloat panelAlpha;
@property (nonatomic, copy) NSString *selectedThemeName;
@property (nonatomic, strong) NSMutableSet<NSString *> *favoriteScriptIDs;

- (void)save;
- (void)resetAll;

@end

NS_ASSUME_NONNULL_END
