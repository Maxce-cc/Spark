#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, SparkTabIndex) {
    SparkTabHome = 0,
    SparkTabEditor = 1,
    SparkTabScripts = 2,
    SparkTabConsole = 3,
    SparkTabSettings = 4,
};

@protocol SparkOverlayDelegate <NSObject>
- (void)switchToTab:(SparkTabIndex)tab;
- (void)openScriptInEditor:(NSString *)title code:(NSString *)code executeImmediately:(BOOL)execute;
- (void)showToast:(NSString *)message isError:(BOOL)isError;
@end

@interface SparkHomeTab : UIView
@property (nonatomic, weak) id<SparkOverlayDelegate> delegate;
- (void)refreshData;
- (void)refreshTheme;
@end

@interface SparkEditorTab : UIView
@property (nonatomic, weak) id<SparkOverlayDelegate> delegate;
@property (nonatomic, assign, readonly) NSUInteger openTabCount;
- (void)openNewTabWithTitle:(NSString *)title code:(NSString *)code;
- (void)refreshTheme;
@end

@interface SparkScriptsTab : UIView
@property (nonatomic, weak) id<SparkOverlayDelegate> delegate;
- (void)refreshTheme;
@end

@interface SparkConsoleTab : UIView
@property (nonatomic, weak) id<SparkOverlayDelegate> delegate;
- (void)refreshTheme;
@end

@interface SparkSettingsTab : UIView
@property (nonatomic, weak) id<SparkOverlayDelegate> delegate;
- (void)refreshTheme;
@end

NS_ASSUME_NONNULL_END
