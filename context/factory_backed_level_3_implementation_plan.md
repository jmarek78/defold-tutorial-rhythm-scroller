# Implementation Plan: Factory-Backed Infinite Scroll Level (Level 3)

## Big-Picture Intent
This tutorial project will showcase two native Defold level-loading patterns while keeping obstacle movement and gameplay logic DRY:

1. **Pre-designed levels (Levels 1 & 2):** Loaded and unloaded as static `.collection` files via `collectionproxy` (`async_load` → `enable` → `disable`/`unload`). Off-screen obstacles self-delete.
2. **Infinite-scroll level (Level 3):** Driven by a `factory` component (`factory.create()`) that spawns existing obstacle prototypes (e.g., `/obstacles/spike.go`) and recycles them off-screen instead of deleting them.

Rather than forcing custom parameters onto `collectionproxy` definitions or staging cross-proxy state before `init()`, `main/level_load_manager.script` becomes mode-aware (`"proxy"` vs. `"factory"`), handling teardown symmetrically while keeping shared scrolling logic in `obstacles/scroller.lua`.

## Iterative Slices

### Slice 1: Add an Off-Screen Policy Seam to `obstacles/scroller.lua`
- **Goal:** Keep shared scrolling math in one place while removing the unconditional `go.delete()` assumption for Level 3 items.
- **Files touched:**
  - `obstacles/scroller.lua`: Extend `M.update(dt, delete_threshold, ...)` with an optional off-screen policy or callback (defaulting to `go.delete()`).
  - `obstacles/ground.script`, `obstacles/spike.script`, `obstacles/spike.go`: No changes required.
- **Green Gate:** Levels 1 and 2 compile and play identically; obstacles still self-delete past `delete_threshold`.

### Slice 2: Make `main/level_load_manager.script` Mode-Aware
- **Goal:** Introduce a `"proxy"` vs. `"factory"` registry and conditional teardown before adding any factory components.
- **Files touched:**
  - `main/level_load_manager.script`: Replace flat `LEVEL_PROXIES` lookup with a mode-aware config table (`mode = "proxy"` for Levels 1 and 2), track `self.active_mode`, and branch `load_target_level` / `unload_current_level` by mode.
  - `main/state.lua`: Keep existing fields (`game_started`, `reset_requested`, `current_level`, `is_transitioning`); avoid adding proxy-staging flags.
  - `main/main.script`: Keep `MAX_LEVEL = 2` during this slice.
- **Green Gate:** Cycle `1 -> 2 -> reload(2) -> unload -> 1` with no leaked proxies or stuck `self.phase` states.

### Slice 3: Add Factory-Backed Level 3 Spawner & Recycler
- **Goal:** Spawn and recycle existing obstacle prototypes (starting with `/obstacles/spike.go`) for Level 3 and tear them down cleanly via `go.delete()`.
- **Decision:** Place the `factory` component near `main/level_load_manager.go` as a sibling `level_3_spawner.go`.
- **Files added/touched:**
  - `main/level_load_manager.go` (or new `levels/level_3_spawner.go` + `.script`): Add `factory` component(s) targeting `/obstacles/spike.go` (and ground prototypes as needed).
  - `main/level_load_manager.script`: Register `[3] = { mode = "factory", ... }`, track spawned instance IDs, and delete them on unload/reload.
  - `main/main.script`: Bump `MAX_LEVEL` from `2` to `3`.
- **Green Gate:** Full loop `1 -> 2 -> 3 -> 1` works; Level 3 obstacles recycle off-screen; switching out of or reloading Level 3 leaves zero orphaned instances.

### Slice 4: Tutorial Clarity & Edge-Case Hardening
- **Goal:** Ensure the contrast between collection-proxy levels and factory levels is clear for beginners and resilient to rapid input.
- **Files touched:**
  - `main/level_load_manager.script`: Update Block 1 contract comments to document `"proxy"` vs. `"factory"` modes; guard overlapping `load_level` / `reload_level` requests during factory teardown/build.
- **Green Gate:** Rapid death/reload/win transitions across all three levels leave no stale state or leaked game objects.