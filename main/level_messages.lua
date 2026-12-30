-- main/level_messages.lua
--------------------------------------------------------------------------------
-- LEVEL MESSAGE CONSTANTS (Slice 0.1.2)
--------------------------------------------------------------------------------
-- Centralizes hashed message IDs into two explicit categories so magic strings
-- do not leak across loaders, the broker, or state-machine docs:
--   1. PROXY_MSG : Defold collectionproxy commands & engine responses
--   2. LOCAL_MSG : App/coordinator commands & gameplay events
--------------------------------------------------------------------------------

local M = {}

-- Defold collectionproxy API contract (outbound commands + inbound callbacks)
M.PROXY_MSG = {
    ASYNC_LOAD     = hash("async_load"),
    INIT           = hash("init"),
    ENABLE         = hash("enable"),
    DISABLE        = hash("disable"),
    UNLOAD         = hash("unload"),
    PROXY_LOADED   = hash("proxy_loaded"),
    PROXY_UNLOADED = hash("proxy_unloaded"),
}

-- Local/application contract (manager commands, events, and load outcomes)
M.LOCAL_MSG = {
    LOAD_LEVEL        = hash("load_level"),
    RELOAD_LEVEL      = hash("reload_level"),
    UNLOAD_LEVEL      = hash("unload_level"),
    PLAYER_DIED       = hash("player_died"),
    PLAYER_WON        = hash("player_won"),
    LEVEL_LOADED      = hash("level_loaded"),
    LEVEL_UNLOADED    = hash("level_unloaded"),
    LEVEL_LOAD_FAILED = hash("level_load_failed"),
}

-- Optional reverse lookup for readable diagnostics in broker/logger code
M.NAMES = {
    [M.PROXY_MSG.ASYNC_LOAD]          = "async_load",
    [M.PROXY_MSG.INIT]                = "init",
    [M.PROXY_MSG.ENABLE]              = "enable",
    [M.PROXY_MSG.DISABLE]             = "disable",
    [M.PROXY_MSG.UNLOAD]              = "unload",
    [M.PROXY_MSG.PROXY_LOADED]        = "proxy_loaded",
    [M.PROXY_MSG.PROXY_UNLOADED]      = "proxy_unloaded",

    [M.LOCAL_MSG.LOAD_LEVEL]          = "load_level",
    [M.LOCAL_MSG.RELOAD_LEVEL]        = "reload_level",
    [M.LOCAL_MSG.UNLOAD_LEVEL]        = "unload_level",
    [M.LOCAL_MSG.PLAYER_DIED]         = "player_died",
    [M.LOCAL_MSG.PLAYER_WON]          = "player_won",
    [M.LOCAL_MSG.LEVEL_LOADED]        = "level_loaded",
    [M.LOCAL_MSG.LEVEL_UNLOADED]      = "level_unloaded",
    [M.LOCAL_MSG.LEVEL_LOAD_FAILED]   = "level_load_failed",
}

function M.name_of(message_id)
    return M.NAMES[message_id] or tostring(message_id)
end

return M