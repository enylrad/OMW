--[[----------------------------------------------------------------------------
    OMW? - Estimate
    How long somebody needs to reach the doors, as a range and never as a number.

    The game does not say what another player has, so everything is calculated
    twice over the same world (see World):
      the soonest  with the best mount of their level, every flight master known
                   and no wait for a boat. A mage teleports to a capital
      the latest   on foot until level 60, with the flight masters that almost
                   anybody has, and a whole turn of waiting for each boat
    The second one is never better than the first in anything, so the range is
    always the right way round. What cannot be known at all, such as where their
    hearthstone goes, is not in the range.

    The way to the doors is looked for once for each way of traveling, and kept
    until the doors change.
------------------------------------------------------------------------------]]

local _, ns = ...

local Estimate = ns:NewModule("Estimate")

local MOUNT_LEVEL = 40
local FAST_MOUNT_LEVEL = 60
local FAST_CLASS_LEVEL = 20 -- of the ghost wolf, the aspect of the cheetah and the cat of a druid with talents
local TELEPORT_LEVEL = 20

-- Yards per second.
local ON_FOOT_SPEED = 7
local MOUNT_SPEED = 11.2
local FAST_MOUNT_SPEED = 14
local FAST_CLASS_SPEEDS = { SHAMAN = 9.8, DRUID = 9.8, HUNTER = 9.1 }

-- How much longer than a straight line the way on the ground is. Guesses, to be tuned with real groups.
local SOONEST_DETOUR = 1.15
local LATEST_DETOUR = 1.6

local SOONEST_FLIGHT = 1 / 1.2 -- with the perk of Forever that makes the flights 20 % faster
local LATEST_FLIGHT = 1

local TELEPORT_SECONDS = 10

--- The maps of the capitals. Almost everybody has their flight masters.
local CAPITALS = {
    Alliance = { 1453, 1455, 1457 }, -- Stormwind, Ironforge and Darnassus
    Horde = { 1454, 1456, 1458 }, -- Orgrimmar, Thunder Bluff and Undercity
}

local doors = {}
local soonestRoutes = {} -- { [faction] = { [speed] = routes } }
local latestRoutes = {} -- { [faction] = { [speed] = { [land] = routes } } }

--- The table inside of another one, which is made if it is not there.
local function Reach(parent, key)
    local child = parent[key]
    if not child then
        child = {}
        parent[key] = child
    end
    return child
end

--------------------------------------------------------------------------------
-- Ways of traveling
--------------------------------------------------------------------------------

local function GetSoonestSpeed(traveler)
    local level = traveler.level or FAST_MOUNT_LEVEL
    if level >= FAST_MOUNT_LEVEL then
        return FAST_MOUNT_SPEED
    elseif level >= MOUNT_LEVEL then
        return MOUNT_SPEED
    end
    return level >= FAST_CLASS_LEVEL and FAST_CLASS_SPEEDS[traveler.class] or ON_FOOT_SPEED
end

local function GetLatestSpeed(traveler)
    return (traveler.level or 0) >= FAST_MOUNT_LEVEL and MOUNT_SPEED or ON_FOOT_SPEED
end

--- The flight masters that almost anybody has when they are in a land and go to the doors.
local function GetCommonFlights(faction, land)
    local known = {}
    local function Know(place)
        known[place] = true
    end
    ns.World:ForEachFlight(land, Know)
    for _, capital in ipairs(CAPITALS[faction] or {}) do
        ns.World:ForEachFlight(capital, Know)
    end
    for _, door in ipairs(doors) do
        ns.World:ForEachFlight(door.land, Know)
    end
    return known
end

local function GetSoonestRoutes(traveler)
    local routes, speed = Reach(soonestRoutes, traveler.faction), GetSoonestSpeed(traveler)
    routes[speed] = routes[speed]
        or ns.World:FindRoutes(doors, {
            secondsPerYard = SOONEST_DETOUR / speed,
            flightFactor = SOONEST_FLIGHT,
            waitFactor = 0,
            faction = traveler.faction,
            knowsFlights = true,
        })
    return routes[speed]
end

local function GetLatestRoutes(traveler, land)
    local speed = GetLatestSpeed(traveler)
    local routes = Reach(Reach(latestRoutes, traveler.faction), speed)
    routes[land] = routes[land]
        or ns.World:FindRoutes(doors, {
            secondsPerYard = LATEST_DETOUR / speed,
            flightFactor = LATEST_FLIGHT,
            waitFactor = 1,
            faction = traveler.faction,
            known = GetCommonFlights(traveler.faction, land),
        })
    return routes[land]
end

--- Seconds for a mage who teleports to the best capital, or nil for who cannot. They arrive near its flight master.
local function GetTeleportSeconds(traveler, routes)
    if traveler.class ~= "MAGE" or (traveler.level or TELEPORT_LEVEL) < TELEPORT_LEVEL then
        return nil
    end
    if routes.teleport == nil then
        local best = math.huge
        for _, capital in ipairs(CAPITALS[traveler.faction] or {}) do
            ns.World:ForEachFlight(capital, function(place)
                best = math.min(best, routes.seconds[place] or math.huge)
            end)
        end
        routes.teleport = best < math.huge and best + TELEPORT_SECONDS
    end
    return routes.teleport or nil
end

--------------------------------------------------------------------------------
-- What the others ask
--------------------------------------------------------------------------------

--- Says where the group goes.
--- @param newDoors table[] { north, west, land }, in yards
function Estimate:SetDoors(newDoors)
    doors, soonestRoutes, latestRoutes = newDoors, {}, {}
end

--- Seconds to the nearest door from a point. Both are nil if there is no way that the addon knows of, and only the
--- latest if there is one, but not for anybody.
--- @param traveler table { faction, level, class }. The faction is "Alliance" or "Horde", and the class as the game
---   calls it in every language. Without the level or the class, the range is wider
--- @param land number see World:GetLand
--- @return number|nil soonest, number|nil latest
function Estimate:FromPoint(traveler, land, north, west)
    local routes = GetSoonestRoutes(traveler)
    local soonest = ns.World:GetSeconds(routes, land, north, west)
    local teleport = GetTeleportSeconds(traveler, routes)
    if teleport and teleport < (soonest or math.huge) then
        soonest = teleport
    end
    if soonest then
        return soonest, ns.World:GetSeconds(GetLatestRoutes(traveler, land), land, north, west)
    end
end
