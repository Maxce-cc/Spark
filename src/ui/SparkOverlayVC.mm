#import "SparkOverlayVC.h"
#import "SparkTheme.h"
#import "SparkIconData.h"
#import "LuauBridge.h"
#import "SparkFS.h"

@interface SparkOverlayVC ()
@property (nonatomic, strong) UIView *dimBackdrop;
@property (nonatomic, strong) UIView *mainCard;
@property (nonatomic, strong) UIView *headerBar;
@property (nonatomic, strong) UIView *headerHairline;
@property (nonatomic, strong) UIView *segTrack;
@property (nonatomic, strong) UIView *navActivePill;
@property (nonatomic, strong) UIView *contentContainer;
@property (nonatomic, strong) UILabel *toastLabel;
@property (nonatomic, strong) NSLayoutConstraint *mainCardBottomConstraint;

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

    [self buildMainCard];
    [self buildTabs];
    [self buildToast];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshTheme) name:@"SparkThemeDidChangeNotification" object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(keyboardWillChange:) name:UIKeyboardWillChangeFrameNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(keyboardWillHide:) name:UIKeyboardWillHideNotification object:nil];
    [self refreshTheme];
    [self switchToTab:SparkTabHome];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self prepareForShow];
}

- (void)prepareForShow {
    self.dimBackdrop.alpha = 0.0;
    self.mainCard.alpha = 0.0;
    self.mainCard.transform = CGAffineTransformMakeScale(0.97, 0.97);
    [UIView animateWithDuration:0.20 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{
        self.dimBackdrop.alpha = 1.0;
        self.mainCard.alpha = 1.0;
        self.mainCard.transform = CGAffineTransformIdentity;
    } completion:nil];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)buildMainCard {
    self.mainCard = [[UIView alloc] init];
    self.mainCard.translatesAutoresizingMaskIntoConstraints = NO;
    self.mainCard.layer.cornerRadius = [SparkTheme windowRadius];
    self.mainCard.layer.borderWidth = 1.0;
    self.mainCard.clipsToBounds = YES;
    [self.view addSubview:self.mainCard];

    self.headerBar = [[UIView alloc] init];
    self.headerBar.translatesAutoresizingMaskIntoConstraints = NO;
    [self.mainCard addSubview:self.headerBar];

    self.headerHairline = [[UIView alloc] init];
    self.headerHairline.translatesAutoresizingMaskIntoConstraints = NO;
    [self.headerBar addSubview:self.headerHairline];

    UIImageView *brandIcon = [[UIImageView alloc] init];
    brandIcon.translatesAutoresizingMaskIntoConstraints = NO;
    NSData *iconData = [NSData dataWithBytesNoCopy:(void *)kSparkIconPng length:kSparkIconPngSize freeWhenDone:NO];
    brandIcon.image = [UIImage imageWithData:iconData];
    brandIcon.contentMode = UIViewContentModeScaleAspectFill;
    brandIcon.layer.cornerRadius = 5.0;
    brandIcon.clipsToBounds = YES;
    [self.headerBar addSubview:brandIcon];

    UILabel *brandTitle = [[UILabel alloc] init];
    brandTitle.translatesAutoresizingMaskIntoConstraints = NO;
    brandTitle.text = @"Spark";
    brandTitle.font = [[SparkTheme shared] uiFont:13.5 weight:UIFontWeightSemibold];
    brandTitle.textColor = [[SparkTheme shared] textBright];
    [self.headerBar addSubview:brandTitle];

    self.segTrack = [[UIView alloc] init];
    self.segTrack.translatesAutoresizingMaskIntoConstraints = NO;
    self.segTrack.layer.cornerRadius = [SparkTheme controlRadius];
    self.segTrack.layer.borderWidth = 1.0;
    [self.headerBar addSubview:self.segTrack];

    self.navActivePill = [[UIView alloc] init];
    self.navActivePill.layer.cornerRadius = [SparkTheme controlRadius] - 2.0;
    self.navActivePill.layer.borderWidth = 1.0;
    [self.segTrack addSubview:self.navActivePill];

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
    stack.spacing = 2.0;
    stack.alignment = UIStackViewAlignmentCenter;
    [self.segTrack addSubview:stack];

    NSMutableArray<UIButton *> *btns = [NSMutableArray array];
    for (NSInteger i = 0; i < (NSInteger)items.count; i++) {
        UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
        btn.tag = i;
        btn.contentEdgeInsets = UIEdgeInsetsMake(5, 10, 5, 10);
        btn.titleLabel.font = [[SparkTheme shared] uiFont:11.5 weight:UIFontWeightMedium];
        [btn setTitle:[NSString stringWithFormat:@" %@", items[i][@"title"]] forState:UIControlStateNormal];
        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:11.5 weight:UIImageSymbolWeightMedium];
        UIImage *img = [UIImage systemImageNamed:items[i][@"icon"] withConfiguration:cfg];
        [btn setImage:img forState:UIControlStateNormal];
        [btn addTarget:self action:@selector(navTapped:) forControlEvents:UIControlEventTouchUpInside];
        [stack addArrangedSubview:btn];
        [btns addObject:btn];
    }
    self.navButtons = btns;

    UIButton *closeBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    closeBtn.translatesAutoresizingMaskIntoConstraints = NO;
    closeBtn.layer.cornerRadius = [SparkTheme controlRadius];
    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:12 weight:UIImageSymbolWeightSemibold];
    [closeBtn setImage:[UIImage systemImageNamed:@"xmark" withConfiguration:cfg] forState:UIControlStateNormal];
    closeBtn.tintColor = [[SparkTheme shared] textDesc];
    [closeBtn addTarget:self action:@selector(closeTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.headerBar addSubview:closeBtn];

    self.contentContainer = [[UIView alloc] init];
    self.contentContainer.translatesAutoresizingMaskIntoConstraints = NO;
    [self.mainCard addSubview:self.contentContainer];

    self.mainCardBottomConstraint = [self.mainCard.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-12];

    [NSLayoutConstraint activateConstraints:@[
        [self.mainCard.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:12],
        [self.mainCard.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [self.mainCard.widthAnchor constraintEqualToAnchor:self.view.widthAnchor multiplier:0.90],
        self.mainCardBottomConstraint,

        [self.headerBar.topAnchor constraintEqualToAnchor:self.mainCard.topAnchor],
        [self.headerBar.leadingAnchor constraintEqualToAnchor:self.mainCard.leadingAnchor],
        [self.headerBar.trailingAnchor constraintEqualToAnchor:self.mainCard.trailingAnchor],
        [self.headerBar.heightAnchor constraintEqualToConstant:44],

        [self.headerHairline.leadingAnchor constraintEqualToAnchor:self.headerBar.leadingAnchor],
        [self.headerHairline.trailingAnchor constraintEqualToAnchor:self.headerBar.trailingAnchor],
        [self.headerHairline.bottomAnchor constraintEqualToAnchor:self.headerBar.bottomAnchor],
        [self.headerHairline.heightAnchor constraintEqualToConstant:1],

        [brandIcon.leadingAnchor constraintEqualToAnchor:self.headerBar.leadingAnchor constant:12],
        [brandIcon.centerYAnchor constraintEqualToAnchor:self.headerBar.centerYAnchor],
        [brandIcon.widthAnchor constraintEqualToConstant:20],
        [brandIcon.heightAnchor constraintEqualToConstant:20],
        [brandTitle.leadingAnchor constraintEqualToAnchor:brandIcon.trailingAnchor constant:7],
        [brandTitle.centerYAnchor constraintEqualToAnchor:self.headerBar.centerYAnchor],

        [self.segTrack.centerXAnchor constraintEqualToAnchor:self.headerBar.centerXAnchor],
        [self.segTrack.centerYAnchor constraintEqualToAnchor:self.headerBar.centerYAnchor],
        [self.segTrack.heightAnchor constraintEqualToConstant:30],

        [stack.leadingAnchor constraintEqualToAnchor:self.segTrack.leadingAnchor constant:2],
        [stack.trailingAnchor constraintEqualToAnchor:self.segTrack.trailingAnchor constant:-2],
        [stack.topAnchor constraintEqualToAnchor:self.segTrack.topAnchor constant:2],
        [stack.bottomAnchor constraintEqualToAnchor:self.segTrack.bottomAnchor constant:-2],

        [closeBtn.trailingAnchor constraintEqualToAnchor:self.headerBar.trailingAnchor constant:-10],
        [closeBtn.centerYAnchor constraintEqualToAnchor:self.headerBar.centerYAnchor],
        [closeBtn.widthAnchor constraintEqualToConstant:28],
        [closeBtn.heightAnchor constraintEqualToConstant:28],

        [self.contentContainer.topAnchor constraintEqualToAnchor:self.headerBar.bottomAnchor],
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
    [self.view endEditing:YES];
    [UIView animateWithDuration:0.16 delay:0 options:UIViewAnimationOptionCurveEaseIn animations:^{
        self.dimBackdrop.alpha = 0.0;
        self.mainCard.alpha = 0.0;
        self.mainCard.transform = CGAffineTransformMakeScale(0.97, 0.97);
    } completion:^(BOOL finished) {
        self.mainCard.transform = CGAffineTransformIdentity;
        if (self.onClose) self.onClose();
    }];
}

- (void)keyboardWillChange:(NSNotification *)note {
    CGRect endFrame = [note.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue];
    CGRect localFrame = [self.view convertRect:endFrame fromView:nil];
    CGFloat overlap = CGRectGetMaxY(self.view.bounds) - self.view.safeAreaInsets.bottom - CGRectGetMinY(localFrame);
    CGFloat offset = (overlap > 0) ? -(overlap + 8.0) : -12.0;
    NSTimeInterval dur = [note.userInfo[UIKeyboardAnimationDurationUserInfoKey] doubleValue] ?: 0.22;
    self.mainCardBottomConstraint.constant = offset;
    [UIView animateWithDuration:dur delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{
        [self.view layoutIfNeeded];
    } completion:nil];
}

- (void)keyboardWillHide:(NSNotification *)note {
    NSTimeInterval dur = [note.userInfo[UIKeyboardAnimationDurationUserInfoKey] doubleValue] ?: 0.20;
    self.mainCardBottomConstraint.constant = -12.0;
    [UIView animateWithDuration:dur delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{
        [self.view layoutIfNeeded];
    } completion:nil];
}

- (void)switchToTab:(SparkTabIndex)tab {
    [self.view endEditing:YES];
    self.currentTab = tab;
    NSArray<UIView *> *tabs = @[self.homeTab, self.editorTab, self.scriptsTab, self.consoleTab, self.settingsTab];
    for (NSInteger i = 0; i < (NSInteger)tabs.count; i++) {
        BOOL show = (i == (NSInteger)tab);
        if (show) {
            tabs[i].hidden = NO;
            tabs[i].alpha = 0.0;
            tabs[i].transform = CGAffineTransformMakeTranslation(0, 6);
            [UIView animateWithDuration:0.18 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{
                tabs[i].alpha = 1.0;
                tabs[i].transform = CGAffineTransformIdentity;
            } completion:nil];
        } else {
            tabs[i].hidden = YES;
            tabs[i].alpha = 1.0;
            tabs[i].transform = CGAffineTransformIdentity;
        }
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
        CGRect targetFrame = [targetBtn convertRect:targetBtn.bounds toView:self.segTrack];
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
    self.headerBar.backgroundColor = [t bgPanel];
    self.headerHairline.backgroundColor = [t hairlineCard];
    self.segTrack.backgroundColor = [t bgBase];
    self.segTrack.layer.borderColor = [t hairlineInput].CGColor;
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
