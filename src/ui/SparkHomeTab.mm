#import "SparkTabs.h"
#import "SparkTheme.h"
#import "SparkFS.h"
#import "LuauBridge.h"
#import "SparkSettings.h"

@interface SparkHomeTab ()
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *subtitleLabel;
@property (nonatomic, strong) UILabel *statusBadgeLabel;
@property (nonatomic, strong) UIView *statusDot;
@property (nonatomic, strong) UILabel *statScriptsVal;
@property (nonatomic, strong) UILabel *statFavsVal;
@property (nonatomic, strong) UILabel *statTabsVal;
@property (nonatomic, strong) UILabel *statSessionVal;
@property (nonatomic, strong) NSMutableArray<UIView *> *cards;
@property (nonatomic, strong) NSTimer *uptimeTimer;
@end

@implementation SparkHomeTab

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _cards = [NSMutableArray array];
        [self buildUI];
        [self refreshTheme];
        [self refreshData];
        _uptimeTimer = [NSTimer scheduledTimerWithTimeInterval:1.0 target:self selector:@selector(updateSessionTimer) userInfo:nil repeats:YES];
    }
    return self;
}

- (void)dealloc {
    [_uptimeTimer invalidate];
}

- (void)buildUI {
    UIScrollView *scroll = [[UIScrollView alloc] init];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:scroll];

    UIStackView *root = [[UIStackView alloc] init];
    root.translatesAutoresizingMaskIntoConstraints = NO;
    root.axis = UILayoutConstraintAxisVertical;
    root.spacing = 14.0;
    [scroll addSubview:root];

    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:self.topAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
        [root.topAnchor constraintEqualToAnchor:scroll.topAnchor constant:20],
        [root.leadingAnchor constraintEqualToAnchor:scroll.leadingAnchor constant:20],
        [root.trailingAnchor constraintEqualToAnchor:scroll.trailingAnchor constant:-20],
        [root.bottomAnchor constraintEqualToAnchor:scroll.bottomAnchor constant:-20],
        [root.widthAnchor constraintEqualToAnchor:scroll.widthAnchor constant:-40],
    ]];

    // Header Row
    UIView *header = [UIView new];
    header.translatesAutoresizingMaskIntoConstraints = NO;
    [header.heightAnchor constraintEqualToConstant:48].active = YES;

    self.titleLabel = [UILabel new];
    self.titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.titleLabel.text = @"✦ Spark";
    self.titleLabel.font = [[SparkTheme shared] uiFont:20 weight:UIFontWeightSemibold];

    self.subtitleLabel = [UILabel new];
    self.subtitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.subtitleLabel.text = @"iOS Luau Workspace · No Auth Mode";
    self.subtitleLabel.font = [[SparkTheme shared] uiFont:12 weight:UIFontWeightRegular];

    UIView *badge = [UIView new];
    badge.translatesAutoresizingMaskIntoConstraints = NO;
    badge.layer.cornerRadius = 13.0;
    badge.layer.borderWidth = 1.0;
    [self.cards addObject:badge];

    self.statusDot = [UIView new];
    self.statusDot.translatesAutoresizingMaskIntoConstraints = NO;
    self.statusDot.layer.cornerRadius = 4.0;

    self.statusBadgeLabel = [UILabel new];
    self.statusBadgeLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.statusBadgeLabel.font = [[SparkTheme shared] monoFont:11 weight:UIFontWeightMedium];

    [badge addSubview:self.statusDot];
    [badge addSubview:self.statusBadgeLabel];
    [header addSubview:self.titleLabel];
    [header addSubview:self.subtitleLabel];
    [header addSubview:badge];

    [NSLayoutConstraint activateConstraints:@[
        [self.titleLabel.topAnchor constraintEqualToAnchor:header.topAnchor],
        [self.titleLabel.leadingAnchor constraintEqualToAnchor:header.leadingAnchor],
        [self.subtitleLabel.topAnchor constraintEqualToAnchor:self.titleLabel.bottomAnchor constant:2],
        [self.subtitleLabel.leadingAnchor constraintEqualToAnchor:header.leadingAnchor],

        [badge.centerYAnchor constraintEqualToAnchor:header.centerYAnchor],
        [badge.trailingAnchor constraintEqualToAnchor:header.trailingAnchor],
        [badge.heightAnchor constraintEqualToConstant:26],
        [self.statusDot.leadingAnchor constraintEqualToAnchor:badge.leadingAnchor constant:10],
        [self.statusDot.centerYAnchor constraintEqualToAnchor:badge.centerYAnchor],
        [self.statusDot.widthAnchor constraintEqualToConstant:8],
        [self.statusDot.heightAnchor constraintEqualToConstant:8],
        [self.statusBadgeLabel.leadingAnchor constraintEqualToAnchor:self.statusDot.trailingAnchor constant:6],
        [self.statusBadgeLabel.trailingAnchor constraintEqualToAnchor:badge.trailingAnchor constant:-10],
        [self.statusBadgeLabel.centerYAnchor constraintEqualToAnchor:badge.centerYAnchor],
    ]];
    [root addArrangedSubview:header];

    // Stats Row (4 cards)
    UIStackView *statsRow = [[UIStackView alloc] init];
    statsRow.axis = UILayoutConstraintAxisHorizontal;
    statsRow.distribution = UIStackViewDistributionFillEqually;
    statsRow.spacing = 10.0;

    self.statScriptsVal = [UILabel new];
    self.statFavsVal = [UILabel new];
    self.statTabsVal = [UILabel new];
    self.statSessionVal = [UILabel new];

    [statsRow addArrangedSubview:[self makeStatCard:@"SCRIPTS" valueLabel:self.statScriptsVal]];
    [statsRow addArrangedSubview:[self makeStatCard:@"FAVORITES" valueLabel:self.statFavsVal]];
    [statsRow addArrangedSubview:[self makeStatCard:@"OPEN TABS" valueLabel:self.statTabsVal]];
    [statsRow addArrangedSubview:[self makeStatCard:@"SESSION" valueLabel:self.statSessionVal]];
    [root addArrangedSubview:statsRow];

    // Bottom 2-column split: Changelog + Quick Actions
    UIStackView *columns = [[UIStackView alloc] init];
    columns.axis = UILayoutConstraintAxisHorizontal;
    columns.distribution = UIStackViewDistributionFillEqually;
    columns.spacing = 12.0;

    UIView *changelogCard = [self makePanelWithTitle:@"CHANGELOG" rows:@[
        @[@"1.0.0", @"Spark iOS Design System & Matte UI"],
        @[@"sUNC", @"FS, Request, CommonCrypto & Drawing APIs"],
        @[@"Bridge", @"LuauBridge ready for TargetOffsets"]
    ]];

    UIView *actionsCard = [self makeActionsPanel];

    [columns addArrangedSubview:changelogCard];
    [columns addArrangedSubview:actionsCard];
    [root addArrangedSubview:columns];
}

- (UIView *)makeStatCard:(NSString *)title valueLabel:(UILabel *)valLabel {
    UIView *card = [UIView new];
    card.layer.cornerRadius = [SparkTheme cardRadius];
    card.layer.borderWidth = 1.0;
    [self.cards addObject:card];

    valLabel.translatesAutoresizingMaskIntoConstraints = NO;
    valLabel.font = [[SparkTheme shared] monoFont:18 weight:UIFontWeightSemibold];
    valLabel.text = @"0";

    UILabel *lbl = [UILabel new];
    lbl.translatesAutoresizingMaskIntoConstraints = NO;
    lbl.text = title;
    lbl.font = [[SparkTheme shared] uiFont:10 weight:UIFontWeightBold];

    [card addSubview:valLabel];
    [card addSubview:lbl];
    [NSLayoutConstraint activateConstraints:@[
        [card.heightAnchor constraintEqualToConstant:66],
        [valLabel.topAnchor constraintEqualToAnchor:card.topAnchor constant:12],
        [valLabel.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:14],
        [lbl.topAnchor constraintEqualToAnchor:valLabel.bottomAnchor constant:4],
        [lbl.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:14],
    ]];
    return card;
}

- (UIView *)makePanelWithTitle:(NSString *)title rows:(NSArray<NSArray<NSString *> *> *)rows {
    UIView *card = [UIView new];
    card.layer.cornerRadius = [SparkTheme cardRadius];
    card.layer.borderWidth = 1.0;
    [self.cards addObject:card];

    UIStackView *stack = [UIStackView new];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 8.0;
    [card addSubview:stack];

    UILabel *hdr = [UILabel new];
    hdr.text = title;
    hdr.font = [[SparkTheme shared] uiFont:10.5 weight:UIFontWeightBold];
    hdr.textColor = [[SparkTheme shared] textDesc];
    [stack addArrangedSubview:hdr];

    for (NSArray<NSString *> *r in rows) {
        UIView *row = [UIView new];
        row.layer.cornerRadius = [SparkTheme controlRadius];
        row.layer.borderWidth = 1.0;
        [self.cards addObject:row];

        UILabel *tag = [UILabel new];
        tag.translatesAutoresizingMaskIntoConstraints = NO;
        tag.text = r[0];
        tag.font = [[SparkTheme shared] monoFont:11 weight:UIFontWeightSemibold];
        tag.textColor = [[SparkTheme shared] accent];

        UILabel *desc = [UILabel new];
        desc.translatesAutoresizingMaskIntoConstraints = NO;
        desc.text = r[1];
        desc.font = [[SparkTheme shared] uiFont:12 weight:UIFontWeightMedium];
        desc.textColor = [[SparkTheme shared] textBright];

        [row addSubview:tag];
        [row addSubview:desc];
        [NSLayoutConstraint activateConstraints:@[
            [row.heightAnchor constraintEqualToConstant:38],
            [tag.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:10],
            [tag.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
            [desc.leadingAnchor constraintEqualToAnchor:tag.trailingAnchor constant:10],
            [desc.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-10],
            [desc.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        ]];
        [stack addArrangedSubview:row];
    }

    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:card.topAnchor constant:12],
        [stack.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:12],
        [stack.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-12],
        [stack.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-12],
    ]];
    return card;
}

- (UIView *)makeActionsPanel {
    UIView *card = [UIView new];
    card.layer.cornerRadius = [SparkTheme cardRadius];
    card.layer.borderWidth = 1.0;
    [self.cards addObject:card];

    UIStackView *stack = [UIStackView new];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 8.0;
    [card addSubview:stack];

    UILabel *hdr = [UILabel new];
    hdr.text = @"QUICK ACCESS";
    hdr.font = [[SparkTheme shared] uiFont:10.5 weight:UIFontWeightBold];
    hdr.textColor = [[SparkTheme shared] textDesc];
    [stack addArrangedSubview:hdr];

    NSArray<NSDictionary *> *actions = @[
        @{@"title": @"New Script", @"sub": @"Open a blank tab in Editor", @"tag": @1},
        @{@"title": @"Execute Clipboard", @"sub": @"Run copied Luau code", @"tag": @2},
        @{@"title": @"Script Library", @"sub": @"Browse built-in & online scripts", @"tag": @3},
        @{@"title": @"Open Console", @"sub": @"Inspect Spark & game logs", @"tag": @4},
    ];

    for (NSDictionary *act in actions) {
        UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
        btn.tag = [act[@"tag"] integerValue];
        btn.layer.cornerRadius = [SparkTheme controlRadius];
        btn.layer.borderWidth = 1.0;
        btn.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
        btn.contentEdgeInsets = UIEdgeInsetsMake(8, 12, 8, 12);
        btn.titleLabel.font = [[SparkTheme shared] uiFont:12.5 weight:UIFontWeightMedium];
        [btn setTitle:[NSString stringWithFormat:@"%@  —  %@", act[@"title"], act[@"sub"]] forState:UIControlStateNormal];
        [btn setTitleColor:[[SparkTheme shared] textBright] forState:UIControlStateNormal];
        [btn addTarget:self action:@selector(quickActionTapped:) forControlEvents:UIControlEventTouchUpInside];
        [btn.heightAnchor constraintEqualToConstant:36].active = YES;
        [self.cards addObject:btn];
        [stack addArrangedSubview:btn];
    }

    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:card.topAnchor constant:12],
        [stack.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:12],
        [stack.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-12],
        [stack.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-12],
    ]];
    return card;
}

- (void)quickActionTapped:(UIButton *)sender {
    switch (sender.tag) {
        case 1:
            [self.delegate openScriptInEditor:@"untitled.luau" code:@"-- New Spark Script\n" executeImmediately:NO];
            break;
        case 2: {
            NSString *clip = [UIPasteboard generalPasteboard].string ?: @"";
            if (!clip.length) {
                [self.delegate showToast:@"Clipboard is empty" isError:YES];
                return;
            }
            SparkExecutionResult *res = [[LuauBridge shared] executeScript:clip chunkName:@"clipboard"];
            [self.delegate showToast:(res.success ? @"Executed clipboard" : res.diagnostic) isError:!res.success];
            break;
        }
        case 3:
            [self.delegate switchToTab:SparkTabScripts];
            break;
        case 4:
            [self.delegate switchToTab:SparkTabConsole];
            break;
        default:
            break;
    }
}

- (void)refreshData {
    NSUInteger scriptCount = [[SparkFS shared] listFilesInFolder:@"scripts" inWorkspace:NO].count;
    self.statScriptsVal.text = [NSString stringWithFormat:@"%lu", (unsigned long)scriptCount];
    self.statFavsVal.text = [NSString stringWithFormat:@"%lu", (unsigned long)[SparkSettings shared].favoriteScriptIDs.count];
    self.statTabsVal.text = @"1";

    LuauBridge *bridge = [LuauBridge shared];
    self.statusBadgeLabel.text = [NSString stringWithFormat:@"Spark 1.0 · %@", bridge.statusText];
    SparkTheme *t = [SparkTheme shared];
    if (bridge.state == SparkBridgeStateReady) {
        self.statusDot.backgroundColor = [t statusReady];
    } else if (bridge.state == SparkBridgeStateError) {
        self.statusDot.backgroundColor = [t statusError];
    } else {
        self.statusDot.backgroundColor = [t statusWarning];
    }
    [self updateSessionTimer];
}

- (void)updateSessionTimer {
    NSTimeInterval elapsed = [[NSDate date] timeIntervalSinceDate:[LuauBridge shared].sessionStartDate];
    NSInteger mins = (NSInteger)elapsed / 60;
    NSInteger secs = (NSInteger)elapsed % 60;
    self.statSessionVal.text = [NSString stringWithFormat:@"%ld:%02ld", (long)mins, (long)secs];
}

- (void)refreshTheme {
    SparkTheme *t = [SparkTheme shared];
    self.titleLabel.textColor = [t textBright];
    self.subtitleLabel.textColor = [t textDesc];
    self.statusBadgeLabel.textColor = [t textMain];

    for (UILabel *lbl in @[self.statScriptsVal, self.statFavsVal, self.statTabsVal, self.statSessionVal]) {
        lbl.textColor = [t textBright];
    }
    for (UIView *c in self.cards) {
        c.backgroundColor = [t bgBase];
        c.layer.borderColor = [t hairlineCard].CGColor;
    }
}

@end
