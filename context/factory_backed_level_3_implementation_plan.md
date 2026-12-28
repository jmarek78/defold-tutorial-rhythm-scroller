# Implementation Plan: Factory-Backed Infinite Scroll Level (Level 3)

## Big-Picture Intent
This tutorial project demonstrates two native Defold level-loading patterns for a rhythm scroller while keeping gameplay logic DRY and avoiding embedded-component anti-patterns:

1. **Pre-designed levels (Levels 1 & 2):** Loaded and unloaded as static `.collection` files via `collectionproxy` components on `main/level_load_manager.go` (`async_load` → `enable` → `disable`/`unload`), with off-screen obstacles self-deleting via `go.delete()`.
2. **Infinite-scroll level (Level 3):** Driven by a standalone game object (`main/level_3_spawner.go` + `main/level_3_spawner.script` in `main/main.collection`) containing a `factory` component targeting `/obstacles/spike.go` (and ground prototypes as needed). Rhythm patterns vary dynamically, so Level 3 uses **spawn-and-delete** rather than pooling/recycling, tearing down all active spawned instances on exit or reload.

`main/level_load_manager.script` owns a unified level registry (`mode = "proxy"` vs. `"factory"`) and explicit lifecycle transitions so level number, mode, and `state.current_level` cannot drift.

---

## Resolved Architecture Decisions
* **Registry schema (single source of truth):**
  * `[1] = { mode = "proxy", proxy = "#level_1_proxy" }`
  * `[2] = { mode = "proxy", proxy = "#level_2_proxy" }`
  * `[3] = { mode = "factory", spawner_url = "main:/level_3_spawner#script" }`
  * Remove `get_proxy_url()` assumptions on factory entries; branch all load/unload operations on `entry.mode`.
* **Standalone spawner GO & addressing:** Create `main/level_3_spawner.go` and `main/level_3_spawner.script`, add the instance to `main/main.collection`, and communicate via explicit URL + messages (`spawn_start`, `spawn_stop` / `cleanup`) instead of fragment `#level_3_spawner` lookups.
* **Delete-and-spawn policy:** Keep `go.delete()` as the off-screen cleanup behavior in `obstacles/scroller.lua`.
* **State & phase reconciliation:**
  * Dispatch explicit internal completion events for factory teardown/setup so `self.phase` always returns to `"idle"` and emits `level_unloaded` / `level_loaded`.

---

## Iterative Slices

### Slice 1: Stabilize Registry & State Machine in `main/level_load_manager.script` and `main/main.script`
- **Goal:** Eliminate naming/key drift (`type` vs. `mode`, `.proxy` on factory), unused input focus, and optimistic `state.current_level` updates before adding Level 3.
- **Files touched:**
  - `main/level_load_manager.script`: Standardize `LEVEL_REGISTRY` with `mode` (`"proxy"` / `"factory"`), track `self.active_mode`, remove `acquire_input_focus` / `release_input_focus`, and isolate proxy URL lookups behind a `"proxy"` guard.
  - `main/main.script`: Keep `MAX_LEVEL = 2`; reconcile `state.current_level` on `level_loaded` / `level_load_failed` rather than committing before confirmation.
  - `main/state.lua`: Keep existing fields (`game_started`, `reset_requested`, `current_level`, `is_transitioning`).
- **Green Gate:** Cycle `1 -> 2 -> reload(2) -> unload -> 1` with no leaked proxies, stuck `self.phase`, or mismatched `state.current_level` on simulated failures.

### Slice 2: Add Standalone Factory Spawner (`main/level_3_spawner.go` & `.script`)
- **Goal:** Build the separate Level 3 spawner object with delete-and-spawn lifecycle control without touching `main/level_load_manager.go` embedded components.
- **Files added/touched:**
  - `main/level_3_spawner.go` (new): Separate GO with `script` and `factory` component(s) referencing `/obstacles/spike.go` (and ground if spawned dynamically).
  - `main/level_3_spawner.script` (new): Manages rhythm spawn cadence when active, tracks spawned instance IDs, deletes all tracked instances on stop/cleanup, and replies with completion confirmation.
  - `main/main.collection`: Add `level_3_spawner` instance alongside `manager` and `level_load_manager`.
- **Green Gate:** `level_3_spawner` can be started, spawn spikes that self-delete past `delete_threshold` in `obstacles/scroller.lua`, and delete all remaining instances cleanly on cleanup.

### Slice 3: Wire Level 3 into `level_load_manager.script` & `main.script`
- **Goal:** Connect the `"factory"` branch end-to-end with synchronous/explicit teardown and startup sequencing.
- **Files touched:**
  - `main/level_load_manager.script`: Register `[3] = { mode = "factory", spawner_url = "main:/level_3_spawner#script" }`; handle proxy-to-factory and factory-to-proxy transitions symmetrically (`unload_current_level` → `level_unloaded` → `load_target_level` → `level_loaded`).
  - `main/main.script`: Bump `MAX_LEVEL` from `2` to `3`.
- **Green Gate:** Full loop `1 -> 2 -> 3 -> 1` works; leaving or reloading Level 3 leaves zero orphaned spike instances.

### Slice 4: Edge-Case Hardening & Contract Docs
- **Goal:** Make the two-mode contract unmistakable for learners and safe under rapid inputs.
- **Files touched:**
  - `main/level_load_manager.script`: Update Block 1 contract comments for `"proxy"` vs. `"factory"` and explicit `spawner_url` messaging; verify overlapping `load_level` / `reload_level` / `player_died` / `player_won` messages are ignored while `self.phase ~= "idle"`.
- **Green Gate:** Rapid death, reload, and win transitions across Levels 1, 2, and 3 leave no stale state or leaked game objects.