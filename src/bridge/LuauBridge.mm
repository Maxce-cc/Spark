#import "LuauBridge.h"
#include "Luau/BytecodeBuilder.h"
#include "Luau/Compiler.h"
#import "SparkConsole.h"
#import "SparkDrawingOverlay.h"
#import "SparkEnv.h"
#import "SparkFS.h"
#import "SparkLuauStructs.h"
#import "SparkNetworkBridge.h"
#import "SparkOffsets.h"
#import "SparkPatterns.h"
#import <UIKit/UIKit.h>
#import <mach-o/dyld.h>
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
@property(nonatomic, assign, readwrite) SparkBridgeState state;
@property(nonatomic, copy, readwrite) NSString *statusText;
@property(nonatomic, strong, readwrite) NSDate *sessionStartDate;
@property(nonatomic, assign) uintptr_t aslrSlide;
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
    _aslrSlide = (uintptr_t)_dyld_get_image_vmaddr_slide(
        spark::patterns::find_roblox_image_index());
  }
  return self;
}

- (uintptr_t)findWaitingHybridScriptsJob:(uintptr_t)scheduler {
  const auto &off = spark::offsets::current();
  uintptr_t jobStart =
      *reinterpret_cast<uintptr_t *>(scheduler + off.scheduler_job_start);
  uintptr_t jobEnd =
      *reinterpret_cast<uintptr_t *>(scheduler + off.scheduler_job_end);
  if (!jobStart || jobEnd <= jobStart)
    return 0;

  // std::vector<std::shared_ptr<Job>> -> 16 bytes per entry (ptr + control
  // block)
  for (uintptr_t it = jobStart; it < jobEnd; it += 16) {
    uintptr_t job = *reinterpret_cast<uintptr_t *>(it);
    if (!job)
      continue;
    const std::string *name =
        reinterpret_cast<const std::string *>(job + off.scheduler_job_name);
    if (name && name->find("WaitingHybridScriptsJob") != std::string::npos) {
      return job;
    }
  }
  return 0;
}

- (void)scanPatternsOnMainImage {
  using namespace spark::patterns;
  auto &off = spark::offsets::current();

  if (auto addr = find_in_text(sigs::TaskDefer)) {
    off.task_defer_addr = *addr - self.aslrSlide;
  }
  if (auto addr = find_in_text(sigs::Print)) {
    [[SparkConsole shared]
        info:[NSString
                 stringWithFormat:@"[Spark] Pattern matched Print @ 0x%llx",
                                  (unsigned long long)(*addr -
                                                       self.aslrSlide)]];
  }

  NSUInteger matched = 0;
  if (off.task_defer_addr.has_value())
    matched++;
  if (find_in_text(sigs::lua_newthread).has_value())
    matched++;
  if (find_in_text(sigs::lua_setfield).has_value())
    matched++;
  if (find_in_text(sigs::lua_setreadonly).has_value())
    matched++;
  if (find_in_text(sigs::luaL_sandboxthread).has_value())
    matched++;

  [[SparkConsole shared]
      info:[NSString stringWithFormat:@"[Spark] ARM64 pattern scan complete: "
                                      @"%lu/5 core Luau sigs matched",
                                      (unsigned long)matched]];
}

- (void)initializeBridge {
  [self scanPatternsOnMainImage];
  const auto &off = spark::offsets::current();
  if (!off.is_ready_for_execution()) {
    self.state = SparkBridgeStateOffsetsUnset;
    self.statusText = @"Offsets Unset";
    [[SparkConsole shared]
        warn:@"[Spark] TargetOffsets not populated for iOS VM execution "
             @"(SparkOffsets.h). Struct offsets (0.751) loaded; populate iOS "
             @"Mach-O TaskScheduler/luau_load/task_defer addresses."];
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
        [[SparkConsole shared]
            error:@"[Spark] TaskScheduler pointer resolved to null."];
      });
      return;
    }

    uintptr_t job = [self findWaitingHybridScriptsJob:scheduler];
    if (!job) {
      dispatch_async(dispatch_get_main_queue(), ^{
        self.state = SparkBridgeStateError;
        self.statusText = @"Job Not Found";
        [[SparkConsole shared]
            error:
                @"[Spark] WaitingHybridScriptsJob not found in TaskScheduler."];
      });
      return;
    }

    dispatch_async(dispatch_get_main_queue(), ^{
      self.state = SparkBridgeStateReady;
      self.statusText = @"Ready";
      [[SparkConsole shared]
          info:@"[Spark] LuauBridge attached to WaitingHybridScriptsJob. sUNC "
               @"environment initialized."];
      [self runAutoexec];
    });
  });
}

namespace {
bool is_valid_ptr(uintptr_t p) {
  uintptr_t untagged = p & 0x00FFFFFFFFFFFFFFULL;
  return untagged >= 0x100000000ULL && (untagged & 0x3) == 0;
}

uintptr_t decode_lua_state(uintptr_t scriptContext, uintptr_t offset) {
  uintptr_t ptrAddr = scriptContext + offset;
  uint64_t raw = *reinterpret_cast<const uint64_t *>(ptrAddr);
  if (raw == 0) return 0;
  uint32_t key = static_cast<uint32_t>(ptrAddr);
  uint32_t lo = static_cast<uint32_t>(raw & 0xFFFFFFFFULL) ^ key;
  uint32_t hi = static_cast<uint32_t>(raw >> 32) ^ key;
  uintptr_t decoded = (static_cast<uintptr_t>(hi) << 32) | lo;
  return is_valid_ptr(decoded) ? decoded : 0;
}
} // namespace

- (SparkExecutionResult *)executeScript:(NSString *)source
                              chunkName:(NSString *)chunkName {
  SparkExecutionResult *res = [SparkExecutionResult new];
  if (!source || source.length == 0) {
    res.success = NO;
    res.diagnostic = @"Empty script";
    return res;
  }

  const auto &off = spark::offsets::current();
  if (!off.is_ready_for_execution() || !off.task_scheduler_ptr.has_value()) {
    res.success = NO;
    res.diagnostic = @"iOS VM offsets unset in SparkOffsets.h";
    [[SparkConsole shared]
        error:[NSString stringWithFormat:@"[Spark] Cannot execute '%@': %@",
                                         chunkName ?: @"main", res.diagnostic]];
    return res;
  }

  uintptr_t scheduler =
      *reinterpret_cast<uintptr_t *>(self.aslrSlide + *off.task_scheduler_ptr);
  if (!scheduler) {
    res.success = NO;
    res.diagnostic = @"TaskScheduler is null";
    return res;
  }

  uintptr_t jobStart = *reinterpret_cast<uintptr_t *>(scheduler + off.scheduler_job_start);
  uintptr_t jobEnd = *reinterpret_cast<uintptr_t *>(scheduler + off.scheduler_job_end);
  if (!jobStart || jobEnd <= jobStart) {
    res.success = NO;
    res.diagnostic = @"TaskScheduler jobs empty";
    return res;
  }

  uintptr_t decodedState = 0;
  NSUInteger whjsCount = 0;
  for (uintptr_t it = jobStart; it < jobEnd; it += 16) {
    uintptr_t job = *reinterpret_cast<uintptr_t *>(it);
    if (!job) continue;
    const std::string *name = reinterpret_cast<const std::string *>(job + off.scheduler_job_name);
    if (!name || name->find("WaitingHybridScriptsJob") == std::string::npos) continue;
    whjsCount++;

    uintptr_t sc = *reinterpret_cast<uintptr_t *>(job + *off.job_script_context_offset);
    if (!sc) continue;

    for (uintptr_t idx = 0; idx < 6; ++idx) {
      uintptr_t cand = decode_lua_state(sc, *off.script_context_lua_state_offset + idx * 0x320);
      if (cand) {
        decodedState = cand;
        break;
      }
    }
    if (decodedState) break;
  }

  if (whjsCount == 0) {
    res.success = NO;
    res.diagnostic = @"WaitingHybridScriptsJob not found";
    return res;
  }

  void *globalState = reinterpret_cast<void *>(decodedState);
  if (!globalState) {
    res.success = NO;
    res.diagnostic = [NSString stringWithFormat:@"Global lua_State null (jobs=%lu)", (unsigned long)whjsCount];
    return res;
  }

  using NewThreadFn = void *(*)(void *L);
  using SandboxThreadFn = void (*)(void *L);
  using SetTopFn = void (*)(void *L, int idx);
  using LuauLoadFn = int (*)(void *L, const char *chunkname, const char *data,
                             size_t size, int env);
  using TaskDeferFn = int (*)(void *L);

  auto luaNewThread =
      reinterpret_cast<NewThreadFn>(self.aslrSlide + *off.lua_newthread_addr);
  auto luaSandboxThread = reinterpret_cast<SandboxThreadFn>(
      self.aslrSlide + *off.lua_sandboxthread_addr);
  auto luaSetTop =
      reinterpret_cast<SetTopFn>(self.aslrSlide + *off.lua_settop_addr);
  auto luauLoad =
      reinterpret_cast<LuauLoadFn>(self.aslrSlide + *off.luau_load_addr);
  auto taskDefer =
      reinterpret_cast<TaskDeferFn>(self.aslrSlide + *off.task_defer_addr);

  void *thread = luaNewThread(globalState);
  if (!thread) {
    res.success = NO;
    res.diagnostic = @"lua_newthread returned null";
    return res;
  }

  luaSandboxThread(thread);

  // Elevate capabilities on L->userdata (ExtraSpace* at L + 0x10)
  uintptr_t extraSpace = *reinterpret_cast<uintptr_t *>(
      reinterpret_cast<uintptr_t>(thread) + 0x10);
  if (extraSpace && off.extraspace_capabilities_offset.has_value()) {
    *reinterpret_cast<uint64_t *>(extraSpace +
                                  *off.extraspace_capabilities_offset) =
        0xFFFFFFFFFFFFFFFFULL;
  }

  spark::env::register_spark_env(thread, self.aslrSlide);

  Luau::CompileOptions opts;
  opts.optimizationLevel = 1;
  opts.debugLevel = 1;
  std::string src = [source UTF8String];
  std::string bytecode = Luau::compile(src, opts);

  std::string name = chunkName ? [chunkName UTF8String] : "=Spark";
  int loadStatus =
      luauLoad(thread, name.c_str(), bytecode.data(), bytecode.size(), 0);
  if (loadStatus != 0) {
    luaSetTop(globalState, -2);
    res.success = NO;
    res.diagnostic =
        [NSString stringWithFormat:@"luau_load failed (%d)", loadStatus];
    [[SparkConsole shared]
        error:[NSString stringWithFormat:@"[Spark] %@", res.diagnostic]];
    return res;
  }

  taskDefer(thread);
  luaSetTop(globalState, -2);

  [[SparkConsole shared]
      info:[NSString stringWithFormat:@"[Spark] Executed '%@' (%lu bytes)",
                                      chunkName ?: @"main",
                                      (unsigned long)source.length]];
  res.success = YES;
  res.diagnostic = @"Executed";
  return res;
}

- (void)runAutoexec {
  NSArray<NSString *> *paths = [[SparkFS shared] autoexecFilePaths];
  for (NSString *path in paths) {
    NSString *code = [NSString stringWithContentsOfFile:path
                                               encoding:NSUTF8StringEncoding
                                                  error:nil];
    if (code.length) {
      [self executeScript:code chunkName:[path lastPathComponent]];
    }
  }
}

@end

@implementation SparkExecutionResult
@end
