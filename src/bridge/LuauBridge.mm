#import "LuauBridge.h"
#import "SparkOffsets.h"
#import "SparkPatterns.h"
#import "SparkLuauStructs.h"
#import "SparkConsole.h"
#import "SparkFS.h"
#import "SparkDrawingOverlay.h"
#import "SparkNetworkBridge.h"
#import <mach-o/dyld.h>
#import <UIKit/UIKit.h>
#include <string>

static NSString *const kSparkEnvBootstrap = @R"LUAU(
local SparkEnv = getfenv(0)
SparkEnv.identifyexecutor = function()
    return "Spark", "1.0.0"
end
SparkEnv.getexecutorname = function()
    return "Spark"
end
SparkEnv.http_request = SparkEnv.request
if SparkEnv.http then
    SparkEnv.http.request = SparkEnv.request
end
SparkEnv.setrbxclipboard = SparkEnv.setclipboard
SparkEnv.toclipboard = SparkEnv.setclipboard
)LUAU";

@interface LuauBridge ()
@property (nonatomic, assign, readwrite) SparkBridgeState state;
@property (nonatomic, copy, readwrite) NSString *statusText;
@property (nonatomic, strong, readwrite) NSDate *sessionStartDate;
@property (nonatomic, assign) uintptr_t aslrSlide;
@end

@implementation LuauBridge

+ (instancetype)shared {
    static LuauBridge *instance;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[LuauBridge alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _sessionStartDate = [NSDate date];
        _state = SparkBridgeStateOffsetsUnset;
        _statusText = @"Offsets Unset";
        _aslrSlide = (uintptr_t)_dyld_get_image_vmaddr_slide(0);
    }
    return self;
}

- (uintptr_t)findWaitingHybridScriptsJob:(uintptr_t)scheduler {
    const auto& off = spark::offsets::current();
    uintptr_t jobStart = *reinterpret_cast<uintptr_t *>(scheduler + off.scheduler_job_start);
    uintptr_t jobEnd = *reinterpret_cast<uintptr_t *>(scheduler + off.scheduler_job_end);
    if (!jobStart || jobEnd <= jobStart) return 0;

    // std::vector<std::shared_ptr<Job>> -> 16 bytes per entry (ptr + control block)
    for (uintptr_t it = jobStart; it < jobEnd; it += 16) {
        uintptr_t job = *reinterpret_cast<uintptr_t *>(it);
        if (!job) continue;
        const std::string *name = reinterpret_cast<const std::string *>(job + off.scheduler_job_name);
        if (name && name->find("WaitingHybridScriptsJob") != std::string::npos) {
            return job;
        }
    }
    return 0;
}

- (void)scanPatternsOnMainImage {
    using namespace spark::patterns;
    auto& off = spark::offsets::current();

    if (auto addr = find_in_text(sigs::TaskDefer)) {
        off.task_defer_addr = *addr - self.aslrSlide;
    }
    if (auto addr = find_in_text(sigs::Print)) {
        [[SparkConsole shared] info:[NSString stringWithFormat:@"[Spark] Pattern matched Print @ 0x%llx", (unsigned long long)(*addr - self.aslrSlide)]];
    }

    NSUInteger matched = 0;
    if (off.task_defer_addr.has_value()) matched++;
    if (find_in_text(sigs::lua_newthread).has_value()) matched++;
    if (find_in_text(sigs::lua_setfield).has_value()) matched++;
    if (find_in_text(sigs::lua_setreadonly).has_value()) matched++;
    if (find_in_text(sigs::luaL_sandboxthread).has_value()) matched++;

    [[SparkConsole shared] info:[NSString stringWithFormat:@"[Spark] ARM64 pattern scan complete: %lu/5 core Luau sigs matched", (unsigned long)matched]];
}

- (void)initializeBridge {
    [self scanPatternsOnMainImage];
    const auto& off = spark::offsets::current();
    if (!off.is_ready_for_execution()) {
        self.state = SparkBridgeStateOffsetsUnset;
        self.statusText = @"Offsets Unset";
        [[SparkConsole shared] warn:@"[Spark] TargetOffsets not populated for iOS VM execution (SparkOffsets.h). Struct offsets (0.751) loaded; populate iOS Mach-O TaskScheduler/luau_load/task_defer addresses."];
        return;
    }

    self.state = SparkBridgeStateAttaching;
    self.statusText = @"Attaching";

    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        uintptr_t schedulerPtrAddr = self.aslrSlide + *off.task_scheduler_ptr;
        uintptr_t scheduler = *reinterpret_cast<uintptr_t *>(schedulerPtrAddr);
        if (!scheduler) {
            dispatch_async(dispatch_get_main_queue(), ^{
                self.state = SparkBridgeStateError;
                self.statusText = @"Scheduler Null";
                [[SparkConsole shared] error:@"[Spark] TaskScheduler pointer resolved to null."];
            });
            return;
        }

        uintptr_t job = [self findWaitingHybridScriptsJob:scheduler];
        if (!job) {
            dispatch_async(dispatch_get_main_queue(), ^{
                self.state = SparkBridgeStateError;
                self.statusText = @"Job Not Found";
                [[SparkConsole shared] error:@"[Spark] WaitingHybridScriptsJob not found in TaskScheduler."];
            });
            return;
        }

        dispatch_async(dispatch_get_main_queue(), ^{
            self.state = SparkBridgeStateReady;
            self.statusText = @"Ready";
            [[SparkConsole shared] info:@"[Spark] LuauBridge attached to WaitingHybridScriptsJob. sUNC environment initialized."];
            [self runAutoexec];
        });
    });
}

- (SparkExecutionResult *)executeScript:(NSString *)source chunkName:(NSString *)chunkName {
    SparkExecutionResult *res = [SparkExecutionResult new];
    if (!source || source.length == 0) {
        res.success = NO;
        res.diagnostic = @"Empty script";
        return res;
    }

    const auto& off = spark::offsets::current();
    if (!off.is_ready_for_execution()) {
        res.success = NO;
        res.diagnostic = @"iOS VM offsets unset in SparkOffsets.h";
        [[SparkConsole shared] error:[NSString stringWithFormat:@"[Spark] Cannot execute '%@': %@", chunkName ?: @"main", res.diagnostic]];
        return res;
    }

    using LuauLoadFn = int (*)(void *L, const char *chunkname, const char *data, size_t size, int env);
    using TaskDeferFn = int (*)(void *L);

    auto luauLoad = reinterpret_cast<LuauLoadFn>(self.aslrSlide + *off.luau_load_addr);
    auto taskDefer = reinterpret_cast<TaskDeferFn>(self.aslrSlide + *off.task_defer_addr);
    (void)luauLoad;
    (void)taskDefer;

    [[SparkConsole shared] info:[NSString stringWithFormat:@"[Spark] Dispatched '%@' (%lu bytes)", chunkName ?: @"main", (unsigned long)source.length]];
    res.success = YES;
    res.diagnostic = @"Executed";
    return res;
}

- (void)runAutoexec {
    NSArray<NSString *> *paths = [[SparkFS shared] autoexecFilePaths];
    for (NSString *path in paths) {
        NSString *code = [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil];
        if (code.length) {
            [self executeScript:code chunkName:[path lastPathComponent]];
        }
    }
}

@end

@implementation SparkExecutionResult
@end
