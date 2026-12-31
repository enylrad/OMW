--[[----------------------------------------------------------------------------
    OMW? - Core
    Addon namespace, modules, events of the game, messages and output.

    Every other file receives the same private namespace table (`ns`) through
    the vararg passed by the client when the file is loaded.
------------------------------------------------------------------------------]]

local _, ns = ...

-- What each word after /omwparty does: { [word] = function(rest of the line) }.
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
-- Messages between modules
--------------------------------------------------------------------------------

--- Every message, with what goes along with it. Asking for one that is not here is an error: nobody would hear it.
ns.MESSAGES = setmetatable({
    MEMBER_JOINED = "OMW_MEMBER_JOINED", -- member, see Roster
    MEMBER_LEFT = "OMW_MEMBER_LEFT", -- member, which has no unit any more
    GROUP_STARTED = "OMW_GROUP_STARTED", -- the player is not alone any more, and every module has heard who joined
    GROUP_ENDED = "OMW_GROUP_ENDED", -- nobody else is in it, and every module has heard who left
    LEADER_CHANGED = "OMW_LEADER_CHANGED", -- somebody else leads the group: see Roster.leader
    SAMPLED = "OMW_SAMPLED", -- the Sampler looked at everybody
    DESTINATION_CHANGED = "OMW_DESTINATION_CHANGED", -- another dungeon, or another door of it: see Destination
    CHOICE_CHANGED = "OMW_CHOICE_CHANGED", -- the player chose where to go, or took it back: see Destination:GetChosen
    LEADER_CHOICE_CHANGED = "OMW_LEADER_CHOICE_CHANGED", -- the leader said what they chose: see Share
    FLIGHT_CHANGED = "OMW_FLIGHT_CHANGED", -- member who takes off, or of whom nobody knows it any more: see Flight
    MASTERS_CHANGED = "OMW_MASTERS_CHANGED", -- the player saw which flight masters they have: see Flight:GetMasters
    TELEPORT_CHANGED = "OMW_TELEPORT_CHANGED", -- member who uses one, or for whom it is over: see Teleport
    STONE_CHANGED = "OMW_STONE_CHANGED", -- the hearthstone of the player was used, or goes elsewhere: see Teleport
    GEAR_CHANGED = "OMW_GEAR_CHANGED", -- the one of the player is more worn, or repaired: see Gear
    OPTION_CHANGED = "OMW_OPTION_CHANGED", -- name of the one that the player changed: see Options
    WHISPERS_CHANGED = "OMW_WHISPERS_CHANGED", -- somebody else wrote, or it is known where they are: see Whispers
    PANEL_CHANGED = "OMW_PANEL_CHANGED", -- whether the panel is on the screen now
    STATUS_CHANGED = "OMW_STATUS_CHANGED", -- member, state, previous state: see Status. Nil for none
}, {
    __index = function(_, name)
        error("unknown message: " .. tostring(name), 2)
    end,
})

local messageHandlers = {}

--- Subscribes to a message of ns.MESSAGES.
--- @param handler fun(message: string, ...)
function ns:RegisterMessage(message, handler)
    messageHandlers[message] = messageHandlers[message] or {}
    table.insert(messageHandlers[message], handler)
end

--- Sends a message of ns.MESSAGES to every subscriber, in the order they subscribed.
function ns:SendMessage(message, ...)
    local handlers = messageHandlers[message] or {}
    for i = 1, #handlers do
        CallIsolated(handlers[i], message, ...)
    end
end

--------------------------------------------------------------------------------
-- Output
--------------------------------------------------------------------------------

local CHAT_PREFIX = "|cff4fc3f7OMW?|r "

--- Prints a message to the default chat frame, with the name of the addon.
function ns:Print(message)
    DEFAULT_CHAT_FRAME:AddMessage(CHAT_PREFIX .. message)
end
