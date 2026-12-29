#import "SparkTabs.h"
#import "SparkTheme.h"
#import "SparkSettings.h"

@interface SparkSettingsTab ()
@property (nonatomic, strong) UIStackView *mainStack;
@property (nonatomic, strong) NSMutableArray<UIButton *> *presetButtons;
@property (nonatomic, strong) UISlider *alphaSlider;
@property (nonatomic, strong) UILabel *alphaValLabel;
@property (nonatomic, strong) SparkSwitch *autoExecSwitch;
@property (nonatomic, strong) SparkSwitch *syntaxSwitch;
@end

@implementation SparkSettingsTab

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _presetButtons = [NSMutableArray array];
        [self buildUI];
        [self refreshTheme];
    }
    return self;
}

- (void)buildUI {
    UIScrollView *scroll = [UIScrollView new];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:scroll];

    self.mainStack = [UIStackView new];
    self.mainStack.translatesAutoresizingMaskIntoConstraints = NO;
    self.mainStack.axis = UILayoutConstraintAxisVertical;
    self.mainStack.spacing = 14.0;
    [scroll addSubview:self.mainStack];

    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:self.topAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
        [self.mainStack.topAnchor constraintEqualToAnchor:scroll.topAnchor constant:18],
        [self.mainStack.leadingAnchor constraintEqualToAnchor:scroll.leadingAnchor constant:20],
        [self.mainStack.trailingAnchor constraintEqualToAnchor:scroll.trailingAnchor constant:-20],
        [self.mainStack.bottomAnchor constraintEqualToAnchor:scroll.bottomAnchor constant:-20],
        [self.mainStack.widthAnchor constraintEqualToAnchor:scroll.widthAnchor constant:-40],
    ]];

    // Header + Reset
    UIView *hdr = [UIView new];
    [hdr.heightAnchor constraintEqualToConstant:34].active = YES;
    UILabel *title = [UILabel new];
    title.translatesAutoresizingMaskIntoConstraints = NO;
    title.text = @"Settings";
    title.font = [[SparkTheme shared] uiFont:16 weight:UIFontWeightSemibold];
    title.textColor = [[SparkTheme shared] textBright];

    UIButton *resetBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    resetBtn.translatesAutoresizingMaskIntoConstraints = NO;
    resetBtn.layer.cornerRadius = [SparkTheme controlRadius];
    resetBtn.layer.borderWidth = 1.0;
    resetBtn.layer.borderColor = [[SparkTheme shared] hairlineInput].CGColor;
    resetBtn.contentEdgeInsets = UIEdgeInsetsMake(5, 10, 5, 10);
    resetBtn.titleLabel.font = [[SparkTheme shared] uiFont:11.5 weight:UIFontWeightMedium];
    [resetBtn setTitle:@"Reset All" forState:UIControlStateNormal];
    [resetBtn setTitleColor:[[SparkTheme shared] statusError] forState:UIControlStateNormal];
    [resetBtn addTarget:self action:@selector(resetTapped) forControlEvents:UIControlEventTouchUpInside];

    [hdr addSubview:title];
    [hdr addSubview:resetBtn];
    [NSLayoutConstraint activateConstraints:@[
        [title.leadingAnchor constraintEqualToAnchor:hdr.leadingAnchor],
        [title.centerYAnchor constraintEqualToAnchor:hdr.centerYAnchor],
        [resetBtn.trailingAnchor constraintEqualToAnchor:hdr.trailingAnchor],
        [resetBtn.centerYAnchor constraintEqualToAnchor:hdr.centerYAnchor],
    ]];
    [self.mainStack addArrangedSubview:hdr];

    // Theme Presets Section
    UILabel *themeHdr = [self sectionHeader:@"APPEARANCE · THEME PRESETS"];
    [self.mainStack addArrangedSubview:themeHdr];

    UIStackView *grid = [UIStackView new];
    grid.axis = UILayoutConstraintAxisVertical;
    grid.spacing = 8.0;
    NSArray<SparkThemeModel *> *presets = [SparkTheme shared].presets;
    for (NSUInteger i = 0; i < presets.count; i += 4) {
        UIStackView *row = [UIStackView new];
        row.axis = UILayoutConstraintAxisHorizontal;
        row.distribution = UIStackViewDistributionFillEqually;
        row.spacing = 8.0;
        for (NSUInteger j = i; j < MIN(i + 4, presets.count); j++) {
            SparkThemeModel *m = presets[j];
            UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
            b.layer.cornerRadius = [SparkTheme controlRadius];
            b.layer.borderWidth = 1.0;
            b.titleLabel.font = [[SparkTheme shared] uiFont:12 weight:UIFontWeightMedium];
            [b setTitle:m.name forState:UIControlStateNormal];
            [b addTarget:self action:@selector(presetTapped:) forControlEvents:UIControlEventTouchUpInside];
            [b.heightAnchor constraintEqualToConstant:36].active = YES;
            [self.presetButtons addObject:b];
            [row addArrangedSubview:b];
        }
        [grid addArrangedSubview:row];
    }
    [self.mainStack addArrangedSubview:grid];

    // Panel Alpha Slider
    UIView *alphaRow = [self makeRowCard];
    UILabel *alphaTitle = [UILabel new];
    alphaTitle.translatesAutoresizingMaskIntoConstraints = NO;
    alphaTitle.text = @"Panel Opacity";
    alphaTitle.font = [[SparkTheme shared] uiFont:12.5 weight:UIFontWeightMedium];
    alphaTitle.textColor = [[SparkTheme shared] textBright];

    self.alphaSlider = [UISlider new];
    self.alphaSlider.translatesAutoresizingMaskIntoConstraints = NO;
    self.alphaSlider.minimumValue = 0.60;
    self.alphaSlider.maximumValue = 1.00;
    self.alphaSlider.value = (float)[SparkSettings shared].panelAlpha;
    [self.alphaSlider addTarget:self action:@selector(alphaChanged) forControlEvents:UIControlEventValueChanged];

    self.alphaValLabel = [UILabel new];
    self.alphaValLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.alphaValLabel.font = [[SparkTheme shared] monoFont:11.5 weight:UIFontWeightMedium];
    self.alphaValLabel.textColor = [[SparkTheme shared] textSecondary];
    self.alphaValLabel.textAlignment = NSTextAlignmentRight;
    self.alphaValLabel.text = [NSString stringWithFormat:@"%d%%", (int)(self.alphaSlider.value * 100)];

    [alphaRow addSubview:alphaTitle];
    [alphaRow addSubview:self.alphaSlider];
    [alphaRow addSubview:self.alphaValLabel];
    [NSLayoutConstraint activateConstraints:@[
        [alphaRow.heightAnchor constraintEqualToConstant:46],
        [alphaTitle.leadingAnchor constraintEqualToAnchor:alphaRow.leadingAnchor constant:14],
        [alphaTitle.centerYAnchor constraintEqualToAnchor:alphaRow.centerYAnchor],
        [self.alphaValLabel.trailingAnchor constraintEqualToAnchor:alphaRow.trailingAnchor constant:-14],
        [self.alphaValLabel.centerYAnchor constraintEqualToAnchor:alphaRow.centerYAnchor],
        [self.alphaValLabel.widthAnchor constraintEqualToConstant:42],
        [self.alphaSlider.trailingAnchor constraintEqualToAnchor:self.alphaValLabel.leadingAnchor constant:-10],
        [self.alphaSlider.centerYAnchor constraintEqualToAnchor:alphaRow.centerYAnchor],
        [self.alphaSlider.widthAnchor constraintEqualToConstant:160],
    ]];
    [self.mainStack addArrangedSubview:alphaRow];

    // Behavior Toggles
    [self.mainStack addArrangedSubview:[self sectionHeader:@"BEHAVIOR & EDITOR"]];

    self.autoExecSwitch = [SparkSwitch new];
    self.autoExecSwitch.on = [SparkSettings shared].autoExecute;
    [self.autoExecSwitch addTarget:self action:@selector(toggleChanged) forControlEvents:UIControlEventValueChanged];
    [self.mainStack addArrangedSubview:[self makeToggleRow:@"Auto-Execute" desc:@"Run scripts inside Documents/Spark/autoexec on attach" sw:self.autoExecSwitch]];

    self.syntaxSwitch = [SparkSwitch new];
    self.syntaxSwitch.on = [SparkSettings shared].syntaxHighlight;
    [self.syntaxSwitch addTarget:self action:@selector(toggleChanged) forControlEvents:UIControlEventValueChanged];
    [self.mainStack addArrangedSubview:[self makeToggleRow:@"Luau Syntax Highlight" desc:@"Colorize keywords, strings, and comments in Editor" sw:self.syntaxSwitch]];
}

- (UILabel *)sectionHeader:(NSString *)text {
    UILabel *l = [UILabel new];
    l.text = text;
    l.font = [[SparkTheme shared] uiFont:10.5 weight:UIFontWeightBold];
    l.textColor = [[SparkTheme shared] textDesc];
    return l;
}

- (UIView *)makeRowCard {
    UIView *v = [UIView new];
    v.backgroundColor = [[SparkTheme shared] bgBase];
    v.layer.cornerRadius = [SparkTheme cardRadius];
    v.layer.borderWidth = 1.0;
    v.layer.borderColor = [[SparkTheme shared] hairlineCard].CGColor;
    return v;
}

- (UIView *)makeToggleRow:(NSString *)title desc:(NSString *)desc sw:(SparkSwitch *)sw {
    UIView *row = [self makeRowCard];
    UILabel *tLbl = [UILabel new];
    tLbl.translatesAutoresizingMaskIntoConstraints = NO;
    tLbl.text = title;
    tLbl.font = [[SparkTheme shared] uiFont:12.5 weight:UIFontWeightMedium];
    tLbl.textColor = [[SparkTheme shared] textBright];

    UILabel *dLbl = [UILabel new];
    dLbl.translatesAutoresizingMaskIntoConstraints = NO;
    dLbl.text = desc;
    dLbl.font = [[SparkTheme shared] uiFont:11.5 weight:UIFontWeightRegular];
    dLbl.textColor = [[SparkTheme shared] textDesc];

    sw.translatesAutoresizingMaskIntoConstraints = NO;
    [row addSubview:tLbl];
    [row addSubview:dLbl];
    [row addSubview:sw];
    [NSLayoutConstraint activateConstraints:@[
        [row.heightAnchor constraintEqualToConstant:52],
        [tLbl.topAnchor constraintEqualToAnchor:row.topAnchor constant:9],
        [tLbl.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:14],
        [dLbl.topAnchor constraintEqualToAnchor:tLbl.bottomAnchor constant:2],
        [dLbl.leadingAnchor constraintEqualToAnchor:tLbl.leadingAnchor],
        [sw.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-14],
        [sw.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
    ]];
    return row;
}

- (void)presetTapped:(UIButton *)sender {
    NSString *name = sender.currentTitle;
    [SparkSettings shared].selectedThemeName = name;
    [[SparkSettings shared] save];
    [[SparkTheme shared] applyPresetNamed:name];
}

- (void)alphaChanged {
    CGFloat v = self.alphaSlider.value;
    self.alphaValLabel.text = [NSString stringWithFormat:@"%d%%", (int)(v * 100)];
    [SparkSettings shared].panelAlpha = v;
    [SparkTheme shared].activeTheme.panelAlpha = v;
    [[SparkSettings shared] save];
    [[NSNotificationCenter defaultCenter] postNotificationName:@"SparkThemeDidChangeNotification" object:nil];
}

- (void)toggleChanged {
    [SparkSettings shared].autoExecute = self.autoExecSwitch.isOn;
    [SparkSettings shared].syntaxHighlight = self.syntaxSwitch.isOn;
    [[SparkSettings shared] save];
}

- (void)resetTapped {
    [[SparkSettings shared] resetAll];
    self.alphaSlider.value = (float)[SparkSettings shared].panelAlpha;
    self.autoExecSwitch.on = [SparkSettings shared].autoExecute;
    self.syntaxSwitch.on = [SparkSettings shared].syntaxHighlight;
    [self.delegate showToast:@"Settings reset to defaults" isError:NO];
}

- (void)refreshTheme {
    SparkTheme *t = [SparkTheme shared];
    self.alphaSlider.tintColor = [t accent];
    NSString *activeName = t.activeTheme.name;
    for (UIButton *b in self.presetButtons) {
        BOOL active = [b.currentTitle isEqualToString:activeName];
        b.backgroundColor = active ? [t bgSurface] : [t bgBase];
        b.layer.borderColor = active ? [t accent].CGColor : [t hairlineCard].CGColor;
        [b setTitleColor:(active ? [t textBright] : [t textMain]) forState:UIControlStateNormal];
    }
}

@end
