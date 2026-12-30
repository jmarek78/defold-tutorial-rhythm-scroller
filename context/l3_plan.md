# Implementation Plan: Factory-Backed Infinite Scroll Level (Level 3)

## Mid-Picture Intent

This refactor preserves two native Defold level-loading patterns while keeping gameplay logic DRY and avoiding embedded-component anti-patterns:

1. **Pre-designed levels (Levels 1 & 2):** Static `.collection` files loaded and unloaded via `collectionproxy` components on `main/level_load_manager.go` (`async_load` -> `enable` -> `disable`/`unload`), with off-screen obstacles self-deleting via `go.delete()`.

2. **Infinite-scroll level (Level 3):** Driven by a standalone game object (`main/level_3_spawner.go` + `main/level_3_spawner.script` in `main/main.collection`) using `factory` component(s) to **dynamically spawn all Level 3 content** (both spikes and ground—no static/pre-placed ground assumption), with eventual deletion and explicit teardown.

To avoid mixing message brokering with lifecycle state management, the load lifecycle is split into:

* A **standalone, engine-blind state machine** documented by a first-class truth/transition table.

* A **message broker** (`main/level_load_manager.script`) that translates Defold engine messages and gameplay commands into state machine events, keeping engine message IDs behind a single contract table.

## Loose Decisions (future implementation concerns)

* **Ground Lifecycle in Level 3:**

  * Level 3 dynamically spawns **all** level content (spikes and ground) via `level_3_spawner.go` factories. `stop_and_cleanup` must tear down every tracked spawned instance before emitting `cleanup_complete`.

* **Bounds & `delete_threshold` Note (Non-blocking):**

  * Future tuning can replace per-script magic numbers (`-300`, `-100`) with a shared layout constant (e.g., `LEFT_EDGE_X - HALF_WIDTH`).

---

## Iterative Slices

### Slice 0.1: Standalone Level Load State Machine
* DONE

## Slice 0.1.1: Define a common interface start() and stop() to be shared by both modes of levels.
* DONE

## Slice 0.1.2: Define clear constants for supported messages from defold and local categories.
* DONE

### Slice 0.2: Refactor `level_load_manager.script` as a Message Broker
* DONE

### Slice 0.3: Review & Align Plan with Codebase (Readiness Gate for Slice 1)

* **Goal:** Pause after the Slice 0.x refactor to verify the updated codebase matches the documented contracts and confirm readiness before starting Slice 1.

* **Deliverables:**

  * Reconcile this plan against the actual post-0.2 file layout, message names, and state machine table.

  * Trim any stale assumptions so Slice 1 has clean, high-signal context for code generation.

* **Pedagogical intent**

  * Prior to this refactor commencement, The code was organized and documented in a manner similar to block style programming (scratch)

    * Style is now in a drifting state following the slices completed independent from the readme

      * The current milestone is an opportunity to reign in the drift an re-align with the project intent.

---

### Slice 1: Stabilize Registry & Coordinator (`main.script` + Broker) — *Level 3 Out of Bounds*

* **Goal:** Standardize level transitions to be invoked via method calls to the level content-owner object (we need a common interface to be shared by a facade to interface with collection proxies and factories interchangably).

* **WIP:** Note that much of the heavy lifting for this slice was completed by breakouts 0.1.1-2.
  * The common interface is in place and has been play tested.

* **Files touched:** `main/level_load_manager.script`, `main/main.script`, `main/state.lua` (unchanged fields).

* **Scope note:** Keep `MAX_LEVEL = 2`; Level 3 remains unreferenced in active transitions.

* **Green Gate:** Cycle `1 -> 2 -> reload(2) -> unload -> 1`.

### Slice 2: Add Standalone Factory Spawner (`main/level_3_spawner.go` & `.script`)

* **Goal:** Build the separate Level 3 spawner object with delete-and-spawn lifecycle control for both dynamic spikes and dynamic ground.

* **Files added/touched:** `main/level_3_spawner.go`, `main/level_3_spawner.script`, `main/main.collection`.

### Slice 3: Wire Level 3 into Broker & `main.script`

* **Goal:** Register `[3]` (`mode = "factory"`), connect proxy↔factory transitions through the broker and state machine, and bump `MAX_LEVEL` from `2` to `3`.

* **Green Gate:** Full loop `1 -> 2 -> 3 -> 1` leaves zero orphaned spike or ground instances on exit or reload.
