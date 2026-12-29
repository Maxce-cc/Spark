#pragma once

#include <cstddef>
#include <cstdint>
#include <cstring>
#include <optional>
#include <mach-o/dyld.h>
#include <mach-o/getsect.h>

namespace spark::patterns {

struct Sig {
    const char *bytes;
    const char *mask;
    std::size_t size;
};

inline uint32_t find_roblox_image_index() {
    uint32_t count = _dyld_image_count();
    for (uint32_t i = 0; i < count; ++i) {
        const char *name = _dyld_get_image_name(i);
        if (!name) continue;
        std::size_t len = std::strlen(name);
        if (len >= 10 && std::strcmp(name + len - 10, "/RobloxLib") == 0) {
            return i;
        }
    }
    return 0;
}

// ARM64 Mach-O __TEXT,__text scanner (targets RobloxLib.framework/RobloxLib)
inline std::optional<uintptr_t> find_in_text(const Sig& s) {
    const struct mach_header_64 *hdr = reinterpret_cast<const struct mach_header_64 *>(_dyld_get_image_header(find_roblox_image_index()));
    if (!hdr) return std::nullopt;

    unsigned long text_size = 0;
    const uint8_t *text = getsectiondata(hdr, "__TEXT", "__text", &text_size);
    if (!text || text_size < s.size) return std::nullopt;

    const unsigned long limit = text_size - s.size;
    for (unsigned long i = 0; i <= limit; i += 4) { // ARM64 instructions are 4-byte aligned
        bool matched = true;
        for (std::size_t j = 0; j < s.size; ++j) {
            if (s.mask[j] == 'x' && text[i + j] != static_cast<uint8_t>(s.bytes[j])) {
                matched = false;
                break;
            }
        }
        if (matched) {
            return reinterpret_cast<uintptr_t>(text + i);
        }
    }
    return std::nullopt;
}

// Key signatures for LuauBridge & sUNC bindings (0.751.0.7511605 arm64)
namespace sigs {
    inline constexpr Sig TaskDefer = {
        "\xff\x03\x04\xd1\xf8\x5f\x0c\xa9\xf6\x57\x0d\xa9\xf4\x4f\x0e\xa9\xfd\x7b\x0f\xa9\xfd\xc3\x03\x91\xf3\x03\x00\xaa\x48\xcc\x02\xd0\x08\xe1\x51\x39",
        "xxxxxxxxxxxxxxxxxxxxxxxxxxxx????x??x", 36
    };
    inline constexpr Sig TaskSpawn = {
        "\xff\x43\x02\xd1\xf4\x4f\x07\xa9\xfd\x7b\x08\xa9\xfd\x03\x02\x91\xf3\x03\x00\xaa\x48\xcc\x02\xd0\x08\xe1\x51\x39\x08\x01\x00\x37",
        "xxxxxxxxxxxxxxxxxxxx????x??x???x", 32
    };
    inline constexpr Sig TaskSchedulerConstructor = {
        "\xff\x43\x04\xd1\xfa\x67\x0c\xa9\xf8\x5f\x0d\xa9\xf6\x57\x0e\xa9\xf4\x4f\x0f\xa9\xfd\x7b\x10\xa9\xfd\x03\x04\x91\xf3\x03\x00\xaa\xc8\xef\x01\xd0\x08\x29\x44\xf9\x08\x01\x40\xf9\xa8\x83\x1b\xf8\x1f\x00\x00\xf9",
        "xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx????x??xxxxxxxxxxxxx", 52
    };
    inline constexpr Sig GetScriptContextFromLuaState = {
        "\xfd\x7b\xbf\xa9\xfd\x03\x00\x91\x8e\x3a\xd8\x97\x08\x0c\x40\xf9\x00\x0d\x40\xf9\xfd\x7b\xc1\xa8",
        "xxxxxxxx????xxxxxxxxxxxx", 24
    };
    inline constexpr Sig GetIdentityContext = {
        "\xf4\x4f\xbe\xa9\xfd\x7b\x01\xa9\xfd\x43\x00\x91\xf3\x03\x00\xaa\x40\x7d\x06\x94\x08\x00\x00\x90\x08\x11\x25\x91\x08\x18\x00\xf9",
        "xxxxxxxxxxxxxxxx????????x??xxxxx", 32
    };
    inline constexpr Sig Print = {
        "\xff\x43\x02\xd1\xf4\x4f\x07\xa9\xfd\x7b\x08\xa9\xfd\x03\x02\x91\xe9\x03\x01\xaa",
        "xxxxxxxxxxxxxxxxxxxx", 20
    };
    inline constexpr Sig lua_pushcclosurek = {
        "\xf8\x5f\xbc\xa9\xf6\x57\x01\xa9\xf4\x4f\x02\xa9\xfd\x7b\x03\xa9\xfd\xc3\x00\x91\xf6\x03\x04\xaa\xf4\x03\x03\xaa\xf5\x03\x02\xa9",
        "xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx?", 32
    };
    inline constexpr Sig lua_setfield = {
        "\xff\x03\x01\xd1\xf6\x57\x01\xa9\xf4\x4f\x02\xa9\xfd\x7b\x03\xa9\xfd\xc3\x00\x91\xf4\x03\x02\xaa\xf3\x03\x00\xaa\x3f\x04\x00\x71",
        "xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx", 32
    };
    inline constexpr Sig lua_setreadonly = {
        "\xf4\x4f\xbe\xa9\xfd\x7b\x01\xa9\xfd\x43\x00\x91\xf4\x03\x02\xaa\xf3\x03\x00\xaa\x3f\x04\x00\x71\x4b\x01\x00\x54",
        "xxxxxxxxxxxxxxxxxxxxxxxx???x", 28
    };
    inline constexpr Sig lua_newthread = {
        "\xf4\x4f\xbe\xa9\xfd\x7b\x01\xa9\xfd\x43\x00\x91\xf3\x03\x00\xaa\x08\x10\x40\xf9\x08\x25\x40\xa9",
        "xxxxxxxxxxxxxxxxxxxxxxxx", 24
    };
    inline constexpr Sig luaL_sandboxthread = {
        "\xf4\x4f\xbe\xa9\xfd\x7b\x01\xa9\xfd\x43\x00\x91\xf3\x03\x00\xaa\x01\x00\x80\x52\x02\x00\x80\x52\xad\xac\xff\x97\xe0\x03\x13\xaa",
        "xxxxxxxxxxxxxxxxxxxxxxxx????xxxx", 32
    };
    inline constexpr Sig loadsafe = {
        "\xff\x03\x06\xd1\xfa\x67\x13\xa9\xf8\x5f\x14\xa9\xf6\x57\x15\xa9\xf4\x4f\x16\xa9\xfd\x7b\x17\xa9\xfd\xc3\x05\x91\xf8\x03\x05\xaa",
        "xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx", 32
    };
    inline constexpr Sig lua_pcall = {
        "\xff\x03\x01\xd1\xf6\x57\x01\xa9\xf4\x4f\x02\xa9\xfd\x7b\x03\xa9\xfd\xc3\x00\x91\xf6\x03\x03\xaa\xf4\x03\x02\xaa\xf5\x03\x01\xaa\xf3\x03\x00\xaa\x28\x04\x00\x11",
        "xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx", 40
    };
    inline constexpr Sig lua_gettop = {
        "\x08\x0c\x40\xf9\x09\x18\x40\xf9\x08\x01\x09\xcb\x00\xfd\x44\xd3",
        "xxxxxxxxxxxxxxxx", 16
    };
    inline constexpr Sig lua_settop = {
        "\xf4\x4f\xbe\xa9\xfd\x7b\x01\xa9\xfd\x43\x00\x91\xf4\x03\x01\xaa\xf3\x03\x00\xaa\x08\x0c\x40\xf9\xa1\x02\xf8\x37",
        "xxxxxxxxxxxxxxxxxxxxxxxx???x", 28
    };
}

} // namespace spark::patterns
