#import <UIKit/UIKit.h>
#import "SparkTabs.h"

NS_ASSUME_NONNULL_BEGIN

@interface SparkOverlayVC : UIViewController <SparkOverlayDelegate>

@property (nonatomic, copy, nullable) void (^onClose)(void);

@end

NS_ASSUME_NONNULL_END
