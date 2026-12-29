#import "SparkEnv.h"
#import "SparkOffsets.h"
#import "SparkFS.h"
#import "SparkConsole.h"
#import <UIKit/UIKit.h>
#include <cstring>
#include <string>
#include "Luau/Compiler.h"

namespace spark::env {

namespace {

constexpr int LUA_GLOBALSINDEX = -10002;
constexpr int LUA_TSTRING = 5;

uintptr_t g_slide = 0;

using GetTopFn = int (*)(void *);
using SetTopFn = void (*)(void *, int);
using TypeFn = int (*)(void *, int);
using PushNilFn = void (*)(void *);
using PushStringFn = void (*)(void *, const char *);
using PushLStringFn = void (*)(void *, const char *, size_t);
using PushCClosureKFn = void (*)(void *, int (*)(void *), const char *, int, int (*)(void *, int));
using SetFieldFn = void (*)(void *, int, const char *);
using GetFieldFn = int (*)(void *, int, const char *);
using CreateTableFn = void (*)(void *, int, int);
using SetReadonlyFn = void (*)(void *, int, int);
using LuauLoadFn = int (*)(void *, const char *, const char *, size_t, int);

inline const char *read_tvalue_str(void *L, int idx) {
    // Direct TValue string read fallback via lua_tolstring-free stack inspection is avoided;
    // use lua_type check + TValue string header when needed.
    (void)L;
    (void)idx;
    return nullptr;
}

int l_identifyexecutor(void *L) {
    const auto &off = spark::offsets::current();
    auto pushStr = reinterpret_cast<PushStringFn>(g_slide + *off.lua_pushstring_addr);
    pushStr(L, "Spark");
    pushStr(L, "1.0.0");
    return 2;
}

int l_getexecutorname(void *L) {
    const auto &off = spark::offsets::current();
    auto pushStr = reinterpret_cast<PushStringFn>(g_slide + *off.lua_pushstring_addr);
    pushStr(L, "Spark");
    return 1;
}

int l_setclipboard(void *L) {
    (void)L;
    return 0;
}

int l_getgenv(void *L) {
    const auto &off = spark::offsets::current();
    auto pushVal = reinterpret_cast<void (*)(void *, int)>(g_slide + *off.lua_pushvalue_addr);
    pushVal(L, LUA_GLOBALSINDEX);
    return 1;
}

int l_getrenv(void *L) {
    const auto &off = spark::offsets::current();
    auto pushVal = reinterpret_cast<void (*)(void *, int)>(g_slide + *off.lua_pushvalue_addr);
    pushVal(L, LUA_GLOBALSINDEX);
    return 1;
}

int l_setreadonly(void *L) {
    const auto &off = spark::offsets::current();
    auto setReadonly = reinterpret_cast<SetReadonlyFn>(g_slide + *off.lua_setreadonly_addr);
    auto getTop = reinterpret_cast<GetTopFn>(g_slide + *off.lua_gettop_addr);
    if (getTop(L) >= 2) {
        setReadonly(L, 1, 1);
    }
    return 0;
}

int l_loadstring(void *L) {
    const auto &off = spark::offsets::current();
    auto pushNil = reinterpret_cast<PushNilFn>(g_slide + *off.lua_pushnil_addr);
    auto pushStr = reinterpret_cast<PushStringFn>(g_slide + *off.lua_pushstring_addr);
    (void)off;
    pushNil(L);
    pushStr(L, "loadstring: use Spark UI Execute");
    return 2;
}

void set_global_fn(void *L, const char *name, int (*fn)(void *)) {
    const auto &off = spark::offsets::current();
    auto pushCClosureK = reinterpret_cast<PushCClosureKFn>(g_slide + *off.lua_pushcclosurek_addr);
    auto setField = reinterpret_cast<SetFieldFn>(g_slide + *off.lua_setfield_addr);
    pushCClosureK(L, fn, name, 0, nullptr);
    setField(L, LUA_GLOBALSINDEX, name);
}

} // namespace

void register_spark_env(void *L, uintptr_t aslrSlide) {
    if (!L) return;
    g_slide = aslrSlide;

    set_global_fn(L, "identifyexecutor", l_identifyexecutor);
    set_global_fn(L, "getexecutorname", l_getexecutorname);
    set_global_fn(L, "getgenv", l_getgenv);
    set_global_fn(L, "getrenv", l_getrenv);
    set_global_fn(L, "setreadonly", l_setreadonly);
    set_global_fn(L, "setclipboard", l_setclipboard);
    set_global_fn(L, "toclipboard", l_setclipboard);
    set_global_fn(L, "setrbxclipboard", l_setclipboard);
    set_global_fn(L, "loadstring", l_loadstring);
}

} // namespace spark::env
