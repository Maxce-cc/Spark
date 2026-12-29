#import "SparkTabs.h"
#import "SparkTheme.h"
#import "SparkFS.h"
#import "SparkSettings.h"
#import "LuauBridge.h"

@interface SparkEditorTab () <UITableViewDataSource, UITableViewDelegate, UITextViewDelegate>
@property (nonatomic, strong) UIView *sidebar;
@property (nonatomic, strong) UITextField *searchField;
@property (nonatomic, strong) UITableView *fileTable;
@property (nonatomic, strong) NSArray<NSString *> *filePaths;
@property (nonatomic, strong) NSArray<NSString *> *filteredPaths;

@property (nonatomic, strong) UIView *editorPanel;
@property (nonatomic, strong) UIStackView *tabStrip;
@property (nonatomic, strong) UIButton *executeBtn;
@property (nonatomic, strong) UIButton *saveBtn;
@property (nonatomic, strong) UIButton *clipboardBtn;
@property (nonatomic, strong) UIButton *clearBtn;
@property (nonatomic, strong) UITextView *codeView;

@property (nonatomic, strong) NSMutableArray<NSMutableDictionary *> *tabs;
@property (nonatomic, assign) NSInteger activeTabIndex;
@end

@implementation SparkEditorTab

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _tabs = [NSMutableArray array];
        NSString *starter = [[SparkFS shared] readTextFile:@"scripts/main.luau" inWorkspace:NO error:nil] ?: @"-- Spark | Luau Executor\n";
        [_tabs addObject:[@{@"title": @"main.luau", @"path": @"scripts/main.luau", @"code": starter} mutableCopy]];
        _activeTabIndex = 0;

        [self buildUI];
        [self reloadFiles];
        [self loadActiveTab];
        [self refreshTheme];
    }
    return self;
}

- (NSUInteger)openTabCount {
    return self.tabs.count;
}

- (void)buildUI {
    self.sidebar = [UIView new];
    self.sidebar.translatesAutoresizingMaskIntoConstraints = NO;
    self.sidebar.layer.borderWidth = 1.0;
    [self addSubview:self.sidebar];

    UILabel *filesHdr = [UILabel new];
    filesHdr.translatesAutoresizingMaskIntoConstraints = NO;
    filesHdr.text = @"FILES";
    filesHdr.font = [[SparkTheme shared] uiFont:10.5 weight:UIFontWeightBold];
    filesHdr.textColor = [[SparkTheme shared] textDesc];
    [self.sidebar addSubview:filesHdr];

    self.searchField = [UITextField new];
    self.searchField.translatesAutoresizingMaskIntoConstraints = NO;
    self.searchField.placeholder = @"Search files...";
    self.searchField.font = [[SparkTheme shared] uiFont:12 weight:UIFontWeightRegular];
    self.searchField.layer.cornerRadius = [SparkTheme controlRadius];
    self.searchField.layer.borderWidth = 1.0;
    self.searchField.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 8, 28)];
    self.searchField.leftViewMode = UITextFieldViewModeAlways;
    [self.searchField addTarget:self action:@selector(filterFiles) forControlEvents:UIControlEventEditingChanged];
    [self.sidebar addSubview:self.searchField];

    self.fileTable = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.fileTable.translatesAutoresizingMaskIntoConstraints = NO;
    self.fileTable.backgroundColor = [UIColor clearColor];
    self.fileTable.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.fileTable.dataSource = self;
    self.fileTable.delegate = self;
    [self.sidebar addSubview:self.fileTable];

    self.editorPanel = [UIView new];
    self.editorPanel.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:self.editorPanel];

    UIView *toolbar = [UIView new];
    toolbar.translatesAutoresizingMaskIntoConstraints = NO;
    [self.editorPanel addSubview:toolbar];

    self.tabStrip = [UIStackView new];
    self.tabStrip.translatesAutoresizingMaskIntoConstraints = NO;
    self.tabStrip.axis = UILayoutConstraintAxisHorizontal;
    self.tabStrip.spacing = 6.0;
    [toolbar addSubview:self.tabStrip];

    self.saveBtn = [self makeSecButton:@"Save" action:@selector(saveTapped)];
    self.clipboardBtn = [self makeSecButton:@"Copy" action:@selector(copyTapped)];
    self.clearBtn = [self makeSecButton:@"Clear" action:@selector(clearTapped)];

    self.executeBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    self.executeBtn.translatesAutoresizingMaskIntoConstraints = NO;
    self.executeBtn.layer.cornerRadius = [SparkTheme controlRadius];
    self.executeBtn.contentEdgeInsets = UIEdgeInsetsMake(6, 14, 6, 14);
    self.executeBtn.titleLabel.font = [[SparkTheme shared] uiFont:12 weight:UIFontWeightSemibold];
    [self.executeBtn setTitle:@"▶ Execute" forState:UIControlStateNormal];
    [self.executeBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [self.executeBtn addTarget:self action:@selector(executeTapped) forControlEvents:UIControlEventTouchUpInside];

    UIStackView *btnRow = [[UIStackView alloc] initWithArrangedSubviews:@[self.saveBtn, self.clipboardBtn, self.clearBtn, self.executeBtn]];
    btnRow.translatesAutoresizingMaskIntoConstraints = NO;
    btnRow.axis = UILayoutConstraintAxisHorizontal;
    btnRow.spacing = 6.0;
    [toolbar addSubview:btnRow];

    self.codeView = [UITextView new];
    self.codeView.translatesAutoresizingMaskIntoConstraints = NO;
    self.codeView.layer.cornerRadius = [SparkTheme controlRadius];
    self.codeView.layer.borderWidth = 1.0;
    self.codeView.autocapitalizationType = UITextAutocapitalizationTypeNone;
    self.codeView.autocorrectionType = UITextAutocorrectionTypeNo;
    self.codeView.smartQuotesType = UITextSmartQuotesTypeNo;
    self.codeView.smartDashesType = UITextSmartDashesTypeNo;
    self.codeView.keyboardAppearance = UIKeyboardAppearanceDark;
    self.codeView.delegate = self;
    self.codeView.textContainerInset = UIEdgeInsetsMake(12, 12, 12, 12);
    self.codeView.inputAccessoryView = [self buildKeyboardBar];
    self.searchField.keyboardAppearance = UIKeyboardAppearanceDark;
    self.searchField.returnKeyType = UIReturnKeyDone;
    [self.searchField addTarget:self action:@selector(dismissKeyboard) forControlEvents:UIControlEventEditingDidEndOnExit];
    [self.editorPanel addSubview:self.codeView];

    [NSLayoutConstraint activateConstraints:@[
        [self.sidebar.topAnchor constraintEqualToAnchor:self.topAnchor],
        [self.sidebar.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [self.sidebar.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
        [self.sidebar.widthAnchor constraintEqualToConstant:190],

        [filesHdr.topAnchor constraintEqualToAnchor:self.sidebar.topAnchor constant:14],
        [filesHdr.leadingAnchor constraintEqualToAnchor:self.sidebar.leadingAnchor constant:12],

        [self.searchField.topAnchor constraintEqualToAnchor:filesHdr.bottomAnchor constant:8],
        [self.searchField.leadingAnchor constraintEqualToAnchor:self.sidebar.leadingAnchor constant:10],
        [self.searchField.trailingAnchor constraintEqualToAnchor:self.sidebar.trailingAnchor constant:-10],
        [self.searchField.heightAnchor constraintEqualToConstant:28],

        [self.fileTable.topAnchor constraintEqualToAnchor:self.searchField.bottomAnchor constant:8],
        [self.fileTable.leadingAnchor constraintEqualToAnchor:self.sidebar.leadingAnchor constant:6],
        [self.fileTable.trailingAnchor constraintEqualToAnchor:self.sidebar.trailingAnchor constant:-6],
        [self.fileTable.bottomAnchor constraintEqualToAnchor:self.sidebar.bottomAnchor constant:-8],

        [self.editorPanel.topAnchor constraintEqualToAnchor:self.topAnchor],
        [self.editorPanel.leadingAnchor constraintEqualToAnchor:self.sidebar.trailingAnchor],
        [self.editorPanel.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [self.editorPanel.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],

        [toolbar.topAnchor constraintEqualToAnchor:self.editorPanel.topAnchor constant:10],
        [toolbar.leadingAnchor constraintEqualToAnchor:self.editorPanel.leadingAnchor constant:12],
        [toolbar.trailingAnchor constraintEqualToAnchor:self.editorPanel.trailingAnchor constant:-12],
        [toolbar.heightAnchor constraintEqualToConstant:32],

        [self.tabStrip.leadingAnchor constraintEqualToAnchor:toolbar.leadingAnchor],
        [self.tabStrip.centerYAnchor constraintEqualToAnchor:toolbar.centerYAnchor],
        [btnRow.trailingAnchor constraintEqualToAnchor:toolbar.trailingAnchor],
        [btnRow.centerYAnchor constraintEqualToAnchor:toolbar.centerYAnchor],

        [self.codeView.topAnchor constraintEqualToAnchor:toolbar.bottomAnchor constant:10],
        [self.codeView.leadingAnchor constraintEqualToAnchor:self.editorPanel.leadingAnchor constant:12],
        [self.codeView.trailingAnchor constraintEqualToAnchor:self.editorPanel.trailingAnchor constant:-12],
        [self.codeView.bottomAnchor constraintEqualToAnchor:self.editorPanel.bottomAnchor constant:-12],
    ]];
}

- (UIButton *)makeSecButton:(NSString *)title action:(SEL)action {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    b.layer.cornerRadius = [SparkTheme controlRadius];
    b.layer.borderWidth = 1.0;
    b.contentEdgeInsets = UIEdgeInsetsMake(6, 10, 6, 10);
    b.titleLabel.font = [[SparkTheme shared] uiFont:11.5 weight:UIFontWeightMedium];
    [b setTitle:title forState:UIControlStateNormal];
    [b addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return b;
}

- (void)reloadFiles {
    NSMutableArray *all = [NSMutableArray array];
    for (NSString *dir in @[@"autoexec", @"scripts", @"workspace", @"crashlogs"]) {
        [all addObjectsFromArray:[[SparkFS shared] listFilesInFolder:dir inWorkspace:NO]];
    }
    self.filePaths = all;
    [self filterFiles];
}

- (void)filterFiles {
    NSString *q = self.searchField.text;
    if (!q.length) {
        self.filteredPaths = self.filePaths;
    } else {
        NSMutableArray *f = [NSMutableArray array];
        for (NSString *p in self.filePaths) {
            if ([p localizedCaseInsensitiveContainsString:q]) [f addObject:p];
        }
        self.filteredPaths = f;
    }
    [self.fileTable reloadData];
}

- (void)openNewTabWithTitle:(NSString *)title code:(NSString *)code {
    [self.tabs addObject:[@{@"title": title ?: @"untitled.luau", @"path": @"", @"code": code ?: @""} mutableCopy]];
    self.activeTabIndex = self.tabs.count - 1;
    [self loadActiveTab];
}

- (void)loadActiveTab {
    for (UIView *v in self.tabStrip.arrangedSubviews) {
        [self.tabStrip removeArrangedSubview:v];
        [v removeFromSuperview];
    }
    SparkTheme *t = [SparkTheme shared];
    for (NSInteger i = 0; i < (NSInteger)self.tabs.count; i++) {
        UIButton *tb = [UIButton buttonWithType:UIButtonTypeSystem];
        tb.tag = i;
        tb.layer.cornerRadius = [SparkTheme controlRadius];
        tb.layer.borderWidth = 1.0;
        tb.contentEdgeInsets = UIEdgeInsetsMake(4, 10, 4, 10);
        tb.titleLabel.font = [t monoFont:11.5 weight:UIFontWeightMedium];
        [tb setTitle:self.tabs[i][@"title"] forState:UIControlStateNormal];
        BOOL active = (i == self.activeTabIndex);
        tb.backgroundColor = active ? [t bgSurface] : [t bgBase];
        tb.layer.borderColor = active ? [t highlightTop].CGColor : [t hairlineCard].CGColor;
        [tb setTitleColor:(active ? [t textBright] : [t textDesc]) forState:UIControlStateNormal];
        [tb addTarget:self action:@selector(tabSelected:) forControlEvents:UIControlEventTouchUpInside];
        [self.tabStrip addArrangedSubview:tb];
    }

    UIButton *addBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    addBtn.titleLabel.font = [t uiFont:14 weight:UIFontWeightMedium];
    [addBtn setTitle:@"+" forState:UIControlStateNormal];
    [addBtn setTitleColor:[t textSecondary] forState:UIControlStateNormal];
    [addBtn addTarget:self action:@selector(addBlankTab) forControlEvents:UIControlEventTouchUpInside];
    [self.tabStrip addArrangedSubview:addBtn];

    if (self.activeTabIndex >= 0 && self.activeTabIndex < (NSInteger)self.tabs.count) {
        [self applySyntaxHighlighting:self.tabs[self.activeTabIndex][@"code"]];
    }
}

- (void)tabSelected:(UIButton *)sender {
    self.activeTabIndex = sender.tag;
    [self loadActiveTab];
}

- (void)addBlankTab {
    [self openNewTabWithTitle:[NSString stringWithFormat:@"tab%lu.luau", (unsigned long)self.tabs.count + 1] code:@"-- Spark\n"];
}

- (void)textViewDidChange:(UITextView *)textView {
    if (self.activeTabIndex >= 0 && self.activeTabIndex < (NSInteger)self.tabs.count) {
        self.tabs[self.activeTabIndex][@"code"] = textView.text ?: @"";
    }
}

- (void)applySyntaxHighlighting:(NSString *)code {
    SparkTheme *t = [SparkTheme shared];
    CGFloat size = [SparkSettings shared].editorFontSize;
    UIFont *font = [t monoFont:size weight:UIFontWeightRegular];
    NSMutableAttributedString *attr = [[NSMutableAttributedString alloc] initWithString:(code ?: @"") attributes:@{
        NSFontAttributeName: font,
        NSForegroundColorAttributeName: [t textBright]
    }];

    if ([SparkSettings shared].syntaxHighlight && code.length > 0 && code.length < 32000) {
        NSArray<NSString *> *keywords = @[@"local", @"function", @"end", @"if", @"then", @"else", @"elseif", @"for", @"in", @"do", @"while", @"repeat", @"until", @"return", @"true", @"false", @"nil", @"and", @"or", @"not"];
        NSString *kwPattern = [NSString stringWithFormat:@"\\b(%@)\\b", [keywords componentsJoinedByString:@"|"]];
        NSRegularExpression *kwRe = [NSRegularExpression regularExpressionWithPattern:kwPattern options:0 error:nil];
        [kwRe enumerateMatchesInString:code options:0 range:NSMakeRange(0, code.length) usingBlock:^(NSTextCheckingResult *m, NSMatchingFlags flags, BOOL *stop) {
            [attr addAttribute:NSForegroundColorAttributeName value:[SparkTheme colorFromHex:@"#E06C75"] range:m.range];
        }];

        NSRegularExpression *strRe = [NSRegularExpression regularExpressionWithPattern:@"\"[^\"]*\"|'[^']*'" options:0 error:nil];
        [strRe enumerateMatchesInString:code options:0 range:NSMakeRange(0, code.length) usingBlock:^(NSTextCheckingResult *m, NSMatchingFlags flags, BOOL *stop) {
            [attr addAttribute:NSForegroundColorAttributeName value:[SparkTheme colorFromHex:@"#98C379"] range:m.range];
        }];

        NSRegularExpression *cmtRe = [NSRegularExpression regularExpressionWithPattern:@"--[^\n]*" options:0 error:nil];
        [cmtRe enumerateMatchesInString:code options:0 range:NSMakeRange(0, code.length) usingBlock:^(NSTextCheckingResult *m, NSMatchingFlags flags, BOOL *stop) {
            [attr addAttribute:NSForegroundColorAttributeName value:[t textMuted] range:m.range];
        }];
    }
    self.codeView.attributedText = attr;
}

- (void)executeTapped {
    NSString *code = self.codeView.text ?: @"";
    NSString *title = self.tabs[self.activeTabIndex][@"title"] ?: @"main.luau";
    SparkExecutionResult *res = [[LuauBridge shared] executeScript:code chunkName:title];
    [self.delegate showToast:(res.success ? @"Executed" : res.diagnostic) isError:!res.success];
}

- (void)saveTapped {
    NSMutableDictionary *tab = self.tabs[self.activeTabIndex];
    NSString *path = [tab[@"path"] length] ? tab[@"path"] : [@"scripts" stringByAppendingPathComponent:tab[@"title"]];
    BOOL ok = [[SparkFS shared] writeTextFile:path content:(self.codeView.text ?: @"") inWorkspace:NO error:nil];
    tab[@"path"] = path;
    [self reloadFiles];
    [self.delegate showToast:(ok ? @"Saved" : @"Save failed") isError:!ok];
}

- (void)copyTapped {
    [UIPasteboard generalPasteboard].string = self.codeView.text ?: @"";
    [self.delegate showToast:@"Copied to clipboard" isError:NO];
}

- (void)clearTapped {
    self.codeView.text = @"";
    self.tabs[self.activeTabIndex][@"code"] = @"";
}

#pragma mark - UITableView

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.filteredPaths.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    return 28.0;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"fcell"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"fcell"];
        cell.backgroundColor = [UIColor clearColor];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    }
    SparkTheme *t = [SparkTheme shared];
    cell.textLabel.font = [t monoFont:11.0 weight:UIFontWeightRegular];
    cell.textLabel.textColor = [t textMain];
    cell.textLabel.text = self.filteredPaths[indexPath.row];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    NSString *rel = self.filteredPaths[indexPath.row];
    NSString *content = [[SparkFS shared] readTextFile:rel inWorkspace:NO error:nil];
    if (content) {
        [self.tabs addObject:[@{@"title": [rel lastPathComponent], @"path": rel, @"code": content} mutableCopy]];
        self.activeTabIndex = self.tabs.count - 1;
        [self loadActiveTab];
    }
}

- (void)refreshTheme {
    SparkTheme *t = [SparkTheme shared];
    self.sidebar.backgroundColor = [t bgPanel];
    self.sidebar.layer.borderColor = [t hairlineCard].CGColor;
    self.searchField.backgroundColor = [t bgBase];
    self.searchField.textColor = [t textBright];
    self.searchField.layer.borderColor = [t hairlineInput].CGColor;
    self.codeView.backgroundColor = [t bgBase];
    self.codeView.layer.borderColor = [t hairlineInput].CGColor;
    self.executeBtn.backgroundColor = [t accent];

    for (UIButton *b in @[self.saveBtn, self.clipboardBtn, self.clearBtn]) {
        b.backgroundColor = [t bgSurface];
        b.layer.borderColor = [t hairlineInput].CGColor;
        [b setTitleColor:[t textBright] forState:UIControlStateNormal];
    }
    [self loadActiveTab];
}

- (UIView *)buildKeyboardBar {
    SparkTheme *t = [SparkTheme shared];
    UIView *bar = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 38)];
    bar.backgroundColor = [t bgPanel];

    UIView *topLine = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 1)];
    topLine.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    topLine.backgroundColor = [t hairlineCard];
    [bar addSubview:topLine];

    UIStackView *left = [UIStackView new];
    left.translatesAutoresizingMaskIntoConstraints = NO;
    left.axis = UILayoutConstraintAxisHorizontal;
    left.spacing = 6.0;
    [bar addSubview:left];

    for (NSString *sym in @[@"Tab", @"()", @"\"\"", @"=", @"local "]) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        b.backgroundColor = [t bgSurface];
        b.layer.cornerRadius = [SparkTheme controlRadius];
        b.layer.borderWidth = 1.0;
        b.layer.borderColor = [t hairlineInput].CGColor;
        b.contentEdgeInsets = UIEdgeInsetsMake(4, 10, 4, 10);
        b.titleLabel.font = [t monoFont:11.5 weight:UIFontWeightMedium];
        [b setTitle:sym forState:UIControlStateNormal];
        [b setTitleColor:[t textBright] forState:UIControlStateNormal];
        [b addTarget:self action:@selector(insertSnippet:) forControlEvents:UIControlEventTouchUpInside];
        [left addArrangedSubview:b];
    }

    UIButton *doneBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    doneBtn.translatesAutoresizingMaskIntoConstraints = NO;
    doneBtn.backgroundColor = [t accent];
    doneBtn.layer.cornerRadius = [SparkTheme controlRadius];
    doneBtn.contentEdgeInsets = UIEdgeInsetsMake(4, 12, 4, 12);
    doneBtn.titleLabel.font = [t uiFont:11.5 weight:UIFontWeightSemibold];
    [doneBtn setTitle:@"Done" forState:UIControlStateNormal];
    [doneBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [doneBtn addTarget:self action:@selector(dismissKeyboard) forControlEvents:UIControlEventTouchUpInside];
    [bar addSubview:doneBtn];

    [NSLayoutConstraint activateConstraints:@[
        [left.leadingAnchor constraintEqualToAnchor:bar.leadingAnchor constant:10],
        [left.centerYAnchor constraintEqualToAnchor:bar.centerYAnchor],
        [doneBtn.trailingAnchor constraintEqualToAnchor:bar.trailingAnchor constant:-10],
        [doneBtn.centerYAnchor constraintEqualToAnchor:bar.centerYAnchor],
    ]];
    return bar;
}

- (void)insertSnippet:(UIButton *)sender {
    NSString *title = [sender titleForState:UIControlStateNormal];
    if ([title isEqualToString:@"Tab"]) title = @"    ";
    [self.codeView insertText:title];
}

- (void)dismissKeyboard {
    [self endEditing:YES];
}

@end
