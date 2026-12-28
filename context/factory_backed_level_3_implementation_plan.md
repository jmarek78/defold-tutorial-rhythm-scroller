# Implementation Plan: Factory-Backed Infinite Scroll Level (Level 3)

## Big-Picture Intent
This refactor preserves two native Defold level-loading patterns while keeping gameplay logic DRY and avoiding embedded-component anti-patterns:

1. **Pre-designed levels (Levels 1 & 2):** Static `.collection` files loaded and unloaded via `collectionproxy` components on `main/level_load_manager.go` (`async_load` -> `enable` -> `disable`/`unload`).
2. **Infinite-scroll level (Level 3):** Driven by a standalone game object (`main/level_3_spawner.go` + `main/level_3_spawner.script` in `main/main.collection`) using `factory` component(s) to **dynamically spawn all Level 3 content** (both spikes and ground—no static/pre-placed ground assumption), with eventual deletion and explicit teardown.

`main/level_load_manager.script` owns a unified level registry (`mode = "proxy"` vs. `"factory"`) and explicit lifecycle transitions so level number, mode, and `state.current_level` cannot drift.

---

## Locked Contracts & Architecture Decisions

* **Registry Schema (Single Source of Truth):**
  * `[1] = { mode = "proxy", proxy = "#level_1_proxy" }`
  * `[2] = { mode = "proxy", proxy = "#level_2_proxy" }`
  * `[3] = { mode = "factory", spawner_url = "main:/level_3_spawner#script" }`
  * Remove `get_proxy_url()` assumptions on factory entries; branch all load/unload operations on `entry.mode`.

* **Spawner Message Contract (Slices 2–3):**
  * Inbound to `main:/level_3_spawner#script`:
    * `start_spawning`
    * `stop_and_cleanup`
  * Outbound from `main:/level_3_spawner#script`:
    * `spawn_started`
    * `cleanup_complete`
  * Optional eventual-delete sync (from obstacle teardown):
    * `obstacle_destroyed { id = go.get_id() }` (ignored while `teardown_active == true`)

* **Factory-Spawned Tracking & Eventual Deletion Policy:**
  * In Defold, `go.delete()` is asynchronous (removed at the end of the frame). Deregister spawned instances *after* actual deletion rather than eagerly assuming success.
  * Keep the `active_instances` map private to `level_3_spawner.script`; high-level callers (`main.script` / `level_load_manager.script`) only issue lifecycle commands (`start_spawning`, `stop_and_cleanup`) and await completion events (`spawn_started`, `cleanup_complete`).
  * Guard bulk teardown with a `generation` / `teardown_active` token so in-flight `obstacle_destroyed` messages from a dying batch do not mutate state or re-trigger completion logic out of order.

* **Internal Completion & `is_transitioning` Symmetry (Slices 1 & 3):**
  * Use mode-agnostic internal completion handling (`unload_complete`) rather than `proxy_unloaded` bounce semantics when nothing is loaded.
  * `state.is_transitioning` is set to `true` when requesting a load/reload/unload and cleared symmetrically on terminal completion (`level_loaded`, `level_load_failed`, or `level_unloaded` for standalone unload).

* **Ground Lifecycle in Level 3:**
  * Level 3 dynamically spawns **all** level content (spikes and ground) via `level_3_spawner.go` factories. `stop_and_cleanup` must tear down every tracked spawned instance before emitting `cleanup_complete`.

* **Bounds & `delete_threshold` Note (Non-blocking):**
  * Screen/camera bounds and object half-width are the primary driver for `delete_threshold`. Future tuning can replace per-script magic numbers (`-300`, `-100`) with a shared layout constant (e.g., `LEFT_EDGE_X - HALF_WIDTH`).

---

## State Machine Flow (Unified Diagram)

```text
main.script (player_won / player_died)
  |  passes target level as interstitial parameter (next_level / current_level)
  |  sets state.is_transitioning = true, state.game_started = false
  v
level_load_manager.script
  |-- [phase == "idle"] --(load_level / reload_level)--> pending_level = target
  |        |
  |        +-- loaded_level ~= nil?
  |              |-- YES --> phase = "unloading_for_load"
  |              |             |-- mode == "proxy"   --> disable + unload --> unload_complete
  |              |             +-- mode == "factory" --> stop_and_cleanup --> cleanup_complete
  |              |             emit level_unloaded --> load_target_level()
  |              +-- NO  --> load_target_level()
  |
  |-- load_target_level(pending_level)
  |     |-- phase = "loading"
  |     |-- mode == "proxy"   --> async_load -> proxy_loaded (init/enable) -> phase = "idle" -> level_loaded
  |     +-- mode == "factory" --> start_spawning -> spawn_started        -> phase = "idle" -> level_loaded
  |
  +-- [unload_level while idle] --> phase = "unloading_only" --> teardown --> unload_complete
        --> emit level_unloaded --> phase = "idle"

main.script (on terminal events)
  |-- level_loaded      --> state.current_level = msg.level; state.is_transitioning = false; state.game_started = false
  |-- level_unloaded    --> if standalone unload (no pending load): state.is_transitioning = false
  +-- level_load_failed --> state.is_transitioning = false; state.game_started = false
```

---

## Iterative Slices

### Slice 1: Stabilize Registry & State Machine (Level 3 Out of Bounds)
* **Goal:** Eliminate naming/key drift (`type` vs. `mode`, `.proxy` on factory), unused input focus, and optimistic `state.current_level` updates before adding Level 3.
* **Files touched:**
  * `main/level_load_manager.script`: Standardize `LEVEL_REGISTRY` with `mode` (`"proxy"` / `"factory"`), track `self.active_mode`, remove `acquire_input_focus` / `release_input_focus`, isolate proxy URL lookups behind a `"proxy"` guard, and unify internal unload completion (`unload_complete`).
  * `main/main.script`: Keep `MAX_LEVEL = 2`; fix `player_won` so `state.current_level` is **not** mutated before `level_loaded` confirmation (pass `next_level` as the interstitial transition parameter); ensure `state.is_transitioning` clears symmetrically on terminal events.
  * `main/state.lua`: Keep existing fields (`game_started`, `reset_requested`, `current_level`, `is_transitioning`).
* **Scope note:** Do not over-engineer failure-recovery/rollback paths in Slice 1; Level 3 remains out of bounds.
* **Green Gate:** Cycle `1 -> 2 -> reload(2) -> unload -> 1` with no leaked proxies, stuck `self.phase`, or asymmetric `state.is_transitioning`.

### Slice 2: Add Standalone Factory Spawner (`main/level_3_spawner.go` & `.script`)
* **Goal:** Build the separate Level 3 spawner object with delete-and-spawn lifecycle control without touching `main/level_load_manager.go` embedded components.
* **Files added/touched:**
  * `main/level_3_spawner.go` (new): Separate GO with `script` and `factory` component(s) referencing **both** `/obstacles/spike.go` and ground prototypes.
  * `main/level_3_spawner.script` (new): Implements `start_spawning`, `stop_and_cleanup`, `spawn_started`, `cleanup_complete`, and generation-guarded eventual-delete deregistration for dynamically spawned spikes and ground.
  * `main/main.collection`: Add `level_3_spawner` instance alongside `manager` and `level_load_manager`.
* **Green Gate:** `level_3_spawner` spawns ground + spikes, tolerates self-deletion past bounds in `obstacles/scroller.lua`, and deletes all remaining instances cleanly on `stop_and_cleanup` before emitting `cleanup_complete`.

### Slice 3: Wire Level 3 into `level_load_manager.script` & `main.script`
* **Goal:** Connect the `"factory"` branch end-to-end with explicit teardown and startup sequencing.
* **Files touched:**
  * `main/level_load_manager.script`: Register `[3] = { mode = "factory", spawner_url = "main:/level_3_spawner#script" }`; handle proxy-to-factory and factory-to-proxy transitions symmetrically through the unified unload/load state machine.
  * `main/main.script`: Bump `MAX_LEVEL` from `2` to `3`.
* **Green Gate:** Full loop `1 -> 2 -> 3 -> 1` works; leaving or reloading Level 3 leaves zero orphaned spike or ground instances.

### Slice 4: Edge-Case Hardening & Contract Docs
* **Goal:** Make the two-mode contract unmistakable for learners and safe under rapid inputs.
* **Files touched:**
  * `main/level_load_manager.script`: Update Block 1 contract comments for `"proxy"` vs. `"factory"`, explicit `spawner_url` messaging, and the strategy boundary; verify overlapping `load_level` / `reload_level` / `player_died` / `player_won` bursts are ignored while `self.phase ~= "idle"`.
* **Green Gate:** Rapid death, reload, and win transitions across Levels 1, 2, and 3 leave no stale state or leaked game objects.