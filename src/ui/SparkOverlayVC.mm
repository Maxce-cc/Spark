#import "SparkOverlayVC.h"
#import "SparkTheme.h"
#import "LuauBridge.h"
#import "SparkFS.h"

@interface SparkOverlayVC ()
@property (nonatomic, strong) UIView *dimBackdrop;
@property (nonatomic, strong) UIView *navPillBar;
@property (nonatomic, strong) UIView *navActivePill;
@property (nonatomic, strong) UIView *mainCard;
@property (nonatomic, strong) UIView *contentContainer;
@property (nonatomic, strong) UILabel *toastLabel;

@property (nonatomic, strong) NSArray<UIButton *> *navButtons;
@property (nonatomic, assign) SparkTabIndex currentTab;

@property (nonatomic, strong) SparkHomeTab *homeTab;
@property (nonatomic, strong) SparkEditorTab *editorTab;
@property (nonatomic, strong) SparkScriptsTab *scriptsTab;
@property (nonatomic, strong) SparkConsoleTab *consoleTab;
@property (nonatomic, strong) SparkSettingsTab *settingsTab;
@end

@implementation SparkOverlayVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor clearColor];

    self.dimBackdrop = [[UIView alloc] initWithFrame:self.view.bounds];
    self.dimBackdrop.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.dimBackdrop.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.45];
    [self.view addSubview:self.dimBackdrop];

    [self buildNavPillBar];
    [self buildMainCard];
    [self buildTabs];
    [self buildToast];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshTheme) name:@"SparkThemeDidChangeNotification" object:nil];
    [self refreshTheme];
    [self switchToTab:SparkTabHome];
}

- (void)buildNavPillBar {
    self.navPillBar = [[UIView alloc] init];
    self.navPillBar.translatesAutoresizingMaskIntoConstraints = NO;
    self.navPillBar.layer.cornerRadius = 18.0;
    self.navPillBar.layer.borderWidth = 1.0;
    [self.view addSubview:self.navPillBar];

    self.navActivePill = [[UIView alloc] init];
    self.navActivePill.layer.cornerRadius = 14.0;
    self.navActivePill.layer.borderWidth = 1.0;
    [self.navPillBar addSubview:self.navActivePill];

    NSArray<NSDictionary *> *items = @[
        @{@"title": @"Home", @"icon": @"house"},
        @{@"title": @"Editor", @"icon": @"chevron.left.forwardslash.chevron.right"},
        @{@"title": @"Scripts", @"icon": @"square.grid.2x2"},
        @{@"title": @"Console", @"icon": @"waveform.path.ecg"},
        @{@"title": @"Settings", @"icon": @"slider.horizontal.3"}
    ];

    UIStackView *stack = [[UIStackView alloc] init];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisHorizontal;
    stack.spacing = 4.0;
    stack.alignment = UIStackViewAlignmentCenter;
    [self.navPillBar addSubview:stack];

    NSMutableArray<UIButton *> *btns = [NSMutableArray array];
    for (NSInteger i = 0; i < (NSInteger)items.count; i++) {
        UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
        btn.tag = i;
        btn.contentEdgeInsets = UIEdgeInsetsMake(6, 11, 6, 11);
        btn.titleLabel.font = [[SparkTheme shared] uiFont:12.0 weight:UIFontWeightMedium];
        [btn setTitle:[NSString stringWithFormat:@" %@", items[i][@"title"]] forState:UIControlStateNormal];
        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:12 weight:UIImageSymbolWeightMedium];
        UIImage *img = [UIImage systemImageNamed:items[i][@"icon"] withConfiguration:cfg];
        [btn setImage:img forState:UIControlStateNormal];
        [btn addTarget:self action:@selector(navTapped:) forControlEvents:UIControlEventTouchUpInside];
        [stack addArrangedSubview:btn];
        [btns addObject:btn];
    }
    self.navButtons = btns;

    UIButton *closeBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    closeBtn.contentEdgeInsets = UIEdgeInsetsMake(6, 10, 6, 10);
    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:12 weight:UIImageSymbolWeightSemibold];
    [closeBtn setImage:[UIImage systemImageNamed:@"xmark" withConfiguration:cfg] forState:UIControlStateNormal];
    closeBtn.tintColor = [[SparkTheme shared] textSecondary];
    [closeBtn addTarget:self action:@selector(closeTapped) forControlEvents:UIControlEventTouchUpInside];
    [stack addArrangedSubview:closeBtn];

    [NSLayoutConstraint activateConstraints:@[
        [self.navPillBar.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:8],
        [self.navPillBar.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [self.navPillBar.heightAnchor constraintEqualToConstant:36],

        [stack.leadingAnchor constraintEqualToAnchor:self.navPillBar.leadingAnchor constant:6],
        [stack.trailingAnchor constraintEqualToAnchor:self.navPillBar.trailingAnchor constant:-6],
        [stack.topAnchor constraintEqualToAnchor:self.navPillBar.topAnchor constant:4],
        [stack.bottomAnchor constraintEqualToAnchor:self.navPillBar.bottomAnchor constant:-4],
    ]];
}

- (void)buildMainCard {
    self.mainCard = [[UIView alloc] init];
    self.mainCard.translatesAutoresizingMaskIntoConstraints = NO;
    self.mainCard.layer.cornerRadius = [SparkTheme windowRadius];
    self.mainCard.layer.borderWidth = 1.0;
    self.mainCard.clipsToBounds = YES;
    [self.view addSubview:self.mainCard];

    self.contentContainer = [[UIView alloc] init];
    self.contentContainer.translatesAutoresizingMaskIntoConstraints = NO;
    [self.mainCard addSubview:self.contentContainer];

    [NSLayoutConstraint activateConstraints:@[
        [self.mainCard.topAnchor constraintEqualToAnchor:self.navPillBar.bottomAnchor constant:10],
        [self.mainCard.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [self.mainCard.widthAnchor constraintEqualToAnchor:self.view.widthAnchor multiplier:0.90],
        [self.mainCard.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-12],

        [self.contentContainer.topAnchor constraintEqualToAnchor:self.mainCard.topAnchor],
        [self.contentContainer.leadingAnchor constraintEqualToAnchor:self.mainCard.leadingAnchor],
        [self.contentContainer.trailingAnchor constraintEqualToAnchor:self.mainCard.trailingAnchor],
        [self.contentContainer.bottomAnchor constraintEqualToAnchor:self.mainCard.bottomAnchor],
    ]];
}

- (void)buildTabs {
    self.homeTab = [SparkHomeTab new];
    self.editorTab = [SparkEditorTab new];
    self.scriptsTab = [SparkScriptsTab new];
    self.consoleTab = [SparkConsoleTab new];
    self.settingsTab = [SparkSettingsTab new];

    NSArray<UIView *> *tabs = @[self.homeTab, self.editorTab, self.scriptsTab, self.consoleTab, self.settingsTab];
    for (UIView *tab in tabs) {
        tab.translatesAutoresizingMaskIntoConstraints = NO;
        tab.hidden = YES;
        [self.contentContainer addSubview:tab];
        [NSLayoutConstraint activateConstraints:@[
            [tab.topAnchor constraintEqualToAnchor:self.contentContainer.topAnchor],
            [tab.leadingAnchor constraintEqualToAnchor:self.contentContainer.leadingAnchor],
            [tab.trailingAnchor constraintEqualToAnchor:self.contentContainer.trailingAnchor],
            [tab.bottomAnchor constraintEqualToAnchor:self.contentContainer.bottomAnchor],
        ]];
    }

    self.homeTab.delegate = self;
    self.editorTab.delegate = self;
    self.scriptsTab.delegate = self;
    self.consoleTab.delegate = self;
    self.settingsTab.delegate = self;
}

- (void)buildToast {
    self.toastLabel = [[UILabel alloc] init];
    self.toastLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.toastLabel.font = [[SparkTheme shared] uiFont:12.0 weight:UIFontWeightMedium];
    self.toastLabel.textAlignment = NSTextAlignmentCenter;
    self.toastLabel.layer.cornerRadius = [SparkTheme controlRadius];
    self.toastLabel.layer.borderWidth = 1.0;
    self.toastLabel.clipsToBounds = YES;
    self.toastLabel.alpha = 0.0;
    [self.view addSubview:self.toastLabel];

    [NSLayoutConstraint activateConstraints:@[
        [self.toastLabel.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-20],
        [self.toastLabel.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [self.toastLabel.heightAnchor constraintEqualToConstant:30],
        [self.toastLabel.widthAnchor constraintGreaterThanOrEqualToConstant:160],
    ]];
}

- (void)navTapped:(UIButton *)sender {
    [self switchToTab:(SparkTabIndex)sender.tag];
}

- (void)closeTapped {
    if (self.onClose) self.onClose();
}

- (void)switchToTab:(SparkTabIndex)tab {
    self.currentTab = tab;
    NSArray<UIView *> *tabs = @[self.homeTab, self.editorTab, self.scriptsTab, self.consoleTab, self.settingsTab];
    for (NSInteger i = 0; i < (NSInteger)tabs.count; i++) {
        tabs[i].hidden = (i != (NSInteger)tab);
    }
    if (tab == SparkTabHome) {
        [self.homeTab refreshData];
    }

    SparkTheme *t = [SparkTheme shared];
    for (UIButton *btn in self.navButtons) {
        BOOL active = (btn.tag == (NSInteger)tab);
        btn.tintColor = active ? [t accent] : [t textDesc];
        [btn setTitleColor:(active ? [t textBright] : [t textDesc]) forState:UIControlStateNormal];
    }

    dispatch_async(dispatch_get_main_queue(), ^{
        [self.view layoutIfNeeded];
        UIButton *targetBtn = self.navButtons[(NSUInteger)tab];
        CGRect targetFrame = [targetBtn convertRect:targetBtn.bounds toView:self.navPillBar];
        [UIView animateWithDuration:0.18 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{
            self.navActivePill.frame = targetFrame;
        } completion:nil];
    });
}

- (void)openScriptInEditor:(NSString *)title code:(NSString *)code executeImmediately:(BOOL)execute {
    [self.editorTab openNewTabWithTitle:title code:code];
    [self switchToTab:SparkTabEditor];
    if (execute) {
        SparkExecutionResult *res = [[LuauBridge shared] executeScript:code chunkName:title];
        [self showToast:(res.success ? @"Executed script" : res.diagnostic) isError:!res.success];
    }
}

- (void)showToast:(NSString *)message isError:(BOOL)isError {
    SparkTheme *t = [SparkTheme shared];
    self.toastLabel.text = [NSString stringWithFormat:@"  %@  ", message];
    self.toastLabel.backgroundColor = [t bgPanel];
    self.toastLabel.textColor = isError ? [t statusError] : [t statusReady];
    self.toastLabel.layer.borderColor = [t hairlineHover].CGColor;

    [UIView animateWithDuration:0.16 animations:^{
        self.toastLabel.alpha = 1.0;
    } completion:^(BOOL finished) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [UIView animateWithDuration:0.2 animations:^{
                self.toastLabel.alpha = 0.0;
            }];
        });
    }];
}

- (void)refreshTheme {
    SparkTheme *t = [SparkTheme shared];
    self.navPillBar.backgroundColor = [t bgPanel];
    self.navPillBar.layer.borderColor = [t hairlineCard].CGColor;
    self.navActivePill.backgroundColor = [t bgSurface];
    self.navActivePill.layer.borderColor = [t highlightTop].CGColor;

    self.mainCard.backgroundColor = [t bgPanelWithAlpha];
    self.mainCard.layer.borderColor = [t hairlineCard].CGColor;

    [self.homeTab refreshTheme];
    [self.editorTab refreshTheme];
    [self.scriptsTab refreshTheme];
    [self.consoleTab refreshTheme];
    [self.settingsTab refreshTheme];
    [self switchToTab:self.currentTab];
}

@end
