#import "SparkTabs.h"
#import "SparkTheme.h"
#import "SparkNetworkBridge.h"
#import "SparkSettings.h"

@interface SparkScriptsTab () <UICollectionViewDataSource, UICollectionViewDelegateFlowLayout>
@property (nonatomic, strong) UIView *sidebar;
@property (nonatomic, strong) UITextField *searchField;
@property (nonatomic, strong) UICollectionView *grid;
@property (nonatomic, strong) NSArray<NSDictionary *> *builtInScripts;
@property (nonatomic, strong) NSArray<NSDictionary *> *displayedScripts;
@property (nonatomic, copy) NSString *activeFilter;
@property (nonatomic, strong) NSMutableArray<UIButton *> *filterButtons;
@end

@implementation SparkScriptsTab

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _activeFilter = @"All";
        _filterButtons = [NSMutableArray array];
        _builtInScripts = @[
            @{@"id": @"iy", @"title": @"Infinite Yield", @"source": @"Built-in", @"desc": @"Classic admin command suite", @"script": @"loadstring(game:HttpGet('https://raw.githubusercontent.com/EdgeIY/infiniteyield/master/source'))()"},
            @{@"id": @"dex", @"title": @"Dex++ Explorer", @"source": @"Built-in", @"desc": @"Instance hierarchy & property inspector", @"script": @"loadstring(game:HttpGet('https://raw.githubusercontent.com/infyiff/backup/main/dex.lua'))()"},
            @{@"id": @"cobalt", @"title": @"Cobalt", @"source": @"Built-in", @"desc": @"RemoteEvent & RemoteFunction spy", @"script": @"loadstring(game:HttpGet('https://github.com/notpoiu/cobalt/releases/latest/download/Cobalt.luau'))()"},
            @{@"id": @"simplespy", @"title": @"Simple Spy", @"source": @"Built-in", @"desc": @"Lightweight remote logger", @"script": @"loadstring(game:HttpGet('https://raw.githubusercontent.com/exxtremestuffs/SimpleSpySource/master/SimpleSpy.lua'))()"}
        ];
        _displayedScripts = _builtInScripts;
        [self buildUI];
        [self refreshTheme];
    }
    return self;
}

- (void)buildUI {
    self.sidebar = [UIView new];
    self.sidebar.translatesAutoresizingMaskIntoConstraints = NO;
    self.sidebar.layer.borderWidth = 1.0;
    [self addSubview:self.sidebar];

    UIStackView *sideStack = [UIStackView new];
    sideStack.translatesAutoresizingMaskIntoConstraints = NO;
    sideStack.axis = UILayoutConstraintAxisVertical;
    sideStack.spacing = 6.0;
    [self.sidebar addSubview:sideStack];

    for (NSString *cat in @[@"All", @"Favorites", @"ScriptBlox", @"Rscripts"]) {
        UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
        btn.layer.cornerRadius = [SparkTheme controlRadius];
        btn.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
        btn.contentEdgeInsets = UIEdgeInsetsMake(7, 10, 7, 10);
        btn.titleLabel.font = [[SparkTheme shared] uiFont:12 weight:UIFontWeightMedium];
        [btn setTitle:cat forState:UIControlStateNormal];
        [btn addTarget:self action:@selector(categoryTapped:) forControlEvents:UIControlEventTouchUpInside];
        [self.filterButtons addObject:btn];
        [sideStack addArrangedSubview:btn];
    }

    self.searchField = [UITextField new];
    self.searchField.translatesAutoresizingMaskIntoConstraints = NO;
    self.searchField.placeholder = @"Search scripts or query online...";
    self.searchField.font = [[SparkTheme shared] uiFont:12 weight:UIFontWeightRegular];
    self.searchField.layer.cornerRadius = [SparkTheme controlRadius];
    self.searchField.layer.borderWidth = 1.0;
    self.searchField.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 10, 30)];
    self.searchField.leftViewMode = UITextFieldViewModeAlways;
    [self.searchField addTarget:self action:@selector(searchSubmitted) forControlEvents:UIControlEventEditingDidEndOnExit];
    [self addSubview:self.searchField];

    UICollectionViewFlowLayout *layout = [[UICollectionViewFlowLayout alloc] init];
    layout.minimumLineSpacing = 10;
    layout.minimumInteritemSpacing = 10;
    self.grid = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:layout];
    self.grid.translatesAutoresizingMaskIntoConstraints = NO;
    self.grid.backgroundColor = [UIColor clearColor];
    self.grid.dataSource = self;
    self.grid.delegate = self;
    [self.grid registerClass:[UICollectionViewCell class] forCellWithReuseIdentifier:@"scell"];
    [self addSubview:self.grid];

    [NSLayoutConstraint activateConstraints:@[
        [self.sidebar.topAnchor constraintEqualToAnchor:self.topAnchor],
        [self.sidebar.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [self.sidebar.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
        [self.sidebar.widthAnchor constraintEqualToConstant:160],

        [sideStack.topAnchor constraintEqualToAnchor:self.sidebar.topAnchor constant:14],
        [sideStack.leadingAnchor constraintEqualToAnchor:self.sidebar.leadingAnchor constant:10],
        [sideStack.trailingAnchor constraintEqualToAnchor:self.sidebar.trailingAnchor constant:-10],

        [self.searchField.topAnchor constraintEqualToAnchor:self.topAnchor constant:12],
        [self.searchField.leadingAnchor constraintEqualToAnchor:self.sidebar.trailingAnchor constant:14],
        [self.searchField.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-14],
        [self.searchField.heightAnchor constraintEqualToConstant:32],

        [self.grid.topAnchor constraintEqualToAnchor:self.searchField.bottomAnchor constant:12],
        [self.grid.leadingAnchor constraintEqualToAnchor:self.sidebar.trailingAnchor constant:14],
        [self.grid.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-14],
        [self.grid.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-12],
    ]];
}

- (void)categoryTapped:(UIButton *)sender {
    self.activeFilter = sender.currentTitle ?: @"All";
    [self refreshTheme];
    [self searchSubmitted];
}

- (void)searchSubmitted {
    NSString *q = self.searchField.text ?: @"";
    if ([self.activeFilter isEqualToString:@"ScriptBlox"]) {
        [[SparkNetworkBridge shared] fetchScriptBlox:q completion:^(NSArray<NSDictionary *> *items, NSError *err) {
            self.displayedScripts = items;
            [self.grid reloadData];
        }];
    } else if ([self.activeFilter isEqualToString:@"Rscripts"]) {
        [[SparkNetworkBridge shared] fetchRscripts:q completion:^(NSArray<NSDictionary *> *items, NSError *err) {
            self.displayedScripts = items;
            [self.grid reloadData];
        }];
    } else if ([self.activeFilter isEqualToString:@"Favorites"]) {
        NSSet *favs = [SparkSettings shared].favoriteScriptIDs;
        NSMutableArray *f = [NSMutableArray array];
        for (NSDictionary *d in self.builtInScripts) {
            if ([favs containsObject:d[@"id"]]) [f addObject:d];
        }
        self.displayedScripts = f;
        [self.grid reloadData];
    } else {
        if (!q.length) {
            self.displayedScripts = self.builtInScripts;
        } else {
            NSMutableArray *f = [NSMutableArray array];
            for (NSDictionary *d in self.builtInScripts) {
                if ([d[@"title"] localizedCaseInsensitiveContainsString:q]) [f addObject:d];
            }
            self.displayedScripts = f;
        }
        [self.grid reloadData];
    }
}

#pragma mark - UICollectionView

- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    return self.displayedScripts.count;
}

- (CGSize)collectionView:(UICollectionView *)collectionView layout:(UICollectionViewLayout *)collectionViewLayout sizeForItemAtIndexPath:(NSIndexPath *)indexPath {
    CGFloat w = (collectionView.bounds.size.width - 10.0) * 0.5;
    return CGSizeMake(MAX(180, w), 88.0);
}

- (UICollectionViewCell *)collectionView:(UICollectionView *)collectionView cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    UICollectionViewCell *cell = [collectionView dequeueReusableCellWithReuseIdentifier:@"scell" forIndexPath:indexPath];
    for (UIView *sub in cell.contentView.subviews) [sub removeFromSuperview];

    SparkTheme *t = [SparkTheme shared];
    NSDictionary *item = self.displayedScripts[indexPath.item];

    cell.contentView.backgroundColor = [t bgBase];
    cell.contentView.layer.cornerRadius = [SparkTheme cardRadius];
    cell.contentView.layer.borderWidth = 1.0;
    cell.contentView.layer.borderColor = [t hairlineCard].CGColor;

    UILabel *title = [UILabel new];
    title.translatesAutoresizingMaskIntoConstraints = NO;
    title.text = item[@"title"];
    title.font = [t uiFont:13 weight:UIFontWeightSemibold];
    title.textColor = [t textBright];

    UILabel *desc = [UILabel new];
    desc.translatesAutoresizingMaskIntoConstraints = NO;
    desc.text = [NSString stringWithFormat:@"%@ · %@", item[@"source"], item[@"desc"]];
    desc.font = [t uiFont:11 weight:UIFontWeightRegular];
    desc.textColor = [t textDesc];

    UIButton *runBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    runBtn.translatesAutoresizingMaskIntoConstraints = NO;
    runBtn.tag = indexPath.item;
    runBtn.backgroundColor = [t accent];
    runBtn.layer.cornerRadius = [SparkTheme controlRadius];
    runBtn.contentEdgeInsets = UIEdgeInsetsMake(4, 12, 4, 12);
    runBtn.titleLabel.font = [t uiFont:11.5 weight:UIFontWeightSemibold];
    [runBtn setTitle:@"▶ Execute" forState:UIControlStateNormal];
    [runBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [runBtn addTarget:self action:@selector(runCardTapped:) forControlEvents:UIControlEventTouchUpInside];

    [cell.contentView addSubview:title];
    [cell.contentView addSubview:desc];
    [cell.contentView addSubview:runBtn];

    [NSLayoutConstraint activateConstraints:@[
        [title.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor constant:12],
        [title.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:12],
        [title.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-12],

        [desc.topAnchor constraintEqualToAnchor:title.bottomAnchor constant:3],
        [desc.leadingAnchor constraintEqualToAnchor:title.leadingAnchor],
        [desc.trailingAnchor constraintEqualToAnchor:title.trailingAnchor],

        [runBtn.bottomAnchor constraintEqualToAnchor:cell.contentView.bottomAnchor constant:-10],
        [runBtn.leadingAnchor constraintEqualToAnchor:title.leadingAnchor],
    ]];
    return cell;
}

- (void)runCardTapped:(UIButton *)sender {
    NSDictionary *item = self.displayedScripts[sender.tag];
    [self.delegate openScriptInEditor:item[@"title"] code:item[@"script"] executeImmediately:YES];
}

- (void)refreshTheme {
    SparkTheme *t = [SparkTheme shared];
    self.sidebar.backgroundColor = [t bgPanel];
    self.sidebar.layer.borderColor = [t hairlineCard].CGColor;
    self.searchField.backgroundColor = [t bgBase];
    self.searchField.textColor = [t textBright];
    self.searchField.layer.borderColor = [t hairlineInput].CGColor;

    for (UIButton *b in self.filterButtons) {
        BOOL active = [b.currentTitle isEqualToString:self.activeFilter];
        b.backgroundColor = active ? [t bgSurface] : [UIColor clearColor];
        [b setTitleColor:(active ? [t textBright] : [t textDesc]) forState:UIControlStateNormal];
    }
    [self.grid reloadData];
}

@end
