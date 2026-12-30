-- main/factory_mode_loader.lua
--------------------------------------------------------------------------------
-- FACTORY MODE LOADER STUB (Slice 0.1.1)
--------------------------------------------------------------------------------
-- Stub contract wrapper for the future Level 3 factory spawner.
-- Constructed from a LEVEL_REGISTRY entry: { url = "#level_3_spawner", mode = "factory" }
--
-- Shared Loader Interface:
--   loader:start() -> (stub) will trigger factory spawner startup in Slices 2-3
--   loader:stop()  -> (stub) will trigger factory spawner cleanup in Slices 2-3
--------------------------------------------------------------------------------

local M = {}

--- Creates a new stub factory-mode loader bound to a LEVEL_REGISTRY entry.
-- @param entry table Registry entry containing at least `url`.
function M.new(entry)
    assert(entry and entry.url, "factory_mode_loader requires entry.url")

    local loader = {
        url = entry.url,
        mode = entry.mode or "factory",
    }

    function loader:start()
        print(string.format("[factory_mode_loader] STUB start() for %s", tostring(self.url)))
    end

    function loader:stop()
        print(string.format("[factory_mode_loader] STUB stop() for %s", tostring(self.url)))
    end

    return loader
end

return M