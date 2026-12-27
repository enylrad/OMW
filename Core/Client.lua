--[[----------------------------------------------------------------------------
    OMW? - Client
    What the game says about a player, as a clean value or nil.

    The game answers nil for what it does not know, and may answer a secret
    value: one that raises an error on any arithmetic, comparison, concatenation
    or use as a table key. No other file reads the game about somebody.
------------------------------------------------------------------------------]]

local _, ns = ...

local Client = ns:NewModule("Client")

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
