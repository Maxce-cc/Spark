#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface SparkThemeModel : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *baseHex;
@property (nonatomic, copy) NSString *panelHex;
@property (nonatomic, copy) NSString *surfaceHex;
@property (nonatomic, copy) NSString *borderHex;
@property (nonatomic, copy) NSString *accentHex;
@property (nonatomic, assign) CGFloat panelAlpha;
@end

@interface SparkTheme : NSObject

+ (instancetype)shared;

@property (nonatomic, strong, readonly) SparkThemeModel *activeTheme;
@property (nonatomic, strong, readonly) NSArray<SparkThemeModel *> *presets;

// Core Surfaces (Spark Blue default: #161618 -> #1D1D20 -> #26262A -> #333338)
- (UIColor *)bgBase;
- (UIColor *)bgPanel;
- (UIColor *)bgPanelWithAlpha;
- (UIColor *)bgSurface;
- (UIColor *)borderSolid;
- (UIColor *)accent;

// Hairline Borders
- (UIColor *)hairlineCard;      // white 0.055
- (UIColor *)hairlineInput;     // white 0.075
- (UIColor *)hairlineHover;     // white 0.18
- (UIColor *)highlightTop;      // white 0.06

// Text Hierarchy
- (UIColor *)textBright;        // #F2F2F5
- (UIColor *)textMain;          // #CCCCCC
- (UIColor *)textSecondary;     // #9A9EA8
- (UIColor *)textDesc;          // #7E828C
- (UIColor *)textMuted;         // #656973

// Semantic Statuses (dots/labels only)
- (UIColor *)statusReady;       // #4EC9B0
- (UIColor *)statusWarning;     // #E5C07B
- (UIColor *)statusError;       // #E06C75
- (UIColor *)statusOffline;     // #545862

// Typography
- (UIFont *)uiFont:(CGFloat)size weight:(UIFontWeight)weight;
- (UIFont *)monoFont:(CGFloat)size weight:(UIFontWeight)weight;

// Motion: cubic-bezier(0.22, 1, 0.36, 1)
- (CAMediaTimingFunction *)sparkEase;

// Theme Management & Auto-Harmonization (+8 / +17 / +30)
- (SparkThemeModel *)harmonizedThemeWithName:(NSString *)name baseHex:(NSString *)baseHex accentHex:(NSString *)accentHex;
- (void)applyPresetNamed:(NSString *)name;
- (void)applyThemeModel:(SparkThemeModel *)model;
- (nullable NSString *)exportActiveThemeJSON;
- (BOOL)importThemeJSON:(NSString *)jsonString;

// Color Helpers
+ (UIColor *)colorFromHex:(NSString *)hex;
+ (NSString *)hexFromColor:(UIColor *)color;

// Concentric Radii Constants
+ (CGFloat)windowRadius;    // 12
+ (CGFloat)cardRadius;      // 10
+ (CGFloat)controlRadius;   // 6
+ (CGFloat)segPillRadius;   // 4

@end

// Reusable Styled Components
@interface SparkSwitch : UIControl
@property (nonatomic, assign, getter=isOn) BOOL on;
- (void)setOn:(BOOL)on animated:(BOOL)animated;
@end

NS_ASSUME_NONNULL_END
