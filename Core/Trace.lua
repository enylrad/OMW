--[[----------------------------------------------------------------------------
    OMW? - Trace
    The debug log: what the addon saw and decided, to find out later why it said
    what it said. It is off until the player turns it on with /omwparty debug.

    An entry is a line in OMWDB.debug, which the game writes to the disk on
    /reload and on logout: "<epoch seconds> <what> <who> <values...>".

    It never holds a name, a GUID or anything somebody typed. A player is P1,
    P2... in the order they appear, which only the memory can undo and which
    starts again on each login. A text is kept only if it is one of WORDS.
------------------------------------------------------------------------------]]

local _, ns = ...
local L = ns.L

local Trace = ns:NewModule("Trace")

local MAX_ENTRIES = 5000 -- about 250 KB on the disk. A guess: the journeys of some 20 groups
local SHOWN_ENTRIES = 10 -- lines that fit in the chat without scrolling

local ME, NOTHING, SECRET = "ME", "-", "<secret>"

-- The only texts that an entry keeps as they are. They are words of the addon: a new one is added here, and never one
-- that comes from the game or from another player.
local WORDS = {
    LOGIN = true, -- the character entered the game, or the interface was loaded again
    ON = true, -- the player turned the log on
    JOINED = true, -- the group has one more, with how many are in it now
    LEFT = true, -- the group has one less, with how many are in it now
    BLIND = true, -- the game does not say where the player is
    SIGHT = true, -- it says it again
    LOST = true, -- the game does not say where a member is
    FOUND = true, -- it says it again, with the seconds it did not
    JUMPED = true, -- a member appeared somewhere else, with the continent
    TOLD = true, -- the addon of a member said where they fly to, with the number of the flight master
    TOLD_TELEPORT = true, -- it said that they use the hearthstone or a teleport, with the number of the place
    TOLD_STONE = true, -- it said where their hearthstone goes, with the number of the place and the seconds until then
    TOLD_CHOICE = true, -- it said where they chose to go, with its kind and its number
    MASTERS = true, -- the player saw which flight masters they have, with how many of them they do
    TOLD_MASTERS = true, -- it said which flight masters they have, with how many of them they do
    TOLD_GEAR = true, -- it said how much is left of their gear, in percent
    LEARNED = true, -- the player went in through a door that was not known, with the map of the dungeon
    ENTERED = true, -- the player is in a dungeon, with its map and whether the group goes there
    DESTINATION = true, -- the group goes somewhere else, with the number of the dungeon in the finder
    USED = true, -- the player finished a hearthstone or a teleport, with the number of the spell
    WAY = true, -- where the player goes by: north, west, continent and zone. Never where somebody else is
    RANGE = true, -- what is told of how long a member needs has changed, see Estimate
    COST = true, -- what the addon takes: percent of the processor, and the other values of Cost:GetProcessor

    -- What a member is doing, see Status.
    OFFLINE = true,
    DEAD = true,
    INSIDE = true,
    MAYBE_INSIDE = true,
    FLYING = true,
    AT_DOOR = true,
    AT_STONE = true,
    NO_DATA = true,
    STOPPED = true,
    MOVING = true,
    ON_THE_WAY = true,
    ELSEWHERE = true,
    AT_DOCK = true,
    AT_ZEPPELIN = true,
    AT_FLIGHT_MASTER = true,
    ON_BOAT = true,
    ON_ZEPPELIN = true,
    TELEPORTING = true,
    NO_STATE = true, -- none of them any more
}

local aliases, aliasCount = {}, 0

--- How the log calls a player, from whatever tells them apart in this session, such as a name.
local function GetAlias(who)
    if ns.IsSecret(who) then
        return SECRET
    elseif who == nil then
        return NOTHING
    elseif who == "player" then
        return ME
    end
    if not aliases[who] then
        aliasCount = aliasCount + 1
        aliases[who] = "P" .. aliasCount
    end
    return aliases[who]
end

--- What an entry keeps of a value.
local function Describe(value)
    if ns.IsSecret(value) then
        return SECRET
    end
    local kind = type(value)
    if kind == "number" then
        return (value == math.floor(value) and "%.0f" or "%.2f"):format(value)
    elseif kind == "string" then
        return WORDS[value] and value or ("<text:%d>"):format(#value)
    elseif kind == "nil" then
        return NOTHING
    end
    return kind == "boolean" and tostring(value) or ("<%s>"):format(kind)
end

function Trace:OnInitialize()
    self.saved = ns.Database:Section("debug", { isOn = false, entries = {} })
end

function Trace:OnLogin()
    self:Write("LOGIN", "player")
end

--- Adds an entry, and forgets the oldest one when there are too many. It does nothing while the log is off.
--- @param what string one of WORDS
--- @param who any "player", or what tells another player apart. Nil when it is about nobody
--- @param ... any numbers, true or false, or more of WORDS
function Trace:Write(what, who, ...)
    local saved = self.saved
    if not saved or not saved.isOn then
        return
    end
    local parts = { Describe(time()), Describe(what), GetAlias(who) }
    for i = 1, select("#", ...) do
        parts[#parts + 1] = Describe((select(i, ...)))
    end
    local entries = saved.entries
    entries[#entries + 1] = table.concat(parts, " ")
    if #entries > MAX_ENTRIES then
        table.remove(entries, 1)
    end
end

--- Adds an entry about a member of the group, see Roster.
function Trace:WriteMember(what, member, ...)
    self:Write(what, member.isPlayer and "player" or member.key, ...)
end

function Trace:IsOn()
    return self.saved.isOn
end

--- Turns the log on or off. What it holds stays.
function Trace:SetOn(isOn)
    self.saved.isOn = isOn
    self:Write("ON", "player")
end

function ns.commands.debug()
    Trace:SetOn(not Trace:IsOn())
    ns:Print(Trace:IsOn() and L["DEBUG_ON"] or L["DEBUG_OFF"])
end

--- Shows what the addon takes and the last entries, or forgets them all with "clear".
function ns.commands.log(input)
    local entries = Trace.saved.entries
    if input == "clear" then
        Trace.saved.entries = {}
        ns:Print(L["LOG_CLEARED"])
        return
    end
    local share, peak = ns.Cost:GetProcessor()
    if share then
        ns:Print(L["LOG_COST"]:format(share, peak, ns.Cost:GetMemory()))
    end
    ns:Print(L["LOG_COUNT"]:format(#entries))
    for i = math.max(#entries - SHOWN_ENTRIES, 0) + 1, #entries do
        ns:Print(entries[i])
    end
end
