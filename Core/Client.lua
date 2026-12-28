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

--- The name of the zone where a unit is, in the language of the game, or nil.
--- @param unit string
--- @return string|nil
function Client:GetZoneName(unit)
    local map = self:GetZone(unit)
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

--- Returns whether a unit is on a flight path. Nil if the game does not tell, and false for anybody who is far.
--- @param unit string
--- @return boolean|nil
function Client:IsOnTaxi(unit)
    return SafeBoolean(UnitOnTaxi(unit))
end
