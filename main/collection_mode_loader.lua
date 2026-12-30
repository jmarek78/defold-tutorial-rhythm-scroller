-- main/collection_mode_loader.lua
--------------------------------------------------------------------------------
-- COLLECTION MODE LOADER (Slice 0.1.1 / 0.1.2)
--------------------------------------------------------------------------------
-- Contract wrapper around a Defold collectionproxy component.
-- Constructed from a LEVEL_REGISTRY entry: { url = "#level_X_proxy", mode = "collection" }
--
-- Shared Loader Interface:
--   loader:start() -> begins loading the collection proxy
--   loader:stop()  -> disables and unloads the collection proxy
--------------------------------------------------------------------------------

local messages = require "main.level_messages"

local M = {}

--- Creates a new collection-mode loader bound to a LEVEL_REGISTRY entry.
-- @param entry table Registry entry containing at least `url`.
function M.new(entry)
    assert(entry and entry.url, "collection_mode_loader requires entry.url")

    local loader = {
        url = entry.url,
        mode = entry.mode or "collection",
    }

    function loader:start()
        msg.post(self.url, messages.PROXY_MSG.ASYNC_LOAD)
    end

    function loader:stop()
        msg.post(self.url, messages.PROXY_MSG.DISABLE)
        msg.post(self.url, messages.PROXY_MSG.UNLOAD)
    end

    return loader
end

return M