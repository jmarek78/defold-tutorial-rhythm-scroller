--------------------------------------------------------------------------------
-- This module enforces the valid lifecycle transitions for a loaded level.
-- It is decoupled from implementation details for both the engine and any particular level. 
--------------------------------------------------------------------------------

local M = {}

M.STATE = {
    EMPTY     = "Empty",
    LOADING   = "Loading",
    ACTIVE    = "Active",
    UNLOADING = "Unloading",
}

M.EVENT = {
    LOAD_LEVEL     = "load_level",
    LEVEL_LOADED   = "level_loaded",
    UNLOAD_LEVEL   = "unload_level",
    LEVEL_UNLOADED = "level_unloaded",
}

local TRANSITIONS = {
    [M.STATE.EMPTY] = {
        [M.EVENT.LOAD_LEVEL] = M.STATE.LOADING,
    },
    [M.STATE.LOADING] = {
        [M.EVENT.LEVEL_LOADED] = M.STATE.ACTIVE,
    },
    [M.STATE.ACTIVE] = {
        [M.EVENT.UNLOAD_LEVEL] = M.STATE.UNLOADING,
    },
    [M.STATE.UNLOADING] = {
        [M.EVENT.LEVEL_UNLOADED] = M.STATE.EMPTY,
    },
}

--- Creates a new state machine instance starting in the Empty state.
-- @param logger function|nil Optional log function(message); defaults to print.
function M.new(logger)
    local sm = {
        state = M.STATE.EMPTY,
        _log = logger or print,
    }

    --- Returns the current state name.
    function sm:get_state()
        return self.state
    end

    --- Processes an event against the transition table.
    -- @param event string Event identifier (see M.EVENT).
    -- @return boolean transitioned True if state changed, false if logged/ignored.
    -- @return string current_state The state after handling the event.
    function sm:handle(event)
        local state_rules = TRANSITIONS[self.state]
        local next_state = state_rules and state_rules[event]

        if next_state then
            local prev_state = self.state
            self.state = next_state
            return true, self.state, prev_state
        end

        -- Wildcard (*) action: LOG
        self._log(string.format(
            "[level_state_machine] Ignored event '%s' while in state '%s'",
            tostring(event),
            tostring(self.state)
        ))
        return false, self.state, self.state
    end

    return sm
end

return M