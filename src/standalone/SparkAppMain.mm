#import <UIKit/UIKit.h>
#import "SparkFS.h"
#import "SparkSettings.h"
#import "SparkConsole.h"
#import "SparkTheme.h"
#import "LuauBridge.h"
#import "SparkOverlayVC.h"

@interface SparkAppDelegate : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end

@implementation SparkAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    [SparkFS shared];
    [SparkSettings shared];
    [SparkTheme shared];
    [[SparkConsole shared] info:@"[Spark] Standalone iOS app launched"];
    [[LuauBridge shared] initializeBridge];

    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.window.backgroundColor = [[SparkTheme shared] bgBase];
    SparkOverlayVC *vc = [SparkOverlayVC new];
    self.window.rootViewController = vc;
    [self.window makeKeyAndVisible];
    return YES;
}

@end

int main(int argc, char *argv[]) {
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([SparkAppDelegate class]));
    }
}
