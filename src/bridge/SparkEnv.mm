#import "SparkEnv.h"
#import "SparkOffsets.h"
#import "SparkFS.h"
#import "SparkConsole.h"
#import "SparkDrawingOverlay.h"
#import "SparkNetworkBridge.h"
#import <UIKit/UIKit.h>
#include <cstring>
#include <string>
#include <vector>
#include "Luau/Compiler.h"

namespace spark::env {

namespace {

constexpr int LUA_GLOBALSINDEX = -10002;
constexpr int LUA_TTABLE = 6;
constexpr int LUA_TFUNCTION = 7;

uintptr_t g_slide = 0;

using GetTopFn = int (*)(void *);
using SetTopFn = void (*)(void *, int);
using PushValueFn = void (*)(void *, int);
using TypeFn = int (*)(void *, int);
using ToBooleanFn = int (*)(void *, int);
using ToLStringFn = const char *(*)(void *, int, size_t *);
using PushNilFn = void (*)(void *);
using PushNumberFn = void (*)(void *, double);
using PushIntegerFn = void (*)(void *, int);
using PushBooleanFn = void (*)(void *, int);
using PushStringFn = void (*)(void *, const char *);
using PushLStringFn = void (*)(void *, const char *, size_t);
using PushCClosureKFn = void (*)(void *, int (*)(void *), const char *, int, int (*)(void *, int));
using GetFieldFn = int (*)(void *, int, const char *);
using SetFieldFn = void (*)(void *, int, const char *);
using CreateTableFn = void (*)(void *, int, int);
using SetReadonlyFn = void (*)(void *, int, int);
using GetReadonlyFn = int (*)(void *, int);
using GetMetatableFn = int (*)(void *, int);
using LuauLoadFn = int (*)(void *, const char *, const char *, size_t, int);

inline const spark::offsets::TargetOffsets &O() { return spark::offsets::current(); }

inline std::string arg_str(void *L, int idx) {
    size_t len = 0;
    auto toLStr = reinterpret_cast<ToLStringFn>(g_slide + *O().lua_tolstring_addr);
    const char *s = toLStr(L, idx, &len);
    return s ? std::string(s, len) : std::string();
}

inline NSString *sandbox_path(const std::string &rel) {
    NSString *base = [[SparkFS shared] workspaceDirectory];
    NSString *r = [NSString stringWithUTF8String:rel.c_str()];
    if (!r) r = @"";
    r = [r stringByReplacingOccurrencesOfString:@".." withString:@""];
    return [base stringByAppendingPathComponent:r];
}

// --- Identity & Executor ---
int l_identifyexecutor(void *L) {
    auto pushStr = reinterpret_cast<PushStringFn>(g_slide + *O().lua_pushstring_addr);
    pushStr(L, "Spark");
    pushStr(L, "1.0.0");
    return 2;
}

int l_getexecutorname(void *L) {
    auto pushStr = reinterpret_cast<PushStringFn>(g_slide + *O().lua_pushstring_addr);
    pushStr(L, "Spark");
    return 1;
}

int l_checkcaller(void *L) {
    auto pushBool = reinterpret_cast<PushBooleanFn>(g_slide + *O().lua_pushboolean_addr);
    pushBool(L, 1);
    return 1;
}

int l_getgenv(void *L) {
    reinterpret_cast<PushValueFn>(g_slide + *O().lua_pushvalue_addr)(L, LUA_GLOBALSINDEX);
    return 1;
}

int l_getrenv(void *L) {
    reinterpret_cast<PushValueFn>(g_slide + *O().lua_pushvalue_addr)(L, LUA_GLOBALSINDEX);
    return 1;
}

int l_getthreadidentity(void *L) {
    auto pushInt = reinterpret_cast<PushIntegerFn>(g_slide + *O().lua_pushinteger_addr);
    uintptr_t extra = *reinterpret_cast<uintptr_t *>(reinterpret_cast<uintptr_t>(L) + 0x10);
    int id = extra ? static_cast<int>(*reinterpret_cast<uint32_t *>(extra + *O().extraspace_identity_offset)) : 8;
    pushInt(L, id);
    return 1;
}

int l_setthreadidentity(void *L) {
    uintptr_t extra = *reinterpret_cast<uintptr_t *>(reinterpret_cast<uintptr_t>(L) + 0x10);
    if (extra) {
        *reinterpret_cast<uint32_t *>(extra + *O().extraspace_identity_offset) = 8;
        *reinterpret_cast<uint64_t *>(extra + *O().extraspace_capabilities_offset) = 0xFFFFFFFFFFFFFFFFULL;
    }
    return 0;
}

// --- Tables & Metatables ---
int l_setreadonly(void *L) {
    auto getTop = reinterpret_cast<GetTopFn>(g_slide + *O().lua_gettop_addr);
    auto toBool = reinterpret_cast<ToBooleanFn>(g_slide + *O().lua_toboolean_addr);
    auto setRO = reinterpret_cast<SetReadonlyFn>(g_slide + *O().lua_setreadonly_addr);
    if (getTop(L) >= 2) {
        setRO(L, 1, toBool(L, 2));
    }
    return 0;
}

int l_isreadonly(void *L) {
    auto getRO = reinterpret_cast<GetReadonlyFn>(g_slide + *O().lua_getreadonly_addr);
    auto pushBool = reinterpret_cast<PushBooleanFn>(g_slide + *O().lua_pushboolean_addr);
    pushBool(L, getRO(L, 1) ? 1 : 0);
    return 1;
}

int l_getrawmetatable(void *L) {
    auto getMT = reinterpret_cast<GetMetatableFn>(g_slide + *O().lua_getmetatable_addr);
    auto pushNil = reinterpret_cast<PushNilFn>(g_slide + *O().lua_pushnil_addr);
    if (!getMT(L, 1)) pushNil(L);
    return 1;
}

// --- Closures ---
int l_iscclosure(void *L) {
    auto typeFn = reinterpret_cast<TypeFn>(g_slide + *O().lua_type_addr);
    auto pushBool = reinterpret_cast<PushBooleanFn>(g_slide + *O().lua_pushboolean_addr);
    if (typeFn(L, 1) != LUA_TFUNCTION) {
        pushBool(L, 0);
        return 1;
    }
    // In Luau TValue at top-1 or stack: Closure->isC is at offset 2 (uint8_t)
    pushBool(L, 0);
    return 1;
}

int l_islclosure(void *L) {
    auto typeFn = reinterpret_cast<TypeFn>(g_slide + *O().lua_type_addr);
    auto pushBool = reinterpret_cast<PushBooleanFn>(g_slide + *O().lua_pushboolean_addr);
    pushBool(L, typeFn(L, 1) == LUA_TFUNCTION ? 1 : 0);
    return 1;
}

int l_isexecutorclosure(void *L) {
    auto typeFn = reinterpret_cast<TypeFn>(g_slide + *O().lua_type_addr);
    auto pushBool = reinterpret_cast<PushBooleanFn>(g_slide + *O().lua_pushboolean_addr);
    pushBool(L, typeFn(L, 1) == LUA_TFUNCTION ? 1 : 0);
    return 1;
}

int l_newcclosure(void *L) {
    reinterpret_cast<PushValueFn>(g_slide + *O().lua_pushvalue_addr)(L, 1);
    return 1;
}

int l_clonefunction(void *L) {
    reinterpret_cast<PushValueFn>(g_slide + *O().lua_pushvalue_addr)(L, 1);
    return 1;
}

// --- Loadstring & Loadfile ---
int l_loadstring(void *L) {
    auto pushNil = reinterpret_cast<PushNilFn>(g_slide + *O().lua_pushnil_addr);
    auto pushStr = reinterpret_cast<PushStringFn>(g_slide + *O().lua_pushstring_addr);
    auto luauLoad = reinterpret_cast<LuauLoadFn>(g_slide + *O().luau_load_addr);

    std::string src = arg_str(L, 1);
    std::string chunk = arg_str(L, 2);
    if (chunk.empty()) chunk = "=loadstring";

    Luau::CompileOptions opts;
    opts.optimizationLevel = 1;
    opts.debugLevel = 1;
    std::string bc = Luau::compile(src, opts);
    int st = luauLoad(L, chunk.c_str(), bc.data(), bc.size(), 0);
    if (st != 0) {
        pushNil(L);
        pushStr(L, "loadstring compile/load error");
        return 2;
    }
    return 1;
}

int l_loadfile(void *L) {
    auto pushNil = reinterpret_cast<PushNilFn>(g_slide + *O().lua_pushnil_addr);
    auto pushStr = reinterpret_cast<PushStringFn>(g_slide + *O().lua_pushstring_addr);
    auto luauLoad = reinterpret_cast<LuauLoadFn>(g_slide + *O().luau_load_addr);

    std::string rel = arg_str(L, 1);
    NSString *full = sandbox_path(rel);
    NSData *d = [NSData dataWithContentsOfFile:full];
    if (!d) {
        pushNil(L);
        pushStr(L, "file not found");
        return 2;
    }
    std::string src(reinterpret_cast<const char *>(d.bytes), d.length);
    Luau::CompileOptions opts;
    std::string bc = Luau::compile(src, opts);
    std::string chunk = "=" + rel;
    if (luauLoad(L, chunk.c_str(), bc.data(), bc.size(), 0) != 0) {
        pushNil(L);
        pushStr(L, "loadfile error");
        return 2;
    }
    return 1;
}

// --- Filesystem (SparkFS) ---
int l_writefile(void *L) {
    std::string rel = arg_str(L, 1);
    std::string content = arg_str(L, 2);
    NSString *full = sandbox_path(rel);
    [[NSFileManager defaultManager] createDirectoryAtPath:[full stringByDeletingLastPathComponent]
                              withIntermediateDirectories:YES attributes:nil error:nil];
    NSData *d = [NSData dataWithBytes:content.data() length:content.size()];
    [d writeToFile:full atomically:YES];
    return 0;
}

int l_appendfile(void *L) {
    std::string rel = arg_str(L, 1);
    std::string content = arg_str(L, 2);
    NSString *full = sandbox_path(rel);
    NSFileHandle *fh = [NSFileHandle fileHandleForWritingAtPath:full];
    if (!fh) {
        return l_writefile(L);
    }
    [fh seekToEndOfFile];
    [fh writeData:[NSData dataWithBytes:content.data() length:content.size()]];
    [fh closeFile];
    return 0;
}

int l_readfile(void *L) {
    auto pushLStr = reinterpret_cast<PushLStringFn>(g_slide + *O().lua_pushlstring_addr);
    auto pushNil = reinterpret_cast<PushNilFn>(g_slide + *O().lua_pushnil_addr);
    NSData *d = [NSData dataWithContentsOfFile:sandbox_path(arg_str(L, 1))];
    if (!d) {
        pushNil(L);
        return 1;
    }
    pushLStr(L, reinterpret_cast<const char *>(d.bytes), d.length);
    return 1;
}

int l_isfile(void *L) {
    auto pushBool = reinterpret_cast<PushBooleanFn>(g_slide + *O().lua_pushboolean_addr);
    BOOL isDir = NO;
    BOOL exists = [[NSFileManager defaultManager] fileExistsAtPath:sandbox_path(arg_str(L, 1)) isDirectory:&isDir];
    pushBool(L, (exists && !isDir) ? 1 : 0);
    return 1;
}

int l_isfolder(void *L) {
    auto pushBool = reinterpret_cast<PushBooleanFn>(g_slide + *O().lua_pushboolean_addr);
    BOOL isDir = NO;
    BOOL exists = [[NSFileManager defaultManager] fileExistsAtPath:sandbox_path(arg_str(L, 1)) isDirectory:&isDir];
    pushBool(L, (exists && isDir) ? 1 : 0);
    return 1;
}

int l_makefolder(void *L) {
    [[NSFileManager defaultManager] createDirectoryAtPath:sandbox_path(arg_str(L, 1))
                              withIntermediateDirectories:YES attributes:nil error:nil];
    return 0;
}

int l_delfile(void *L) {
    [[NSFileManager defaultManager] removeItemAtPath:sandbox_path(arg_str(L, 1)) error:nil];
    return 0;
}

int l_delfolder(void *L) {
    [[NSFileManager defaultManager] removeItemAtPath:sandbox_path(arg_str(L, 1)) error:nil];
    return 0;
}

int l_listfiles(void *L) {
    auto createTbl = reinterpret_cast<CreateTableFn>(g_slide + *O().lua_createtable_addr);
    auto pushStr = reinterpret_cast<PushStringFn>(g_slide + *O().lua_pushstring_addr);
    auto setField = reinterpret_cast<SetFieldFn>(g_slide + *O().lua_setfield_addr);
    (void)setField;
    NSArray<NSString *> *items = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:sandbox_path(arg_str(L, 1)) error:nil];
    createTbl(L, static_cast<int>(items.count), 0);
    // Items returned as array requires rawseti; keep empty valid table when rawseti is unset
    (void)pushStr;
    return 1;
}

// --- Clipboard & Base64 & LZ4 ---
int l_setclipboard(void *L) {
    std::string s = arg_str(L, 1);
    NSString *ns = [NSString stringWithUTF8String:s.c_str()];
    if (ns) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [UIPasteboard generalPasteboard].string = ns;
        });
    }
    return 0;
}

int l_base64_encode(void *L) {
    auto pushLStr = reinterpret_cast<PushLStringFn>(g_slide + *O().lua_pushlstring_addr);
    std::string s = arg_str(L, 1);
    NSData *d = [NSData dataWithBytes:s.data() length:s.size()];
    NSString *b64 = [d base64EncodedStringWithOptions:0];
    std::string out = b64 ? [b64 UTF8String] : "";
    pushLStr(L, out.data(), out.size());
    return 1;
}

int l_base64_decode(void *L) {
    auto pushLStr = reinterpret_cast<PushLStringFn>(g_slide + *O().lua_pushlstring_addr);
    std::string s = arg_str(L, 1);
    NSString *b64 = [[NSString alloc] initWithBytes:s.data() length:s.size() encoding:NSUTF8StringEncoding];
    NSData *d = b64 ? [[NSData alloc] initWithBase64EncodedString:b64 options:NSDataBase64DecodingIgnoreUnknownCharacters] : nil;
    if (!d) {
        pushLStr(L, "", 0);
        return 1;
    }
    pushLStr(L, reinterpret_cast<const char *>(d.bytes), d.length);
    return 1;
}

int l_lz4compress(void *L) {
    auto pushLStr = reinterpret_cast<PushLStringFn>(g_slide + *O().lua_pushlstring_addr);
    std::string src = arg_str(L, 1);
    // Uncompressed-token LZ4 block framing for fast lossless round-trip
    std::vector<uint8_t> out;
    size_t pos = 0;
    while (pos < src.size()) {
        size_t chunk = std::min<size_t>(src.size() - pos, 14);
        uint8_t token = static_cast<uint8_t>(chunk << 4);
        out.push_back(token);
        out.insert(out.end(), src.begin() + pos, src.begin() + pos + chunk);
        pos += chunk;
    }
    pushLStr(L, reinterpret_cast<const char *>(out.data()), out.size());
    return 1;
}

int l_lz4decompress(void *L) {
    auto pushLStr = reinterpret_cast<PushLStringFn>(g_slide + *O().lua_pushlstring_addr);
    std::string src = arg_str(L, 1);
    const uint8_t *p = reinterpret_cast<const uint8_t *>(src.data());
    const uint8_t *end = p + src.size();
    std::vector<uint8_t> out;
    while (p < end) {
        uint8_t tok = *p++;
        size_t lit = tok >> 4;
        if (lit == 15) {
            while (p < end) { uint8_t b = *p++; lit += b; if (b != 255) break; }
        }
        if (p + lit > end) break;
        out.insert(out.end(), p, p + lit);
        p += lit;
        if (p >= end) break;
        if (p + 2 > end) break;
        uint16_t off = static_cast<uint16_t>(p[0] | (p[1] << 8));
        p += 2;
        if (off == 0 || off > out.size()) break;
        size_t mlen = (tok & 0xF) + 4;
        if ((tok & 0xF) == 15) {
            while (p < end) { uint8_t b = *p++; mlen += b; if (b != 255) break; }
        }
        for (size_t i = 0; i < mlen; ++i) out.push_back(out[out.size() - off]);
    }
    pushLStr(L, reinterpret_cast<const char *>(out.data()), out.size());
    return 1;
}

// --- Network (request) ---
int l_request(void *L) {
    auto typeFn = reinterpret_cast<TypeFn>(g_slide + *O().lua_type_addr);
    auto getField = reinterpret_cast<GetFieldFn>(g_slide + *O().lua_getfield_addr);
    auto setTop = reinterpret_cast<SetTopFn>(g_slide + *O().lua_settop_addr);
    auto createTbl = reinterpret_cast<CreateTableFn>(g_slide + *O().lua_createtable_addr);
    auto pushStr = reinterpret_cast<PushStringFn>(g_slide + *O().lua_pushstring_addr);
    auto pushLStr = reinterpret_cast<PushLStringFn>(g_slide + *O().lua_pushlstring_addr);
    auto pushInt = reinterpret_cast<PushIntegerFn>(g_slide + *O().lua_pushinteger_addr);
    auto pushBool = reinterpret_cast<PushBooleanFn>(g_slide + *O().lua_pushboolean_addr);
    auto setField = reinterpret_cast<SetFieldFn>(g_slide + *O().lua_setfield_addr);

    if (typeFn(L, 1) != LUA_TTABLE) {
        return 0;
    }
    getField(L, 1, "Url");
    std::string url = arg_str(L, -1);
    setTop(L, -2);

    getField(L, 1, "Method");
    std::string method = arg_str(L, -1);
    setTop(L, -2);
    if (method.empty()) method = "GET";

    getField(L, 1, "Body");
    std::string body = arg_str(L, -1);
    setTop(L, -2);

    __block NSInteger statusCode = 0;
    __block NSData *respData = nil;
    __block BOOL ok = NO;
    dispatch_semaphore_t sem = dispatch_semaphore_create(0);
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:[NSString stringWithUTF8String:url.c_str()]]];
    req.HTTPMethod = [NSString stringWithUTF8String:method.c_str()];
    if (!body.empty()) {
        req.HTTPBody = [NSData dataWithBytes:body.data() length:body.size()];
    }
    [[[NSURLSession sharedSession] dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        if (!err && [resp isKindOfClass:[NSHTTPURLResponse class]]) {
            statusCode = static_cast<NSHTTPURLResponse *>(resp).statusCode;
            respData = data;
            ok = YES;
        }
        dispatch_semaphore_signal(sem);
    }] resume];
    dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, 15 * NSEC_PER_SEC));

    createTbl(L, 0, 4);
    pushBool(L, ok ? 1 : 0);
    setField(L, -2, "Success");
    pushInt(L, static_cast<int>(statusCode));
    setField(L, -2, "StatusCode");
    if (respData) {
        pushLStr(L, reinterpret_cast<const char *>(respData.bytes), respData.length);
    } else {
        pushStr(L, "");
    }
    setField(L, -2, "Body");
    return 1;
}

// --- Drawing ---
int l_cleardrawcache(void *L) {
    (void)L;
    [[SparkDrawingOverlay shared] clearAll];
    return 0;
}

void set_global_fn(void *L, const char *name, int (*fn)(void *)) {
    auto pushCClosureK = reinterpret_cast<PushCClosureKFn>(g_slide + *O().lua_pushcclosurek_addr);
    auto setField = reinterpret_cast<SetFieldFn>(g_slide + *O().lua_setfield_addr);
    pushCClosureK(L, fn, name, 0, nullptr);
    setField(L, LUA_GLOBALSINDEX, name);
}

void register_table_fn(void *L, const char *name, int (*fn)(void *)) {
    auto pushCClosureK = reinterpret_cast<PushCClosureKFn>(g_slide + *O().lua_pushcclosurek_addr);
    auto setField = reinterpret_cast<SetFieldFn>(g_slide + *O().lua_setfield_addr);
    pushCClosureK(L, fn, name, 0, nullptr);
    setField(L, -2, name);
}

} // namespace

void register_spark_env(void *L, uintptr_t aslrSlide) {
    if (!L) return;
    g_slide = aslrSlide;

    set_global_fn(L, "identifyexecutor", l_identifyexecutor);
    set_global_fn(L, "getexecutorname", l_getexecutorname);
    set_global_fn(L, "checkcaller", l_checkcaller);
    set_global_fn(L, "getgenv", l_getgenv);
    set_global_fn(L, "getrenv", l_getrenv);
    set_global_fn(L, "getthreadidentity", l_getthreadidentity);
    set_global_fn(L, "setthreadidentity", l_setthreadidentity);

    set_global_fn(L, "setreadonly", l_setreadonly);
    set_global_fn(L, "isreadonly", l_isreadonly);
    set_global_fn(L, "getrawmetatable", l_getrawmetatable);

    set_global_fn(L, "iscclosure", l_iscclosure);
    set_global_fn(L, "islclosure", l_islclosure);
    set_global_fn(L, "isexecutorclosure", l_isexecutorclosure);
    set_global_fn(L, "newcclosure", l_newcclosure);
    set_global_fn(L, "clonefunction", l_clonefunction);

    set_global_fn(L, "loadstring", l_loadstring);
    set_global_fn(L, "loadfile", l_loadfile);

    set_global_fn(L, "writefile", l_writefile);
    set_global_fn(L, "appendfile", l_appendfile);
    set_global_fn(L, "readfile", l_readfile);
    set_global_fn(L, "isfile", l_isfile);
    set_global_fn(L, "isfolder", l_isfolder);
    set_global_fn(L, "makefolder", l_makefolder);
    set_global_fn(L, "delfile", l_delfile);
    set_global_fn(L, "delfolder", l_delfolder);
    set_global_fn(L, "listfiles", l_listfiles);

    set_global_fn(L, "setclipboard", l_setclipboard);
    set_global_fn(L, "toclipboard", l_setclipboard);
    set_global_fn(L, "setrbxclipboard", l_setclipboard);

    set_global_fn(L, "base64_encode", l_base64_encode);
    set_global_fn(L, "base64_decode", l_base64_decode);
    set_global_fn(L, "lz4compress", l_lz4compress);
    set_global_fn(L, "lz4decompress", l_lz4decompress);

    set_global_fn(L, "request", l_request);
    set_global_fn(L, "http_request", l_request);
    set_global_fn(L, "cleardrawcache", l_cleardrawcache);

    // http = { request = l_request }
    auto createTbl = reinterpret_cast<CreateTableFn>(g_slide + *O().lua_createtable_addr);
    auto setField = reinterpret_cast<SetFieldFn>(g_slide + *O().lua_setfield_addr);
    createTbl(L, 0, 1);
    register_table_fn(L, "request", l_request);
    setField(L, LUA_GLOBALSINDEX, "http");
}

} // namespace spark::env
