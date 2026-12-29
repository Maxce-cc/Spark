#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface SparkFloatingButton : UIButton

@property (nonatomic, copy, nullable) void (^onTap)(void);

- (void)attachToWindow:(UIWindow *)window;
- (void)refreshTheme;

@end

NS_ASSUME_NONNULL_END
