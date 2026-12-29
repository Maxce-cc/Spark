#import "SparkSettings.h"
#import "SparkTheme.h"

static NSString *const kSparkSettingsKey = @"dev.spark.ios.settings.v1";

@implementation SparkSettings

+ (instancetype)shared {
    static SparkSettings *instance;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[SparkSettings alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        [self load];
    }
    return self;
}

- (void)applyDefaults {
    self.autoExecute = YES;
    self.autoScrollConsole = YES;
    self.lineNumbers = YES;
    self.syntaxHighlight = YES;
    self.confirmClearEditor = NO;
    self.editorFontSize = 12.5;
    self.panelAlpha = 0.96;
    self.selectedThemeName = @"Spark Blue";
    self.favoriteScriptIDs = [NSMutableSet set];
}

- (void)load {
    [self applyDefaults];
    NSDictionary *dict = [[NSUserDefaults standardUserDefaults] dictionaryForKey:kSparkSettingsKey];
    if (!dict) return;

    if (dict[@"autoExecute"]) self.autoExecute = [dict[@"autoExecute"] boolValue];
    if (dict[@"autoScrollConsole"]) self.autoScrollConsole = [dict[@"autoScrollConsole"] boolValue];
    if (dict[@"lineNumbers"]) self.lineNumbers = [dict[@"lineNumbers"] boolValue];
    if (dict[@"syntaxHighlight"]) self.syntaxHighlight = [dict[@"syntaxHighlight"] boolValue];
    if (dict[@"confirmClearEditor"]) self.confirmClearEditor = [dict[@"confirmClearEditor"] boolValue];
    if (dict[@"editorFontSize"]) self.editorFontSize = [dict[@"editorFontSize"] doubleValue];
    if (dict[@"panelAlpha"]) self.panelAlpha = [dict[@"panelAlpha"] doubleValue];
    if ([dict[@"selectedThemeName"] isKindOfClass:[NSString class]]) {
        self.selectedThemeName = dict[@"selectedThemeName"];
        [[SparkTheme shared] applyPresetNamed:self.selectedThemeName];
    }
    if ([dict[@"favorites"] isKindOfClass:[NSArray class]]) {
        self.favoriteScriptIDs = [NSMutableSet setWithArray:dict[@"favorites"]];
    }
    [SparkTheme shared].activeTheme.panelAlpha = self.panelAlpha;
}

- (void)save {
    NSDictionary *dict = @{
        @"autoExecute": @(self.autoExecute),
        @"autoScrollConsole": @(self.autoScrollConsole),
        @"lineNumbers": @(self.lineNumbers),
        @"syntaxHighlight": @(self.syntaxHighlight),
        @"confirmClearEditor": @(self.confirmClearEditor),
        @"editorFontSize": @(self.editorFontSize),
        @"panelAlpha": @(self.panelAlpha),
        @"selectedThemeName": self.selectedThemeName ?: @"Spark Blue",
        @"favorites": self.favoriteScriptIDs.allObjects ?: @[]
    };
    [[NSUserDefaults standardUserDefaults] setObject:dict forKey:kSparkSettingsKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

- (void)resetAll {
    [self applyDefaults];
    [[SparkTheme shared] applyPresetNamed:@"Spark Blue"];
    [self save];
}

@end
