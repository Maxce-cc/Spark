#pragma once

#include <cstddef>
#include <cstdint>

namespace spark::luau {

#ifndef LUA_EXTRA_SIZE
#define LUA_EXTRA_SIZE 1
#endif

#define SPARK_COMMON_HEADER \
    uint8_t tt;             \
    uint8_t memcat;         \
    uint8_t marked

#pragma pack(push, 1)

struct GCheader {
    SPARK_COMMON_HEADER;
};
static_assert(sizeof(GCheader) == 3, "sizeof(GCheader) == 3");

struct GCObject {
    GCheader gch;
};
static_assert(sizeof(GCObject) == 3, "sizeof(GCObject) == 3");

struct LuaTable {
    SPARK_COMMON_HEADER; // 0x0
    uint8_t safeenv;     // 0x3
    uint8_t lsizenode;   // 0x4
    char gap_0[0x1];     // 0x5
    uint8_t readonly;    // 0x6
};
static_assert(sizeof(LuaTable) == 7, "sizeof(LuaTable) == 7");

struct TValue {
    uint64_t value;              // 0x0
    int extra[LUA_EXTRA_SIZE];   // 0x8
    int tt;                      // 0xC
};
static_assert(sizeof(TValue) == 16, "sizeof(TValue) == 16");

struct lua_Callbacks {
    char gap_0[0x10];
    void (*preresume)(void *L);
    void (*postresume)(void *L);
    void (*interrupt)(void *L, int gc);
    char gap_1[0x8];
    void (*debuginterrupt)(void *L, void *ar);
    char gap_2[0x18];
    void (*userfinalizer)(void *L, void *co);
    void (*debugprotectederror)(void *L);
};
static_assert(sizeof(lua_Callbacks) == 96, "sizeof(lua_Callbacks) == 96");

struct lua_State {
    SPARK_COMMON_HEADER;   // 0x0
    uint8_t status;        // 0x3
    uint8_t activememcat;  // 0x4
    char gap_0[0x1];       // 0x5
    bool isactive;         // 0x6
    char gap_1[0x11];      // 0x7
    TValue *top;           // 0x18
    void *global;          // 0x20
    char gap_2[0x8];       // 0x28
    TValue *base;          // 0x30
    char gap_3[0x20];      // 0x38
    unsigned short nCcalls;    // 0x58
    unsigned short baseCcalls; // 0x5A
};
static_assert(sizeof(lua_State) == 92, "sizeof(lua_State) == 92");

#pragma pack(pop)

} // namespace spark::luau
