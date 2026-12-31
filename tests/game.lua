--[[----------------------------------------------------------------------------
    The game, as far as Core/ can see it: made-up answers for its API, and events
    that a test fires.

    A test changes the fields of `game` and then fires the event the client
    would send. An API that is not here is nil: add it when Core/ starts using
    it, with the answer the client of WoW: Forever gives. The order of the events
    of a real client is not in it.
------------------------------------------------------------------------------]]

local game = {
    locale = "enUS",
    chat = {}, -- lines printed in the chat
    unknownEvents = {}, -- names of events this client does not have
    now = 1800000000, -- an arbitrary moment, in epoch seconds
    SECRET = 7.25, -- stands for a secret value: one that raises an error on any use
    positions = {}, -- of each unit: { north, west, height, continent }
    zones = {}, -- map of each unit
    names = {}, -- of each unit: { name, surname }
    classes = {}, -- such as "MAGE"
    levels = {}, -- of each unit
    guid = nil, -- what the game identifies the character of the player with
    races = {}, -- the number of each one
    factions = {}, -- "Alliance", if it is not here
    gear = {}, -- what the player wears, by its slot: { how much is left, how much it had }, and empty if it never wears
    zoneNames = {}, -- of each map
    areas = {}, -- the name of each area, which is a zone or a part of one
    spells = {}, -- true for each one that the player has learned
    hearthstone = nil, -- of the player: { when it was used, the seconds that it takes }. Nil if they carry none
    home = "", -- the name of the area of the inn of the player
    parentMaps = {}, -- of each map, the one that has it
    offline = {}, -- true for each unit that is
    dead = {},
    taxi = {},
    flightMasters = {}, -- the ones in each map: { nodeID, name }
    flightMap = 1463, -- the number of the flight map that is open: this one is of the Eastern Kingdoms
    flights = nil, -- the flight masters of the flight map that is open: { nodeID, name, slotIndex, state }
    -- Of the group finder: { fullName, categoryID, groupFinderActivityGroupID, mapID, and the suggested levels }.
    activities = {},
    activityGroups = {}, -- the groups that the finder puts them in
    dungeonNames = {}, -- of the map of each one
    dungeon = nil, -- the map of the one where the player is, or nil
    results = {}, -- the listings that the finder shows, by their number: { info, leader }, as the game gives each
    writers = {}, -- who can write to the player, by their GUID: { name, class, level }
    isLeader = false,
    leader = nil, -- the unit of the other who leads the group, or SECRET when the game hides who does
    found = {}, -- who the last /who found, as the game gives each: { fullName, level, filename, area }
    listing = nil, -- the numbers of the activities that the group is listed for, or nil
    isMute = false, -- true for an account that cannot send them and is not told, and "refused" when it is told
    sent = {}, -- the messages for the addons of the others: { prefix, text, channel }
    party = 0, -- how many others are in the group
    isRaid = false,
}

--------------------------------------------------------------------------------
-- Events
--------------------------------------------------------------------------------

local errors = {}

--- What the addon hands its errors to. A test fails if one is left here.
function _G.geterrorhandler()
    return function(problem)
        errors[#errors + 1] = tostring(problem)
    end
end

--- Returns the errors the addon reported, and forgets them.
function game.takeErrors()
    local taken = errors
    errors = {}
    return taken
end

--- The one of the game hands its arguments to the function, unlike the one of Lua 5.1.
local callProtected = xpcall
function _G.xpcall(run, onError, ...)
    local count, arguments = select("#", ...), { ... }
    return callProtected(function()
        return run(unpack(arguments, 1, count))
    end, onError)
end

local frames, tickers = {}, {}

--- Sends an event to every frame that registered it.
function game.fire(event, ...)
    for _, frame in ipairs(frames) do
        if frame.events[event] and frame.onEvent then
            frame.onEvent(frame, event, ...)
        end
    end
end

--- Starts the game again: nothing of the addon that was loaded before hears an event. The saved variables stay.
function game.restart()
    frames, tickers = {}, {}
end

function _G.CreateFrame()
    local frame = { events = {} }
    function frame:RegisterEvent(event)
        self.events[event] = true
    end
    function frame:SetScript(script, handler)
        if script == "OnEvent" then
            self.onEvent = handler
        end
    end
    frames[#frames + 1] = frame
    return frame
end

--------------------------------------------------------------------------------
-- Client
--------------------------------------------------------------------------------

_G.SlashCmdList = {}
_G.DEFAULT_CHAT_FRAME = {
    AddMessage = function(_, text)
        game.chat[#game.chat + 1] = text
    end,
}

_G.C_EventUtils = {
    IsEventValid = function(event)
        return not game.unknownEvents[event]
    end,
}

function _G.GetLocale()
    return game.locale
end

function _G.time()
    return game.now
end

function _G.tContains(list, wanted)
    for _, value in pairs(list) do
        if value == wanted then
            return true
        end
    end
    return false
end

--- Seconds since the computer started, with decimals: only the difference between two of them means something.
function _G.GetTime()
    return game.now
end

function _G.issecretvalue(value)
    return value == game.SECRET
end

--------------------------------------------------------------------------------
-- Time
--------------------------------------------------------------------------------

_G.C_Timer = {
    NewTicker = function(seconds, onTick, times)
        local ticker = { every = seconds, next = game.now + seconds, left = times or math.huge, onTick = onTick }
        function ticker:Cancel()
            self.left = 0
        end
        tickers[#tickers + 1] = ticker
        return ticker
    end,
}

--- Lets time pass, a second at a time, and runs what was waiting for it.
function game.pass(seconds)
    for _ = 1, seconds do
        game.now = game.now + 1
        for _, ticker in ipairs(tickers) do
            if ticker.left > 0 and game.now >= ticker.next then
                ticker.left, ticker.next = ticker.left - 1, ticker.next + ticker.every
                ticker.onTick(ticker)
            end
        end
    end
end

--------------------------------------------------------------------------------
-- What the addons take
--------------------------------------------------------------------------------

-- { application, addons, addon, kilobytes }, where each of the first three is { [metric] = value }. Nil while the game
-- does not measure.
game.cost = nil

local measured = 0 -- the kilobytes, as they were when somebody asked the game to count them

_G.C_AddOnProfiler = {
    IsEnabled = function()
        return game.cost ~= nil
    end,
    GetApplicationMetric = function(metric)
        return game.cost.application[metric] or 0
    end,
    GetOverallMetric = function(metric)
        return game.cost.addons[metric] or 0
    end,
    GetAddOnMetric = function(name, metric)
        return name == "OMW" and game.cost.addon[metric] or 0
    end,
}

function _G.UpdateAddOnMemoryUsage()
    measured = game.cost.kilobytes
end

function _G.GetAddOnMemoryUsage(name)
    return name == "OMW" and measured or 0
end

--------------------------------------------------------------------------------
-- Messages between addons
--------------------------------------------------------------------------------

_G.C_ChatInfo = {
    RegisterAddonMessagePrefix = function()
        return 0
    end,
    SendAddonMessage = function(prefix, text, channel)
        game.sent[#game.sent + 1] = { prefix, text, channel }
        if game.isMute == "refused" then
            return 11
        elseif not game.isMute and game.names.player then -- the game gives it back to who sends it
            game.fire("CHAT_MSG_ADDON", prefix, text, channel, table.concat(game.names.player, " "))
        end
        return 0
    end,
}

--------------------------------------------------------------------------------
-- The group, and where a unit is
--------------------------------------------------------------------------------

function _G.UnitExists(unit)
    local place = tonumber(unit:match("^raid(%d+)$"))
    if place then
        return game.isRaid and place <= _G.GetNumGroupMembers()
    end
    return unit == "player" or (tonumber(unit:match("^party(%d)$")) or math.huge) <= game.party
end

-- As the client has them in English.
_G.WHO_LIST_FORMAT = "|Hplayer:%s|h[%s]|h: Level %d %s %s - %s"
_G.WHO_LIST_GUILD_FORMAT = "|Hplayer:%s|h[%s]|h: Level %d %s %s <%s> - %s"
_G.WHO_TAG_EXACT = "x-"
_G.Enum = {
    SocialWhoOrigin = { Item = 3 },
    AddOnProfilerMetric = { SessionAverageTime = 0, PeakTime = 4, CountTimeOver5Ms = 6, CountTimeOver50Ms = 8 },
}

_G.C_NameUtil = {
    ReplaceSurnameSeparatorWithLinkSeparator = function(name)
        return (name:gsub(" ", "-"))
    end,
}

--- What a /who found when it went to the window of the game. Asking is not here, so that a test which makes the addon
--- do it has to say so: see whispers_test.lua.
_G.C_FriendList = {
    GetNumWhoResults = function()
        return #game.found, #game.found
    end,
    GetWhoInfo = function(i)
        return game.found[i]
    end,
}

function _G.UnitIsGroupLeader(unit)
    if game.leader == game.SECRET then
        return game.SECRET
    end
    return unit == "player" and game.isLeader or unit == game.leader
end

--- Only what the addon reads of it: the class, the same in every language, and the level.
function _G.GetPlayerInfoByGUID(guid)
    local writer = game.writers[guid]
    if writer then
        return writer.class, writer.class, "", "", 2, writer.name, "", writer.level
    end
end

function _G.IsInRaid()
    return game.isRaid
end

function _G.GetNumGroupMembers()
    return game.party > 0 and game.party + 1 or 0
end

--- Only what the addon reads of it: the kind of place, and its map.
function _G.GetInstanceInfo()
    return "", game.dungeon and "party" or "none", 0, "", 0, 0, false, game.dungeon or 0
end

_G.UNKNOWNOBJECT = "Unknown" -- the name of somebody the client has not loaded yet

local CLASS_NUMBERS = { WARRIOR = 1, PRIEST = 5, MAGE = 8, DRUID = 11 }

--- The class in the language of the game, the same in all of them, and its number.
function _G.UnitClass(unit)
    return game.classes[unit], game.classes[unit], CLASS_NUMBERS[game.classes[unit]]
end

--- The race in the language of the player, the same in all of them, and its number. Nothing for who is not loaded.
function _G.UnitRace(unit)
    local race = game.races[unit]
    if race then
        return "Race", "Race", race
    end
end

--- Zero for who the client has not loaded.
function _G.UnitLevel(unit)
    return game.levels[unit] or 0
end

function _G.UnitGUID(unit)
    return unit == "player" and game.guid or nil
end

--- The side, and its name in the language of the game.
function _G.UnitFactionGroup(unit)
    local faction = game.factions[unit] or "Alliance"
    return faction, faction
end

function _G.UnitName(unit)
    return unpack(game.names[unit] or {}, 1, 2)
end

--- What the game says of a unit, true or false, from the ones for which it is true. A secret one stays secret.
local function Answer(units, unit)
    return units[unit] == game.SECRET and game.SECRET or units[unit] == true
end

function _G.UnitIsConnected(unit)
    local isOffline = Answer(game.offline, unit)
    return isOffline == game.SECRET and isOffline or not isOffline
end

function _G.UnitIsDeadOrGhost(unit)
    return Answer(game.dead, unit)
end

function _G.UnitOnTaxi(unit)
    return Answer(game.taxi, unit)
end

--- Radians from the north to the left. The game says nothing inside of a dungeon.
function _G.GetPlayerFacing()
    return game.facing
end

function _G.UnitPosition(unit)
    return unpack(game.positions[unit] or {}, 1, 4)
end

_G.C_Map = {
    GetAreaInfo = function(area)
        assert(area < 2 ^ 31, "the game has no such number")
        return game.areas[area]
    end,
    GetBestMapForUnit = function(unit)
        return game.zones[unit]
    end,
    GetMapInfo = function(map)
        return game.zoneNames[map]
            and { mapID = map, name = game.zoneNames[map], parentMapID = game.parentMaps[map] or 0 }
    end,
}

--- Asking for the unit of nobody is an error in the game, and not an empty answer.
local function RefuseNobody(holder, name)
    local ask = holder[name]
    holder[name] = function(unit)
        assert(type(unit) == "string", "bad argument #1 to '" .. name .. "'")
        return ask(unit)
    end
end
for _, name in ipairs({
    "UnitClass",
    "UnitFactionGroup",
    "UnitIsConnected",
    "UnitIsDeadOrGhost",
    "UnitLevel",
    "UnitName",
    "UnitOnTaxi",
    "UnitPosition",
    "UnitRace",
}) do
    RefuseNobody(_G, name)
end
RefuseNobody(_G.C_Map, "GetBestMapForUnit")

_G.INVSLOT_FIRST_EQUIPPED, _G.INVSLOT_LAST_EQUIPPED = 1, 19

function _G.GetInventoryItemDurability(slot)
    return unpack(game.gear[slot] or {}, 1, 2)
end

_G.C_SpellBook = {
    IsSpellKnown = function(spell)
        return game.spells[spell] == true
    end,
}

local HEARTHSTONE = 6948

_G.C_Item = {
    GetItemCount = function(item)
        return item == HEARTHSTONE and game.hearthstone and 1 or 0
    end,
}

_G.C_Container = {
    GetItemCooldown = function(item)
        if item == HEARTHSTONE and game.hearthstone then
            return game.hearthstone[1], game.hearthstone[2], 1
        end
        return 0, 0, 1
    end,
}

function _G.GetBindLocation()
    return game.home
end

--- The name of a dungeon from its map. Without one, the game says the zone of the player.
function _G.GetRealZoneText(map)
    return game.dungeonNames[map] or ""
end

function _G.GetTaxiMapID()
    return game.flights and game.flightMap or nil
end

_G.C_TaxiMap = {
    GetAllTaxiNodes = function(map)
        assert(map == game.flightMap, "it is not the map that is open")
        return game.flights
    end,
    GetTaxiNodesForMap = function(map)
        return game.flightMasters[map] or {}
    end,
}

--- They do nothing here. What the addon hooks to them runs when a test calls them.
function _G.TakeTaxiNode() end
function _G.TaxiRequestEarlyLanding() end

function _G.hooksecurefunc(name, hook)
    local original = assert(_G[name], name)
    _G[name] = function(...)
        original(...)
        hook(...)
    end
end

_G.C_LFGList = {
    GetActivityInfoTable = function(activity)
        return game.activities[activity]
    end,
    GetAvailableActivityGroups = function(category)
        assert(category, "the game needs a category")
        return game.activityGroups
    end,
    GetAvailableActivities = function(category, group)
        local found = {}
        for activity, info in pairs(game.activities) do
            if info.categoryID == category and (info.groupFinderActivityGroupID or 0) == group then
                found[#found + 1] = activity
            end
        end
        return found
    end,
    GetActiveEntryInfo = function()
        return game.listing and { activityIDs = game.listing }
    end,
    GetSearchResults = function()
        local results = {}
        for result in pairs(game.results) do
            results[#results + 1] = result
        end
        return #results, results
    end,
    GetSearchResultInfo = function(result)
        return game.results[result] and game.results[result].info
    end,
    GetSearchResultLeaderInfo = function(result)
        return game.results[result] and game.results[result].leader
    end,
}

-- The game has none of these, so code that uses one must fail here too.
for _, name in ipairs({ "debug", "dofile", "io", "loadfile", "module", "os", "package", "require" }) do
    _G[name] = nil
end

return game
