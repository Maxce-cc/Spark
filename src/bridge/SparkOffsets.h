#pragma once

#include <cstdint>
#include <optional>

namespace spark::offsets {

// Reference DataModel / VisualEngine / TaskScheduler offsets (iOS 2.751.1587 RobloxLib arm64).
struct TargetOffsets {
    // --- TaskScheduler ---
    std::optional<uintptr_t> task_scheduler_ptr = 0x68c5820;
    uintptr_t scheduler_job_start = 0xD0;
    uintptr_t scheduler_job_end = 0xD8;
    uintptr_t scheduler_job_name = 0x18;

    // --- VisualEngine & DataModel ---
    // FILL (iOS Mach-O): macOS 0.751.0.7511608 = 0x714E800
    std::optional<uintptr_t> visual_engine_ptr;
    uintptr_t visual_engine_fake_datamodel = 0xB20;
    uintptr_t fake_datamodel_real = 0x1F8;
    uintptr_t visual_engine_viewmatrix = 0x1E0;

    // --- Luau VM / ScriptContext (iOS 2.751.1587 RobloxLib arm64) ---
    std::optional<uintptr_t> job_script_context_offset = 0x1b0;
    std::optional<uintptr_t> script_context_lua_state_offset = 0x278; // EOR-encoded (lo/hi ^ (uint32_t)ptr_addr)
    std::optional<uintptr_t> luau_load_addr = 0x20dfeb8;
    std::optional<uintptr_t> task_defer_addr = 0x24b03bc;
    std::optional<uintptr_t> lua_newthread_addr = 0x20bcb38;
    std::optional<uintptr_t> lua_sandboxthread_addr = 0x2517c98;
    std::optional<uintptr_t> lua_gettop_addr = 0x20bcc44;
    std::optional<uintptr_t> lua_settop_addr = 0x20bcc58;
    std::optional<uintptr_t> lua_pushvalue_addr = 0x20bd028;
    std::optional<uintptr_t> lua_type_addr = 0x20bd108;
    std::optional<uintptr_t> lua_toboolean_addr = 0x20bd774;
    std::optional<uintptr_t> lua_tolstring_addr = 0x20bd7f4;
    std::optional<uintptr_t> lua_pushnil_addr = 0x20be008;
    std::optional<uintptr_t> lua_pushnumber_addr = 0x20be074;
    std::optional<uintptr_t> lua_pushinteger_addr = 0x20be0f8;
    std::optional<uintptr_t> lua_pushboolean_addr = 0x20be178;
    std::optional<uintptr_t> lua_pushlstring_addr = 0x20be28c;
    std::optional<uintptr_t> lua_pushstring_addr = 0x20be358;
    std::optional<uintptr_t> lua_pushcclosurek_addr = 0x20be480;
    std::optional<uintptr_t> lua_getfield_addr = 0x20bec20;
    std::optional<uintptr_t> lua_createtable_addr = 0x20bed24;
    std::optional<uintptr_t> lua_setreadonly_addr = 0x20bedf0;
    std::optional<uintptr_t> lua_getreadonly_addr = 0x20bee6c;
    std::optional<uintptr_t> lua_getmetatable_addr = 0x20bef3c;
    std::optional<uintptr_t> lua_setfield_addr = 0x20bf224;
    std::optional<uintptr_t> extraspace_identity_offset = 0x30;
    std::optional<uintptr_t> extraspace_capabilities_offset = 0x80;

    bool is_ready_for_execution() const {
        return task_scheduler_ptr.has_value()
            && job_script_context_offset.has_value()
            && script_context_lua_state_offset.has_value()
            && luau_load_addr.has_value()
            && task_defer_addr.has_value();
    }
};

// Struct offsets usable by external/native modules (0.751.0.7511608 arm64)
namespace instance {
    inline constexpr uintptr_t ChildrenStart = 0x70;
    inline constexpr uintptr_t ChildrenEnd = 0x8;
    inline constexpr uintptr_t ClassDescriptor = 0x18;
    inline constexpr uintptr_t ClassName = 0x8;
    inline constexpr uintptr_t NameContainer = 0x68;
    inline constexpr uintptr_t Parent = 0x60;
}

namespace datamodel {
    inline constexpr uintptr_t PlaceId = 0x190;
    inline constexpr uintptr_t GameId = 0x188;
    inline constexpr uintptr_t JobId = 0x108;
    inline constexpr uintptr_t Workspace = 0x150;
}

namespace players {
    inline constexpr uintptr_t LocalPlayer = 0x108;
    inline constexpr uintptr_t ModelInstance = 0x288;
    inline constexpr uintptr_t UserId = 0xB8;
}

namespace humanoid {
    inline constexpr uintptr_t Health = 0x174;
    inline constexpr uintptr_t MaxHealth = 0x190;
    inline constexpr uintptr_t WalkSpeed = 0x1B8;
    inline constexpr uintptr_t JumpPower = 0x18C;
    inline constexpr uintptr_t JumpHeight = 0x188;
}

inline TargetOffsets& current() {
    static TargetOffsets instance;
    return instance;
}

} // namespace spark::offsets
