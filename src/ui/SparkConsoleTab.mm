#import "SparkTabs.h"
#import "SparkTheme.h"
#import "SparkConsole.h"
#import "SparkSettings.h"

@interface SparkConsoleTab () <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong) UIView *sidebar;
@property (nonatomic, strong) UITextField *filterField;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) SparkSwitch *autoScrollSwitch;
@property (nonatomic, strong) NSArray<SparkLogEntry *> *filteredEntries;
@property (nonatomic, assign) NSInteger sourceFilter; // -1 = all
@property (nonatomic, assign) NSInteger levelFilter;  // -1 = all
@end

@implementation SparkConsoleTab

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _sourceFilter = -1;
        _levelFilter = -1;
        [self buildUI];
        [self reloadLogs];
        [self refreshTheme];
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reloadLogs) name:SparkConsoleDidAppendNotification object:nil];
    }
    return self;
}

- (void)buildUI {
    self.sidebar = [UIView new];
    self.sidebar.translatesAutoresizingMaskIntoConstraints = NO;
    self.sidebar.layer.borderWidth = 1.0;
    [self addSubview:self.sidebar];

    UILabel *srcHdr = [UILabel new];
    srcHdr.translatesAutoresizingMaskIntoConstraints = NO;
    srcHdr.text = @"SOURCES";
    srcHdr.font = [[SparkTheme shared] uiFont:10.5 weight:UIFontWeightBold];
    srcHdr.textColor = [[SparkTheme shared] textDesc];
    [self.sidebar addSubview:srcHdr];

    UIStackView *srcStack = [UIStackView new];
    srcStack.translatesAutoresizingMaskIntoConstraints = NO;
    srcStack.axis = UILayoutConstraintAxisVertical;
    srcStack.spacing = 6.0;
    [self.sidebar addSubview:srcStack];

    NSArray *srcs = @[@{@"t": @"All", @"v": @(-1)}, @{@"t": @"Spark", @"v": @(0)}, @{@"t": @"Roblox", @"v": @(1)}];
    for (NSDictionary *s in srcs) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        b.tag = [s[@"v"] integerValue];
        b.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
        b.contentEdgeInsets = UIEdgeInsetsMake(6, 10, 6, 10);
        b.layer.cornerRadius = [SparkTheme controlRadius];
        b.titleLabel.font = [[SparkTheme shared] uiFont:12 weight:UIFontWeightMedium];
        [b setTitle:s[@"t"] forState:UIControlStateNormal];
        [b setTitleColor:[[SparkTheme shared] textMain] forState:UIControlStateNormal];
        [b addTarget:self action:@selector(sourceTapped:) forControlEvents:UIControlEventTouchUpInside];
        [srcStack addArrangedSubview:b];
    }

    UILabel *asLbl = [UILabel new];
    asLbl.translatesAutoresizingMaskIntoConstraints = NO;
    asLbl.text = @"Auto-scroll";
    asLbl.font = [[SparkTheme shared] uiFont:12 weight:UIFontWeightMedium];
    asLbl.textColor = [[SparkTheme shared] textMain];
    [self.sidebar addSubview:asLbl];

    self.autoScrollSwitch = [SparkSwitch new];
    self.autoScrollSwitch.translatesAutoresizingMaskIntoConstraints = NO;
    self.autoScrollSwitch.on = [SparkSettings shared].autoScrollConsole;
    [self.autoScrollSwitch addTarget:self action:@selector(autoScrollChanged) forControlEvents:UIControlEventValueChanged];
    [self.sidebar addSubview:self.autoScrollSwitch];

    UIView *topBar = [UIView new];
    topBar.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:topBar];

    self.filterField = [UITextField new];
    self.filterField.translatesAutoresizingMaskIntoConstraints = NO;
    self.filterField.placeholder = @"Filter output...";
    self.filterField.font = [[SparkTheme shared] uiFont:12 weight:UIFontWeightRegular];
    self.filterField.layer.cornerRadius = [SparkTheme controlRadius];
    self.filterField.layer.borderWidth = 1.0;
    self.filterField.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 8, 28)];
    self.filterField.leftViewMode = UITextFieldViewModeAlways;
    [self.filterField addTarget:self action:@selector(reloadLogs) forControlEvents:UIControlEventEditingChanged];
    [topBar addSubview:self.filterField];

    UIButton *clearBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    clearBtn.translatesAutoresizingMaskIntoConstraints = NO;
    clearBtn.layer.cornerRadius = [SparkTheme controlRadius];
    clearBtn.layer.borderWidth = 1.0;
    clearBtn.layer.borderColor = [[SparkTheme shared] hairlineInput].CGColor;
    clearBtn.contentEdgeInsets = UIEdgeInsetsMake(5, 10, 5, 10);
    clearBtn.titleLabel.font = [[SparkTheme shared] uiFont:11.5 weight:UIFontWeightMedium];
    [clearBtn setTitle:@"Clear" forState:UIControlStateNormal];
    [clearBtn setTitleColor:[[SparkTheme shared] textMain] forState:UIControlStateNormal];
    [clearBtn addTarget:self action:@selector(clearLogs) forControlEvents:UIControlEventTouchUpInside];
    [topBar addSubview:clearBtn];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    self.tableView.layer.cornerRadius = [SparkTheme controlRadius];
    self.tableView.layer.borderWidth = 1.0;
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    [self addSubview:self.tableView];

    [NSLayoutConstraint activateConstraints:@[
        [self.sidebar.topAnchor constraintEqualToAnchor:self.topAnchor],
        [self.sidebar.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [self.sidebar.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
        [self.sidebar.widthAnchor constraintEqualToConstant:160],

        [srcHdr.topAnchor constraintEqualToAnchor:self.sidebar.topAnchor constant:14],
        [srcHdr.leadingAnchor constraintEqualToAnchor:self.sidebar.leadingAnchor constant:12],

        [srcStack.topAnchor constraintEqualToAnchor:srcHdr.bottomAnchor constant:8],
        [srcStack.leadingAnchor constraintEqualToAnchor:self.sidebar.leadingAnchor constant:10],
        [srcStack.trailingAnchor constraintEqualToAnchor:self.sidebar.trailingAnchor constant:-10],

        [asLbl.leadingAnchor constraintEqualToAnchor:self.sidebar.leadingAnchor constant:12],
        [asLbl.bottomAnchor constraintEqualToAnchor:self.sidebar.bottomAnchor constant:-16],
        [self.autoScrollSwitch.trailingAnchor constraintEqualToAnchor:self.sidebar.trailingAnchor constant:-12],
        [self.autoScrollSwitch.centerYAnchor constraintEqualToAnchor:asLbl.centerYAnchor],

        [topBar.topAnchor constraintEqualToAnchor:self.topAnchor constant:12],
        [topBar.leadingAnchor constraintEqualToAnchor:self.sidebar.trailingAnchor constant:12],
        [topBar.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-12],
        [topBar.heightAnchor constraintEqualToConstant:30],

        [self.filterField.leadingAnchor constraintEqualToAnchor:topBar.leadingAnchor],
        [self.filterField.topAnchor constraintEqualToAnchor:topBar.topAnchor],
        [self.filterField.bottomAnchor constraintEqualToAnchor:topBar.bottomAnchor],
        [self.filterField.trailingAnchor constraintEqualToAnchor:clearBtn.leadingAnchor constant:-8],

        [clearBtn.trailingAnchor constraintEqualToAnchor:topBar.trailingAnchor],
        [clearBtn.topAnchor constraintEqualToAnchor:topBar.topAnchor],
        [clearBtn.bottomAnchor constraintEqualToAnchor:topBar.bottomAnchor],

        [self.tableView.topAnchor constraintEqualToAnchor:topBar.bottomAnchor constant:10],
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.sidebar.trailingAnchor constant:12],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-12],
        [self.tableView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-12],
    ]];
}

- (void)sourceTapped:(UIButton *)sender {
    self.sourceFilter = sender.tag;
    [self reloadLogs];
}

- (void)autoScrollChanged {
    [SparkSettings shared].autoScrollConsole = self.autoScrollSwitch.isOn;
    [[SparkSettings shared] save];
}

- (void)clearLogs {
    [[SparkConsole shared] clear];
}

- (void)reloadLogs {
    NSArray<SparkLogEntry *> *all = [SparkConsole shared].entries;
    NSString *q = self.filterField.text ?: @"";
    NSMutableArray<SparkLogEntry *> *res = [NSMutableArray array];
    for (SparkLogEntry *e in all) {
        if (self.sourceFilter >= 0 && e.source != self.sourceFilter) continue;
        if (self.levelFilter >= 0 && e.level != self.levelFilter) continue;
        if (q.length && ![e.message localizedCaseInsensitiveContainsString:q]) continue;
        [res addObject:e];
    }
    self.filteredEntries = res;
    [self.tableView reloadData];
    if ([SparkSettings shared].autoScrollConsole && res.count > 0) {
        NSIndexPath *last = [NSIndexPath indexPathForRow:(NSInteger)res.count - 1 inSection:0];
        [self.tableView scrollToRowAtIndexPath:last atScrollPosition:UITableViewScrollPositionBottom animated:NO];
    }
}

#pragma mark - UITableView

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.filteredEntries.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"lcell"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"lcell"];
        cell.backgroundColor = [UIColor clearColor];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.textLabel.numberOfLines = 0;
    }
    SparkTheme *t = [SparkTheme shared];
    SparkLogEntry *e = self.filteredEntries[indexPath.row];
    cell.textLabel.font = [t monoFont:11.0 weight:UIFontWeightRegular];
    if (e.level == SparkLogLevelError) cell.textLabel.textColor = [t statusError];
    else if (e.level == SparkLogLevelWarning) cell.textLabel.textColor = [t statusWarning];
    else cell.textLabel.textColor = [t textMain];
    cell.textLabel.text = [NSString stringWithFormat:@"[%@] %@", e.timestamp, e.message];
    return cell;
}

- (void)refreshTheme {
    SparkTheme *t = [SparkTheme shared];
    self.sidebar.backgroundColor = [t bgPanel];
    self.sidebar.layer.borderColor = [t hairlineCard].CGColor;
    self.filterField.backgroundColor = [t bgBase];
    self.filterField.textColor = [t textBright];
    self.filterField.layer.borderColor = [t hairlineInput].CGColor;
    self.tableView.backgroundColor = [t bgBase];
    self.tableView.layer.borderColor = [t hairlineInput].CGColor;
    [self.tableView reloadData];
}

@end
