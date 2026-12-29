#import <UIKit/UIKit.h>
#import "SparkTabs.h"

NS_ASSUME_NONNULL_BEGIN

@interface SparkOverlayVC : UIViewController <SparkOverlayDelegate>

@property (nonatomic, copy, nullable) void (^onClose)(void);

- (void)prepareForShow;

@end

NS_ASSUME_NONNULL_END
