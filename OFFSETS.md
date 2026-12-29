# Spark TargetOffsets Discovery Recipe (`src/bridge/SparkOffsets.h`)

Every `// FILL:` slot in `SparkOffsets.h` is isolated as `std::optional<uintptr_t>` relative to the decrypted `Roblox` arm64 Mach-O image base (`_dyld_get_image_vmaddr_slide(0)`).

## 1. `task_scheduler_ptr`
1. **Artifact:** Decrypted `Roblox` arm64 Mach-O binary from the target `Roblox.ipa`.
2. **Anchor:** String `"TaskScheduler"` or `"WaitingHybridScriptsJob"`.
3. **Xref / Call Site:** `RBX::TaskScheduler::singleton()` — look for `ADRP` + `LDR` loading a global BSS pointer guarded by `dispatch_once` or `__cxa_guard_acquire`.
4. **Struct / Type:** `uintptr_t*` pointing to `RBX::TaskScheduler*`.
5. **Confirming Observation:** Dereferencing `*(_dyld_get_image_vmaddr_slide(0) + task_scheduler_ptr)` yields a valid heap pointer whose `jobs` vector contains `WaitingHybridScriptsJob`.
6. **Refuting Observation:** Pointer is `0`, unaligned, or points into `__TEXT` instead of heap.

## 2. `scheduler_jobs_offset` & `job_script_context_offset`
1. **Artifact:** `Roblox` arm64 Mach-O.
2. **Anchor:** `"WaitingHybridScriptsJob"` vtable / RTTI symbol or string reference.
3. **Xref / Call Site:** Loop iterating `std::vector<std::shared_ptr<Job>>` inside `TaskScheduler::step`.
4. **Struct / Type:** `std::vector<std::shared_ptr<RBX::TaskScheduler::Job>>` (start/end pointers 8 bytes apart), and `RBX::ScriptContext*` inside `WaitingHybridScriptsJob`.
5. **Confirming Observation:** Iterating jobs finds a job whose vtable matches `WaitingHybridScriptsJob`, and reading `+job_script_context_offset` points to a `ScriptContext` instance.
6. **Refuting Observation:** Job vector start > end or `ScriptContext` vtable does not match `DataModel` children.

## 3. `script_context_lua_state_offset`
1. **Artifact:** `Roblox` arm64 Mach-O.
2. **Anchor:** `"ScriptContext"` / `"require"` or `DataModel` script execution path.
3. **Xref / Call Site:** `RBX::ScriptContext::getGlobalState(int identity)` or `openState`.
4. **Struct / Type:** `lua_State*` (note: recent builds may XOR/obfuscate the pointer; match the exact `EOR`/`SUB` sequence in `getGlobalState`).
5. **Confirming Observation:** Resulting `lua_State*` has valid `global_State*` (`L->global`) and `top`/`base` `TValue*` pointers.
6. **Refuting Observation:** `L->top < L->base` or dereferencing `L->global` faults.

## 4. `luau_load_addr`
1. **Artifact:** `Roblox` arm64 Mach-O.
2. **Anchor:** `"luau_load"` or bytecode version mismatch error string (`"bytecode version mismatch"`).
3. **Xref / Call Site:** Caller passing `(lua_State* L, const char* chunkname, const char* data, size_t size, int env)`.
4. **Struct / Type:** `int (*)(lua_State*, const char*, const char*, size_t, int)`.
5. **Confirming Observation:** Calling with valid Luau bytecode pushes a `Closure` onto `L->top` and returns `0`.
6. **Refuting Observation:** Returns non-zero or corrupts stack on valid Luau bytecode.

## 5. `task_defer_addr`
1. **Artifact:** `Roblox` arm64 Mach-O.
2. **Anchor:** `"task.defer"` registration in `task` library table.
3. **Xref / Call Site:** Function registered under `"defer"` in `tasklib`.
4. **Struct / Type:** `int (*)(lua_State*)`.
5. **Confirming Observation:** Scheduled closure executes on the next `WaitingHybridScriptsJob` resume tick.
6. **Refuting Observation:** Closure never runs or freezes the main thread.

## 6. `extraspace_identity_offset` & `extraspace_capabilities_offset`
1. **Artifact:** `Roblox` arm64 Mach-O.
2. **Anchor:** `"The current thread cannot"` capability error string.
3. **Xref / Call Site:** Security check reading `L->userdata` (`ExtraSpace*`) + offset for `identity` (`uint8_t`/`uint32_t`) and `capabilities` (`uint64_t`).
4. **Struct / Type:** `uint32_t` identity (elevated = `8`), `uint64_t` capabilities (`0xFFFFFFFFFFFFFFFF` / mask).
5. **Confirming Observation:** Elevated script can call `game:GetService("CoreGui")` without capability errors.
6. **Refuting Observation:** Raises `"The current thread cannot access CoreGui"`.
