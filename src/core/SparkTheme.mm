#import "SparkTheme.h"

NSNotificationName const SparkThemeDidChangeNotification = @"SparkThemeDidChangeNotification";

@implementation SparkThemeModel
@end

@interface SparkTheme ()
@property (nonatomic, strong, readwrite) SparkThemeModel *activeTheme;
@property (nonatomic, strong, readwrite) NSArray<SparkThemeModel *> *presets;
@end

@implementation SparkTheme

+ (instancetype)shared {
    static SparkTheme *instance;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[SparkTheme alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        [self buildPresets];
        self.activeTheme = self.presets.firstObject;
    }
    return self;
}

- (void)buildPresets {
    SparkThemeModel *sparkBlue = [SparkThemeModel new];
    sparkBlue.name = @"Spark Blue";
    sparkBlue.baseHex = @"#161618";
    sparkBlue.panelHex = @"#1D1D20";
    sparkBlue.surfaceHex = @"#26262A";
    sparkBlue.borderHex = @"#333338";
    sparkBlue.accentHex = @"#2B95F2";
    sparkBlue.panelAlpha = 0.96;

    SparkThemeModel *midnight = [self harmonizedThemeWithName:@"Midnight" baseHex:@"#111216" accentHex:@"#2B95F2"];
    SparkThemeModel *mocha = [self harmonizedThemeWithName:@"Mocha" baseHex:@"#18151C" accentHex:@"#CBA6F7"];
    SparkThemeModel *nord = [self harmonizedThemeWithName:@"Nord" baseHex:@"#1C2028" accentHex:@"#88C0D0"];
    SparkThemeModel *dracula = [self harmonizedThemeWithName:@"Dracula" baseHex:@"#1A1B24" accentHex:@"#BD93F9"];
    SparkThemeModel *gruvbox = [self harmonizedThemeWithName:@"Gruvbox Dark" baseHex:@"#1C1B19" accentHex:@"#D79921"];
    SparkThemeModel *oneDark = [self harmonizedThemeWithName:@"One Dark" baseHex:@"#1A1D23" accentHex:@"#61AFEF"];
    SparkThemeModel *emerald = [self harmonizedThemeWithName:@"Spark Mint" baseHex:@"#151718" accentHex:@"#4EC9B0"];

    self.presets = @[sparkBlue, midnight, mocha, nord, dracula, gruvbox, oneDark, emerald];
}

// Auto-harmonization formula from Spark Design System:
// panel = base + 8, surface = base + 17, border = base + 30 per RGB channel
- (SparkThemeModel *)harmonizedThemeWithName:(NSString *)name baseHex:(NSString *)baseHex accentHex:(NSString *)accentHex {
    unsigned int r = 22, g = 22, b = 24;
    [SparkTheme parseHex:baseHex r:&r g:&g b:&b];

    auto clampHex = [](int cr, int cg, int cb) -> NSString * {
        int rr = MAX(0, MIN(255, cr));
        int gg = MAX(0, MIN(255, cg));
        int bb = MAX(0, MIN(255, cb));
        return [NSString stringWithFormat:@"#%02X%02X%02X", rr, gg, bb];
    };

    SparkThemeModel *m = [SparkThemeModel new];
    m.name = name;
    m.baseHex = clampHex((int)r, (int)g, (int)b);
    m.panelHex = clampHex((int)r + 8, (int)g + 8, (int)b + 8);
    m.surfaceHex = clampHex((int)r + 17, (int)g + 17, (int)b + 17);
    m.borderHex = clampHex((int)r + 30, (int)g + 30, (int)b + 30);
    m.accentHex = accentHex.length ? accentHex : @"#2B95F2";
    m.panelAlpha = 0.96;
    return m;
}

- (void)applyPresetNamed:(NSString *)name {
    for (SparkThemeModel *m in self.presets) {
        if ([m.name isEqualToString:name]) {
            [self applyThemeModel:m];
            return;
        }
    }
}

- (void)applyThemeModel:(SparkThemeModel *)model {
    if (!model) return;
    self.activeTheme = model;
    [[NSNotificationCenter defaultCenter] postNotificationName:@"SparkThemeDidChangeNotification" object:nil];
}

- (nullable NSString *)exportActiveThemeJSON {
    NSDictionary *dict = @{
        @"name": self.activeTheme.name ?: @"Custom",
        @"base": self.activeTheme.baseHex ?: @"#161618",
        @"panel": self.activeTheme.panelHex ?: @"#1D1D20",
        @"surface": self.activeTheme.surfaceHex ?: @"#26262A",
        @"border": self.activeTheme.borderHex ?: @"#333338",
        @"accent": self.activeTheme.accentHex ?: @"#2B95F2",
        @"panelAlpha": @(self.activeTheme.panelAlpha)
    };
    NSData *data = [NSJSONSerialization dataWithJSONObject:dict options:NSJSONWritingPrettyPrinted error:nil];
    return data ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : nil;
}

- (BOOL)importThemeJSON:(NSString *)jsonString {
    NSData *data = [jsonString dataUsingEncoding:NSUTF8StringEncoding];
    if (!data) return NO;
    NSDictionary *dict = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if (![dict isKindOfClass:[NSDictionary class]]) return NO;

    NSString *base = dict[@"base"];
    NSString *accent = dict[@"accent"];
    if (![base isKindOfClass:[NSString class]]) return NO;

    SparkThemeModel *m = [self harmonizedThemeWithName:(dict[@"name"] ?: @"Imported")
                                               baseHex:base
                                             accentHex:([accent isKindOfClass:[NSString class]] ? accent : @"#2B95F2")];
    if ([dict[@"panel"] isKindOfClass:[NSString class]]) m.panelHex = dict[@"panel"];
    if ([dict[@"surface"] isKindOfClass:[NSString class]]) m.surfaceHex = dict[@"surface"];
    if ([dict[@"border"] isKindOfClass:[NSString class]]) m.borderHex = dict[@"border"];
    if ([dict[@"panelAlpha"] respondsToSelector:@selector(doubleValue)]) {
        m.panelAlpha = MAX(0.4, MIN(1.0, [dict[@"panelAlpha"] doubleValue]));
    }
    [self applyThemeModel:m];
    return YES;
}

- (UIColor *)bgBase { return [SparkTheme colorFromHex:self.activeTheme.baseHex]; }
- (UIColor *)bgPanel { return [SparkTheme colorFromHex:self.activeTheme.panelHex]; }
- (UIColor *)bgPanelWithAlpha { return [[self bgPanel] colorWithAlphaComponent:self.activeTheme.panelAlpha]; }
- (UIColor *)bgSurface { return [SparkTheme colorFromHex:self.activeTheme.surfaceHex]; }
- (UIColor *)borderSolid { return [SparkTheme colorFromHex:self.activeTheme.borderHex]; }
- (UIColor *)accent { return [SparkTheme colorFromHex:self.activeTheme.accentHex]; }

- (UIColor *)hairlineCard { return [UIColor colorWithWhite:1.0 alpha:0.055]; }
- (UIColor *)hairlineInput { return [UIColor colorWithWhite:1.0 alpha:0.075]; }
- (UIColor *)hairlineHover { return [UIColor colorWithWhite:1.0 alpha:0.18]; }
- (UIColor *)highlightTop { return [UIColor colorWithWhite:1.0 alpha:0.06]; }

- (UIColor *)textBright { return [SparkTheme colorFromHex:@"#F2F2F5"]; }
- (UIColor *)textMain { return [SparkTheme colorFromHex:@"#CCCCCC"]; }
- (UIColor *)textSecondary { return [SparkTheme colorFromHex:@"#9A9EA8"]; }
- (UIColor *)textDesc { return [SparkTheme colorFromHex:@"#7E828C"]; }
- (UIColor *)textMuted { return [SparkTheme colorFromHex:@"#656973"]; }

- (UIColor *)statusReady { return [SparkTheme colorFromHex:@"#4EC9B0"]; }
- (UIColor *)statusWarning { return [SparkTheme colorFromHex:@"#E5C07B"]; }
- (UIColor *)statusError { return [SparkTheme colorFromHex:@"#E06C75"]; }
- (UIColor *)statusOffline { return [SparkTheme colorFromHex:@"#545862"]; }

- (UIFont *)uiFont:(CGFloat)size weight:(UIFontWeight)weight {
    return [UIFont systemFontOfSize:size weight:weight];
}

- (UIFont *)monoFont:(CGFloat)size weight:(UIFontWeight)weight {
    UIFont *jb = [UIFont fontWithName:@"JetBrainsMono-Regular" size:size];
    if (jb) return jb;
    return [UIFont monospacedSystemFontOfSize:size weight:weight];
}

- (CAMediaTimingFunction *)sparkEase {
    return [CAMediaTimingFunction functionWithControlPoints:0.22f :1.0f :0.36f :1.0f];
}

+ (void)parseHex:(NSString *)hex r:(unsigned int *)r g:(unsigned int *)g b:(unsigned int *)b {
    NSString *clean = [[hex stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]
                       stringByReplacingOccurrencesOfString:@"#" withString:@""];
    if (clean.length != 6) return;
    unsigned int rgb = 0;
    [[NSScanner scannerWithString:clean] scanHexInt:&rgb];
    *r = (rgb >> 16) & 0xFF;
    *g = (rgb >> 8) & 0xFF;
    *b = rgb & 0xFF;
}

+ (UIColor *)colorFromHex:(NSString *)hex {
    unsigned int r = 22, g = 22, b = 24;
    [self parseHex:hex r:&r g:&g b:&b];
    return [UIColor colorWithRed:r / 255.0 green:g / 255.0 blue:b / 255.0 alpha:1.0];
}

+ (NSString *)hexFromColor:(UIColor *)color {
    CGFloat r = 0, g = 0, b = 0, a = 0;
    [color getRed:&r green:&g blue:&b alpha:&a];
    return [NSString stringWithFormat:@"#%02X%02X%02X", (int)(r * 255), (int)(g * 255), (int)(b * 255)];
}

+ (CGFloat)windowRadius { return 12.0; }
+ (CGFloat)cardRadius { return 10.0; }
+ (CGFloat)controlRadius { return 6.0; }
+ (CGFloat)segPillRadius { return 4.0; }

@end

@implementation SparkSwitch {
    UIView *_track;
    UIView *_thumb;
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:CGRectMake(frame.origin.x, frame.origin.y, 38, 22)];
    if (self) {
        _track = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 38, 22)];
        _track.layer.cornerRadius = 11;
        _track.userInteractionEnabled = NO;
        [self addSubview:_track];

        _thumb = [[UIView alloc] initWithFrame:CGRectMake(2, 2, 18, 18)];
        _thumb.layer.cornerRadius = 9;
        _thumb.backgroundColor = [SparkTheme.shared textBright];
        _thumb.userInteractionEnabled = NO;
        [self addSubview:_thumb];

        [self addTarget:self action:@selector(handleTap) forControlEvents:UIControlEventTouchUpInside];
        [self updateAppearanceAnimated:NO];
    }
    return self;
}

- (CGSize)intrinsicContentSize {
    return CGSizeMake(38, 22);
}

- (void)handleTap {
    [self setOn:!_on animated:YES];
    [self sendActionsForControlEvents:UIControlEventValueChanged];
}

- (void)setOn:(BOOL)on {
    [self setOn:on animated:NO];
}

- (void)setOn:(BOOL)on animated:(BOOL)animated {
    _on = on;
    [self updateAppearanceAnimated:animated];
}

- (void)updateAppearanceAnimated:(BOOL)animated {
    void (^changes)(void) = ^{
        self->_track.backgroundColor = self->_on ? [SparkTheme.shared accent] : [SparkTheme.shared bgSurface];
        self->_track.layer.borderWidth = 1.0;
        self->_track.layer.borderColor = self->_on ? [UIColor clearColor].CGColor : [SparkTheme.shared hairlineInput].CGColor;
        self->_thumb.frame = CGRectMake(self->_on ? 18 : 2, 2, 18, 18);
    };
    if (animated) {
        [UIView animateWithDuration:0.18 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:changes completion:nil];
    } else {
        changes();
    }
}

@end
