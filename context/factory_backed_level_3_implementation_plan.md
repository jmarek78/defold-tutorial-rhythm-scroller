# Implementation Plan: Factory-Backed Infinite Scroll Level (Level 3)

## Big-Picture Intent

This refactor preserves two native Defold level-loading patterns while keeping gameplay logic DRY and avoiding embedded-component anti-patterns:

1. **Pre-designed levels (Levels 1 & 2):** Static `.collection` files loaded and unloaded via `collectionproxy` components on `main/level_load_manager.go` (`async_load` -> `enable` -> `disable`/`unload`), with off-screen obstacles self-deleting via `go.delete()`.

2. **Infinite-scroll level (Level 3):** Driven by a standalone game object (`main/level_3_spawner.go` + `main/level_3_spawner.script` in `main/main.collection`) using `factory` component(s) to **dynamically spawn all Level 3 content** (both spikes and ground—no static/pre-placed ground assumption), with eventual deletion and explicit teardown.

To avoid mixing message brokering with lifecycle state management, the load lifecycle is split into:

* A **standalone, engine-blind state machine** documented by a first-class truth/transition table.

* A **message broker** (`main/level_load_manager.script`) that translates Defold engine messages and gameplay commands into state machine events, keeping engine message IDs behind a single contract table.

## Locked Contracts & Architecture Decisions

* **Registry Schema (Single Source of Truth):**
  * `[1] = { mode = "proxy", url = "#level_1_proxy" }`
  * `[2] = { mode = "proxy", url = "#level_2_proxy" }`
  * `[3] = { mode = "factory", url = "main:/level_3_spawner#script" }`
  * branch all load/unload operations on `entry.mode`.

* **Broker Message Categories:**

  * **Event messages (inbound triggers):** Gameplay/coordinator commands such as `load_level`, `reload_level`, `unload_level`, `player_won`, `player_died`.

  * **Response messages (engine/strategy replies):** `proxy_loaded`, `proxy_unloaded` (and, in Slices 2–3, `spawn_started`, `cleanup_complete`).

  * **Defold contract table:** Centralize hashed Defold message IDs (`PROXY_MSG`) inside the broker so magic strings are not scattered across gameplay or state logic.

* **Spawner Message Contract (Slices 2–3):**

  * Inbound to `main:/level_3_spawner#script`: `start_spawning`, `stop_and_cleanup`

  * Outbound from `main:/level_3_spawner#script`: `spawn_started`, `cleanup_complete`

  * Optional eventual-delete sync (from obstacle teardown): `obstacle_destroyed { id = go.get_id() }` (ignored while `teardown_active == true`)

* **Factory-Spawned Tracking & Eventual Deletion Policy:**

  * In Defold, `go.delete()` is asynchronous (removed at the end of the frame). Deregister spawned instances *after* actual deletion rather than eagerly assuming success.

  * Keep `active_instances` private to `level_3_spawner.script`; high-level callers only issue lifecycle commands (`start_spawning`, `stop_and_cleanup`) and await completion replies (`spawn_started`, `cleanup_complete`).

  * Guard bulk teardown with a `generation` / `teardown_active` token so in-flight `obstacle_destroyed` messages from a dying batch do not mutate state out of order.

* **Ground Lifecycle in Level 3:**

  * Level 3 dynamically spawns **all** level content (spikes and ground) via `level_3_spawner.go` factories. `stop_and_cleanup` must tear down every tracked spawned instance before emitting `cleanup_complete`.

* **Bounds & `delete_threshold` Note (Non-blocking):**

  * Scroll speed is not the primary driver for `delete_threshold`; screen/camera bounds and object half-width are. Future tuning can replace per-script magic numbers (`-300`, `-100`) with a shared layout constant (e.g., `LEFT_EDGE_X - HALF_WIDTH`).

---

## Iterative Slices

### Slice 0.1: Standalone Level Load State Machine

* **Goal:** Extract and implement a standalone, engine-blind level load state machine coupled with a transition/truth table as a first-class asset (documented directly in the source file).

* **Deliverables:**

  * New Lua module (e.g., `main/level_load_sm.lua`) containing the 4 states (`Empty`, `Loading`, `Active`, `Unloading`), domain events (`Load`, `Unload`, `LoadDone`, `UnloadDone`), and an explicit truth table header documenting every `(PRE_STATE, EVENT) -> POST_STATE` rule.

  * Zero Defold `msg.post` calls inside the state machine module.

* **Green Gate:** State machine transitions can be reasoned about and verified purely from its truth table in isolation, without referencing Defold proxy internals.

### Slice 0.2: Refactor `level_load_manager.script` as a Message Broker

* **Goal:** Turn `main/level_load_manager.script` into a pure message broker that delegates lifecycle state to the Slice 0.1 state machine.

* **Deliverables:**

  * Centralize Defold proxy message IDs in a single contract table (`PROXY_MSG`).

  * Separate message-handling functions cleanly into:

    * **Event message handlers** (e.g., `load_level`, `reload_level`, `unload_level`, `player_won`, `player_died` routing).

    * **Response message handlers** (e.g., `proxy_loaded`, `proxy_unloaded`).

  * Eliminate synthetic `else: msg.post(".", "proxy_unloaded")` bounce semantics in favor of explicit state-machine checks.

* **Green Gate:** `level_load_manager.script` owns brokering and Defold message translation only; all lifecycle state checks flow through the standalone state machine.

### Slice 0.3: Review & Align Plan with Codebase (Readiness Gate for Slice 1)

* **Goal:** Pause after the Slice 0.x refactor to verify the updated codebase matches the documented contracts and confirm readiness before starting Slice 1.

* **Deliverables:**

  * Reconcile this plan against the actual post-0.2 file layout, message names, and state machine table.

  * Trim any stale assumptions so Slice 1 has clean, high-signal context for code generation.

* **Green Gate:** Explicit go/no-go check confirming Slice 0.1 + 0.2 are stable and Slice 1 scope is unambiguous.

---

### Slice 1: Stabilize Registry & Coordinator (`main.script` + Broker) — *Level 3 Out of Bounds*

* **Goal:** Standardize level transitions to be invoked via method calls to the level content-owner object (we need a common interface to be shared by a facade to interface with collecction proxies and factories interchangably).

* **Files touched:** `main/level_load_manager.script`, `main/main.script`, `main/state.lua` (unchanged fields).

* **Scope note:** Keep `MAX_LEVEL = 2`; Level 3 remains unreferenced in active transitions.

* **Green Gate:** Cycle `1 -> 2 -> reload(2) -> unload -> 1`. TBD: specific assertions. 

### Slice 2: Add Standalone Factory Spawner (`main/level_3_spawner.go` & `.script`)

* **Goal:** Build the separate Level 3 spawner object with delete-and-spawn lifecycle control for both dynamic spikes and dynamic ground.

* **Files added/touched:** `main/level_3_spawner.go`, `main/level_3_spawner.script`, `main/main.collection`.

* **Green Gate:** Spawns ground + spikes, tolerates self-deletion past bounds, and deletes all remaining instances cleanly on `stop_and_cleanup` before emitting `cleanup_complete`.

### Slice 3: Wire Level 3 into Broker & `main.script`

* **Goal:** Register `[3]` (`mode = "factory"`), connect proxy↔factory transitions through the broker and state machine, and bump `MAX_LEVEL` from `2` to `3`.

* **Green Gate:** Full loop `1 -> 2 -> 3 -> 1` leaves zero orphaned spike or ground instances on exit or reload.

### Slice 4: Edge-Case Hardening & Contract Docs

* **Goal:** Document the two-mode contract and strategy boundary in Block 1; verify rapid `player_died` / `player_won` / `reload_level` bursts are handled safely by the state machine.

* **Green Gate:** Rapid transition stress test leaves no stale state or leaked game objects.