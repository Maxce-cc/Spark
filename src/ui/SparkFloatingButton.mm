#import "SparkFloatingButton.h"
#import "SparkTheme.h"
#import "SparkIconData.h"
#import "LuauBridge.h"

@interface SparkFloatingButton ()
@property (nonatomic, strong) UIView *statusDot;
@property (nonatomic, strong) UIImageView *iconView;
@end

@implementation SparkFloatingButton

- (instancetype)init {
    self = [super initWithFrame:CGRectMake(0, 0, 44, 44)];
    if (self) {
        self.layer.cornerRadius = 22.0;
        self.layer.borderWidth = 1.0;
        self.layer.shadowColor = [UIColor blackColor].CGColor;
        self.layer.shadowOpacity = 0.35;
        self.layer.shadowRadius = 8.0;
        self.layer.shadowOffset = CGSizeMake(0, 3);

        _iconView = [[UIImageView alloc] initWithFrame:self.bounds];
        NSData *pngData = [NSData dataWithBytesNoCopy:(void *)kSparkIconPng length:kSparkIconPngSize freeWhenDone:NO];
        _iconView.image = [UIImage imageWithData:pngData];
        _iconView.contentMode = UIViewContentModeScaleAspectFill;
        _iconView.layer.cornerRadius = 22.0;
        _iconView.clipsToBounds = YES;
        _iconView.userInteractionEnabled = NO;
        [self addSubview:_iconView];

        _statusDot = [[UIView alloc] initWithFrame:CGRectMake(31, 31, 9, 9)];
        _statusDot.layer.cornerRadius = 4.5;
        _statusDot.layer.borderWidth = 1.5;
        _statusDot.userInteractionEnabled = NO;
        [self addSubview:_statusDot];

        [self addTarget:self action:@selector(handleTap) forControlEvents:UIControlEventTouchUpInside];
        UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePan:)];
        [self addGestureRecognizer:pan];

        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshTheme) name:@"SparkThemeDidChangeNotification" object:nil];
        [self refreshTheme];
    }
    return self;
}

- (void)attachToWindow:(UIWindow *)window {
    if (!window) return;
    if (self.superview != window) {
        [window addSubview:self];
        CGFloat safeTop = window.safeAreaInsets.top > 0 ? window.safeAreaInsets.top : 16.0;
        self.center = CGPointMake(window.bounds.size.width * 0.5, safeTop + 26.0);
    }
    [window bringSubviewToFront:self];
}

- (void)refreshTheme {
    SparkTheme *t = [SparkTheme shared];
    self.backgroundColor = [t bgPanel];
    self.layer.borderColor = [t hairlineHover].CGColor;
    self.statusDot.layer.borderColor = [t bgPanel].CGColor;

    SparkBridgeState st = [LuauBridge shared].state;
    if (st == SparkBridgeStateReady) {
        self.statusDot.backgroundColor = [t statusReady];
    } else if (st == SparkBridgeStateOffsetsUnset || st == SparkBridgeStateAttaching) {
        self.statusDot.backgroundColor = [t statusWarning];
    } else {
        self.statusDot.backgroundColor = [t statusError];
    }
}

- (void)handleTap {
    if (self.onTap) self.onTap();
}

- (void)handlePan:(UIPanGestureRecognizer *)pan {
    UIView *parent = self.superview;
    if (!parent) return;
    CGPoint translation = [pan translationInView:parent];
    CGPoint next = CGPointMake(self.center.x + translation.x, self.center.y + translation.y);
    CGFloat half = self.bounds.size.width * 0.5 + 8.0;
    next.x = MAX(half, MIN(parent.bounds.size.width - half, next.x));
    next.y = MAX(half, MIN(parent.bounds.size.height - half, next.y));
    self.center = next;
    [pan setTranslation:CGPointZero inView:parent];
}

@end
