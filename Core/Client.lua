--[[----------------------------------------------------------------------------
    OMW? - Client
    What the game says about a player, as a clean value or nil.

    The game answers nil for what it does not know, and may answer a secret
    value: one that raises an error on any arithmetic, comparison, concatenation
    or use as a table key. No other file reads the game about somebody.
------------------------------------------------------------------------------]]

local _, ns = ...

local Client = ns:NewModule("Client")

local FACTIONS = { Alliance = true, Horde = true }

local HEARTHSTONE = 6948 -- item
local GLOBAL_COOLDOWN = 1.5 -- seconds. Every spell makes everything wait that long, also the hearthstone

--- Returns true when the value is a secret one, which nothing may look into.
function ns.IsSecret(value)
    return issecretvalue(value) == true
end

--- Returns the value when it is a plain number, or nil.
local function SafeNumber(value)
    if ns.IsSecret(value) or type(value) ~= "number" then
        return nil
    end
    return value
end

--- Returns true when there is somebody in a unit, also if the game does not tell who.
--- @param unit string
--- @return boolean
function Client:Exists(unit)
    return UnitExists(unit) == true
end

--- Where a unit is, in yards: how far north and west in its continent, and which one. Nil if any part is not known.
--- @param unit string
--- @return number|nil north, number|nil west, number|nil continent
function Client:GetPosition(unit)
    local north, west, _, continent = UnitPosition(unit)
    north, west, continent = SafeNumber(north), SafeNumber(west), SafeNumber(continent)
    if north and west and continent then
        return north, west, continent
    end
end

--- Where the player looks, or nil if the game does not say it, as inside of a dungeon.
--- @return number|nil facing radians from the north to the left
function Client:GetFacing()
    return SafeNumber(GetPlayerFacing())
end

--- The map of the zone where a unit is, or nil.
--- @param unit string
--- @return number|nil uiMapID
function Client:GetZone(unit)
    return SafeNumber(C_Map.GetBestMapForUnit(unit))
end

--- The map of the dungeon where the player is, or nil if they are not in one.
--- @return number|nil
function Client:GetDungeon()
    local _, kind, _, _, _, _, _, map = GetInstanceInfo()
    return not ns.IsSecret(kind) and kind == "party" and SafeNumber(map) or nil
end

local zoneNames = {} -- of each map: the game makes a new table each time it is asked

--- The name of a zone, in the language of the game, or nil.
--- @param map number|nil see Client:GetZone
--- @return string|nil
function Client:GetZoneName(map)
    if map and not zoneNames[map] then
        local info = C_Map.GetMapInfo(map)
        zoneNames[map] = info and info.name
    end
    return map and zoneNames[map]
end

--- The class of a unit as the game calls it in every language, such as "MAGE", or nil.
--- @param unit string
--- @return string|nil
function Client:GetClass(unit)
    local _, class = UnitClass(unit)
    return not ns.IsSecret(class) and class or nil
end

--- The number that the game gives to the class of a unit, or nil.
--- @param unit string
--- @return number|nil
function Client:GetClassNumber(unit)
    local _, _, number = UnitClass(unit)
    return SafeNumber(number)
end

--- The number that the game gives to the race of a unit, or nil. The two kinds of Skyborne only differ in it.
--- @param unit string
--- @return number|nil
function Client:GetRaceNumber(unit)
    local _, _, number = UnitRace(unit)
    return SafeNumber(number)
end

--- The level of a unit, or nil if the game does not tell: for who is far it can say zero, or less.
--- @param unit string
--- @return number|nil
function Client:GetLevel(unit)
    local level = SafeNumber(UnitLevel(unit))
    return level and level > 0 and level or nil
end

--- The side of a unit, "Alliance" or "Horde", or nil.
--- @param unit string
--- @return string|nil
function Client:GetFaction(unit)
    local faction = UnitFactionGroup(unit)
    return not ns.IsSecret(faction) and FACTIONS[faction] and faction or nil
end

--- The name of a unit as the game gives it, in two parts. Nil if there is nobody, or while the game does not know who
--- it is, which it tells with a word of its own instead of a name. Either part may be secret: ns.Names looks at that.
--- @param unit string
--- @return string|nil name, string|nil surname
function Client:GetName(unit)
    local name, surname = UnitName(unit)
    if not ns.IsSecret(name) and name == UNKNOWNOBJECT then
        return nil
    end
    return name, surname
end

--- True or false as the game says it, or nil if it is secret.
local function SafeBoolean(value)
    if ns.IsSecret(value) then
        return nil
    end
    return value == true
end

--- Returns the value when it is a text with something in it, or nil.
local function SafeText(value)
    if ns.IsSecret(value) or type(value) ~= "string" or value == "" then
        return nil
    end
    return value
end

--- Returns the value when it is a table that can be read, or an empty one.
local function SafeTable(value)
    return not ns.IsSecret(value) and type(value) == "table" and value or {}
end

--- How much is left of what the player wears in a slot, and how much it had. Nil if there is nothing, or it cannot
--- break.
--- @param slot number from INVSLOT_FIRST_EQUIPPED to INVSLOT_LAST_EQUIPPED
--- @return number|nil current, number|nil maximum
function Client:GetDurability(slot)
    local current, maximum = GetInventoryItemDurability(slot)
    current, maximum = SafeNumber(current), SafeNumber(maximum)
    if current and maximum and maximum > 0 then
        return current, maximum
    end
end

--- The name of the place where the inn of the player is, in the language of the game, or nil.
--- @return string|nil
function Client:GetHome()
    return SafeText(GetBindLocation())
end

--- Seconds until the player can use their hearthstone, and 0 when it is ready. Nil if they carry none, or if the game
--- does not tell.
--- @return number|nil
function Client:GetHearthstoneWait()
    local count = SafeNumber(C_Item.GetItemCount(HEARTHSTONE))
    local startedAt, duration = C_Container.GetItemCooldown(HEARTHSTONE)
    startedAt, duration = SafeNumber(startedAt), SafeNumber(duration)
    if not count or count == 0 or not startedAt or not duration then
        return nil
    elseif duration <= GLOBAL_COOLDOWN then
        return 0
    end
    return math.max(0, startedAt + duration - GetTime())
end

--- The name of a place, which is a zone or a part of one, in the language of the game. Nil if there is none.
--- @param area number the one of the game
--- @return string|nil
function Client:GetAreaName(area)
    return SafeText(C_Map.GetAreaInfo(area))
end

--- What a listing of the finder says, or nil if it tells nothing of use: it was taken away, it is the one of the
--- player, or it is secret, as the game makes them inside of a dungeon.
--- @param result number the one of the finder
--- @return table|nil activities the numbers of what it is for
--- @return table|nil leader { level, class, area }: see Client:GetLevel and Client:GetClass. The area is the name of
---   where they are, in the language of the game, and nobody tells the one of the rest of the group
function Client:GetListing(result)
    local info = SafeTable(C_LFGList.GetSearchResultInfo(result))
    local isThere = SafeBoolean(info.isDelisted) == false and SafeBoolean(info.hasSelf) == false
    if not isThere then
        return nil
    end
    local activities = {}
    for _, activity in ipairs(SafeTable(info.activityIDs)) do
        activities[#activities + 1] = SafeNumber(activity)
    end
    local leader = SafeTable(C_LFGList.GetSearchResultLeaderInfo(result))
    local level = SafeNumber(leader.level)
    return activities,
        {
            level = level and level > 0 and level or nil,
            class = SafeText(leader.classFilename),
            area = SafeText(leader.areaName),
        }
end

--- The numbers of the listings that the finder found the last time, or an empty table.
--- @return number[]
function Client:GetListings()
    local _, results = C_LFGList.GetSearchResults()
    return SafeTable(results)
end

--- The name of who leads a listing, as the game gives it. It may be secret: ns.Names looks at that.
--- @param result number the one of the finder
--- @return string|nil
function Client:GetListingLeader(result)
    return SafeTable(C_LFGList.GetSearchResultInfo(result)).leaderName
end

--- What the game knows of who wrote to the player: nothing about where they are.
--- @param guid any as the message brings it
--- @return string|nil class, number|nil level see Client:GetClass and Client:GetLevel
function Client:GetWriter(guid)
    if not SafeText(guid) then
        return nil
    end
    local _, class, _, _, _, _, _, level = GetPlayerInfoByGUID(guid)
    level = SafeNumber(level)
    return SafeText(class), level and level > 0 and level or nil
end

--- What finds a text that the game wrote with a format, and the values it was written with. A language can give them in
--- another order ("%2$s"), and Russian asks the game to change the ending of some ("|3-6(%4$s)"): those are found with
--- that mark or without it, as nobody knows if the chat brings it.
--- @param format string with "%s" and "%d", all of them with a position or none
--- @return table reader { pattern, places }: places has, for each value of the format, which one of the found is
local function CreateReader(format)
    local places, count = {}, 0
    local pattern = format
        :gsub("|3%-%d%((%%%d%$s)%)", "%1")
        :gsub("[%^%$%(%)%.%[%]%*%+%-%?]", "%%%0")
        :gsub("%%(%d*)%%?%$?([sd])", function(position, kind)
            count = count + 1
            places[tonumber(position) or count] = count
            return kind == "d" and "(%d+)" or "(.-)"
        end)
    return { pattern = "^" .. pattern .. "$", places = places }
end

-- How the game writes each player of a /who in the chat, with the name first and where they are last. The one with a
-- guild goes first: the other would read a part of the guild as the zone.
local whoReaders = { CreateReader(WHO_LIST_GUILD_FORMAT), CreateReader(WHO_LIST_FORMAT) }

--- What a line of the game in the chat says of a player, when it answers a /who. Nil if it says anything else.
--- @param text any
--- @return string|nil name, string|nil area where they are, in the language of the game
function Client:ReadWhoLine(text)
    text = SafeText(text)
    for _, reader in ipairs(text and whoReaders or {}) do
        local found, places = { text:match(reader.pattern) }, reader.places
        if found[1] then
            return found[places[1]], SafeText(found[places[#places]])
        end
    end
end

local MARK_FACTOR, MARK_LIMIT = 31, 2 ^ 31 - 1 -- two primes, and small enough for the numbers of Lua to stay exact

--- A number that tells the character of the player from any other, also from a deleted one with the same name. It is
--- made of the identifier that the game gives to each one, which cannot be read back from it. Nil if the game does not
--- tell it.
--- @return number|nil
function Client:GetOwnMark()
    local guid = SafeText(UnitGUID("player"))
    local mark = 0
    for i = 1, guid and #guid or 0 do
        mark = (mark * MARK_FACTOR + guid:byte(i)) % MARK_LIMIT
    end
    return guid and mark or nil
end

--- What the last /who found when its answer went to the window of the game, and not to the chat.
--- @return table[] players { name, area }: the name as the game gives it, for ns.Names
function Client:GetWhoResults()
    local players = {}
    for i = 1, SafeNumber(C_FriendList.GetNumWhoResults()) or 0 do
        local found = SafeTable(C_FriendList.GetWhoInfo(i))
        players[i] = { name = found.fullName, area = SafeText(found.area) }
    end
    return players
end

--- Returns whether a unit leads the group. False without one, and also when the game hides it.
--- @return boolean
function Client:IsLeader(unit)
    return SafeBoolean(UnitIsGroupLeader(unit)) == true
end

--- Returns whether a unit is online. Nil if the game does not tell.
--- @param unit string
--- @return boolean|nil
function Client:IsConnected(unit)
    return SafeBoolean(UnitIsConnected(unit))
end

--- Returns whether a unit is dead or a ghost. Nil if the game does not tell.
--- @param unit string
--- @return boolean|nil
function Client:IsDead(unit)
    return SafeBoolean(UnitIsDeadOrGhost(unit))
end

--- Returns whether the player has learned a spell. False too if the game does not tell.
--- @param spell number
--- @return boolean
function Client:KnowsSpell(spell)
    return SafeBoolean(C_SpellBook.IsSpellKnown(spell)) == true
end

--- Returns whether a unit is on a flight path. Nil if the game does not tell, and false for anybody who is far.
--- @param unit string
--- @return boolean|nil
function Client:IsOnTaxi(unit)
    return SafeBoolean(UnitOnTaxi(unit))
end
