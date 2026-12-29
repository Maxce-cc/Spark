#pragma once

#include <cstdint>
#include <optional>

namespace spark::offsets {

// Reference DataModel / VisualEngine / TaskScheduler offsets (from 0.751.0.7511608 arm64).
// NOTE: Static binary addresses (Pointer, *_addr) below are macOS-specific unless updated for your iOS Roblox.ipa Mach-O.
struct TargetOffsets {
    // --- TaskScheduler ---
    // FILL (iOS Mach-O): macOS 0.751.0.7511608 = 0x7436D08
    std::optional<uintptr_t> task_scheduler_ptr;
    uintptr_t scheduler_job_start = 0xD0;
    uintptr_t scheduler_job_end = 0xD8;
    uintptr_t scheduler_job_name = 0x18;

    // --- VisualEngine & DataModel ---
    // FILL (iOS Mach-O): macOS 0.751.0.7511608 = 0x714E800
    std::optional<uintptr_t> visual_engine_ptr;
    uintptr_t visual_engine_fake_datamodel = 0xB20;
    uintptr_t fake_datamodel_real = 0x1F8;
    uintptr_t visual_engine_viewmatrix = 0x1E0;

    // --- Luau VM / ScriptContext (needed for Luau execution & sUNC) ---
    // FILL: WaitingHybridScriptsJob -> ScriptContext offset
    std::optional<uintptr_t> job_script_context_offset;
    // FILL: ScriptContext -> Global lua_State* offset
    std::optional<uintptr_t> script_context_lua_state_offset;
    // FILL (iOS Mach-O): luau_load(lua_State*, chunkname, data, size, env)
    std::optional<uintptr_t> luau_load_addr;
    // FILL (iOS Mach-O): task_defer(lua_State*)
    std::optional<uintptr_t> task_defer_addr;
    // FILL: ExtraSpace identity & capabilities
    std::optional<uintptr_t> extraspace_identity_offset;
    std::optional<uintptr_t> extraspace_capabilities_offset;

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
