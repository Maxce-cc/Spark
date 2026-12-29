#import <UIKit/UIKit.h>
#import "SparkFS.h"
#import "SparkSettings.h"
#import "SparkConsole.h"
#import "SparkTheme.h"
#import "SparkDrawingOverlay.h"
#import "LuauBridge.h"
#import "SparkFloatingButton.h"
#import "SparkOverlayVC.h"

@interface SparkRuntimeController : NSObject
@property (nonatomic, strong) SparkFloatingButton *floatingBtn;
@property (nonatomic, strong) UIWindow *menuWindow;
@property (nonatomic, assign) BOOL started;
@end

@implementation SparkRuntimeController

+ (instancetype)shared {
    static SparkRuntimeController *instance;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[SparkRuntimeController alloc] init];
    });
    return instance;
}

- (void)boot {
    if (self.started) return;
    self.started = YES;

    [SparkFS shared];
    [SparkSettings shared];
    [SparkTheme shared];
    [[SparkConsole shared] info:@"[Spark] Initialized (No-Auth mode)"];
    [[LuauBridge shared] initializeBridge];

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [self attachFloatingButton];
    });
}

- (nullable UIWindow *)activeKeyWindow {
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if ([scene isKindOfClass:[UIWindowScene class]] && scene.activationState == UISceneActivationStateForegroundActive) {
            UIWindowScene *ws = (UIWindowScene *)scene;
            for (UIWindow *w in ws.windows) {
                if (w.isKeyWindow) return w;
            }
            if (ws.windows.firstObject) return ws.windows.firstObject;
        }
    }
    return nil;
}

- (void)attachFloatingButton {
    UIWindow *target = [self activeKeyWindow];
    if (!target) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [self attachFloatingButton];
        });
        return;
    }

    if (!self.floatingBtn) {
        self.floatingBtn = [[SparkFloatingButton alloc] init];
        __weak SparkRuntimeController *weakSelf = self;
        self.floatingBtn.onTap = ^{
            [weakSelf toggleMenu];
        };
    }
    [self.floatingBtn attachToWindow:target];
    [[SparkDrawingOverlay shared] attachToSceneIfNeeded];
}

- (void)toggleMenu {
    if (self.menuWindow && !self.menuWindow.hidden) {
        self.menuWindow.hidden = YES;
        if (self.floatingBtn) {
            if (!self.floatingBtn.superview) {
                [self attachFloatingButton];
            }
            self.floatingBtn.hidden = NO;
            self.floatingBtn.alpha = 1.0;
            [self.floatingBtn.superview bringSubviewToFront:self.floatingBtn];
            [self.floatingBtn.window makeKeyAndVisible];
        }
        return;
    }

    if (!self.menuWindow) {
        UIWindowScene *ws = [self activeKeyWindow].windowScene;
        if (ws) {
            self.menuWindow = [[UIWindow alloc] initWithWindowScene:ws];
        } else {
            self.menuWindow = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
        }
        self.menuWindow.windowLevel = UIWindowLevelAlert + 5;
        self.menuWindow.backgroundColor = [UIColor clearColor];

        SparkOverlayVC *vc = [SparkOverlayVC new];
        __weak SparkRuntimeController *weakSelf = self;
        vc.onClose = ^{
            [weakSelf toggleMenu];
        };
        self.menuWindow.rootViewController = vc;
    }

    self.floatingBtn.hidden = YES;
    self.menuWindow.hidden = NO;
    [self.menuWindow makeKeyAndVisible];
    if ([self.menuWindow.rootViewController isKindOfClass:[SparkOverlayVC class]]) {
        [(SparkOverlayVC *)self.menuWindow.rootViewController prepareForShow];
    }
}

@end

__attribute__((constructor))
static void spark_dylib_entry(void) {
    @autoreleasepool {
        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification
                                                          object:nil
                                                           queue:[NSOperationQueue mainQueue]
                                                      usingBlock:^(NSNotification *note) {
            [[SparkRuntimeController shared] boot];
        }];
    }
}
