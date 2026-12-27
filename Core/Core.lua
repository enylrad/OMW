--[[----------------------------------------------------------------------------
    OMW? - Core
    Addon namespace, modules, events of the game and output.

    Every other file receives the same private namespace table (`ns`) through
    the vararg passed by the client when the file is loaded.
------------------------------------------------------------------------------]]

local _, ns = ...

-- What each word after /omw does: { [word] = function(rest of the line) }.
ns.commands = {}

--------------------------------------------------------------------------------
-- Errors
--------------------------------------------------------------------------------

--- Calls a function so that its error is told to the game, as any other one, but does not stop the caller: a fault
--- in one part of the addon must not take the rest with it. Returns false when it failed.
local function CallIsolated(run, ...)
    return (xpcall(run, geterrorhandler(), ...))
end

--------------------------------------------------------------------------------
-- Module registry
--------------------------------------------------------------------------------

-- Modules are plain tables stored on the namespace. The bootstrap calls their
-- optional lifecycle hooks in registration order (which follows the TOC order):
--   module:OnInitialize()  saved variables are available (ADDON_LOADED)
--   module:OnLogin()       character data is available (PLAYER_LOGIN)
-- A module with `isEssential` is one the rest cannot work without: if one of
-- its hooks fails, no other hook is called.
local modules = {}
local hasEssentialFailed = false

--- Creates and registers a new module, also reachable as ns[name].
function ns:NewModule(name)
    local module = {}
    ns[name] = module
    modules[#modules + 1] = module
    return module
end

--- Invokes a lifecycle hook on every module that implements it.
function ns:CallModules(hook)
    for i = 1, #modules do
        local module = modules[i]
        if hasEssentialFailed then
            return
        end
        if module[hook] and not CallIsolated(module[hook], module) then
            hasEssentialFailed = module.isEssential == true
        end
    end
end

--------------------------------------------------------------------------------
-- Game event dispatching
--------------------------------------------------------------------------------

local eventFrame = CreateFrame("Frame")
local eventHandlers = {}

--- Registers a handler for a game event. Several handlers per event are allowed.
--- An event the client does not know is ignored and false is returned.
--- @param event string
--- @param handler fun(event: string, ...)
--- @return boolean registered
function ns:RegisterEvent(event, handler)
    local handlers = eventHandlers[event]
    if not handlers then
        if not C_EventUtils.IsEventValid(event) then
            return false
        end
        handlers = {}
        eventHandlers[event] = handlers
        eventFrame:RegisterEvent(event)
    end
    handlers[#handlers + 1] = handler
    return true
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
    local handlers = eventHandlers[event]
    for i = 1, #handlers do
        CallIsolated(handlers[i], event, ...)
    end
end)

--------------------------------------------------------------------------------
-- Output
--------------------------------------------------------------------------------

local CHAT_PREFIX = "|cff4fc3f7OMW?|r "

--- Prints a message to the default chat frame, with the name of the addon.
function ns:Print(message)
    DEFAULT_CHAT_FRAME:AddMessage(CHAT_PREFIX .. message)
end
