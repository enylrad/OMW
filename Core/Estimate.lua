--[[----------------------------------------------------------------------------
    OMW? - Estimate
    How long somebody needs to reach the doors, as a range and never as a number.

    The game does not say what another player has, so everything is calculated
    twice over the same world (see World):
      the soonest  with the best mount of their level, every flight master known
                   and no wait for a boat. A mage and a druid use the teleports
                   of their level
      the latest   on foot until level 60, with the flight masters that almost
                   anybody has, and a whole turn of waiting for each boat
    The second one is never better than the first in anything, so the range is
    always the right way round. What cannot be known at all, such as where their
    hearthstone goes, is not in the range.

    Of who is far the game tells only the zone. The soonest is then the one from
    its best place, and the latest from the worst.

    The way to the doors is looked for once for each way of traveling, and kept
    until the doors change. After that, looking at the group creates no table.
------------------------------------------------------------------------------]]

local _, ns = ...

local Estimate = ns:NewModule("Estimate")

local MOUNT_LEVEL = 40
local FAST_MOUNT_LEVEL = 60
local FAST_CLASS_LEVEL = 20 -- of the ghost wolf, the aspect of the cheetah and the cat of a druid with talents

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
local LATE_LANDING_SECONDS = 30 -- after this, the flight goes another way and nobody knows how long it takes

local TELEPORT_SECONDS = 10

-- From this level nobody is afraid of the monsters of a shortcut. There is only one, from Dalaran. A guess.
local SHORTCUT_LEVEL = 30

-- Somebody has the flight masters of the zones whose level they passed by this much. The one of level 40 that was seen
-- had all of them up to 36, and none from 41.
local FLIGHT_LEVELS = 5
local NOWHERE = 0 -- the land of who is where every flight master is one that they had already
local NO_LANDS = "" -- the key of who was seen in no land with a flight master

local UNKNOWN_CLASS = "UNKNOWN" -- while the game does not tell the one of somebody

local SECONDS_PER_MINUTE = 60

-- What a range is told with, in minutes. A range always grows to the nearest of these.
local STEPS = { 0, 1, 2, 3, 5, 10, 15, 20, 30, 40, 60, 90 }

-- When the latest says nothing useful, only the soonest is told, as in "10+ min".
local LONGEST_MINUTES = 40
local WIDE_TIMES = 3 -- the latest is this many times the soonest
local WIDE_MINUTES = 10 -- and longer than this: from one to five minutes is wide, but it helps

local NEAR_MINUTES = 10

local FOLLOW_DISTANCE = 200 -- yards that the player moves before the way to them is looked for again

-- A range has to be seen this many times in a row before it takes the place of the one that is told.
local SAMPLES_TO_CHANGE = 3

--- While somebody is carried, their place says nothing of how long they need: it matters where they will get off.
local IS_CARRIED = { FLYING = true, ON_BOAT = true, ON_ZEPPELIN = true }

-- Which way of calculating wrote an entry of the debug log. It is one more with each change of what is told, so that
-- how often it was right is not measured over two of them.
local MODEL = 1

local memories = {} -- { [member] = memory }, see NewMemory

--- Somewhere to go to, with the ways that were already looked for.
--- @param doors table[] { north, west, continent, land }, in yards
--- @return table goal for the functions that take one
function Estimate:NewGoal(doors)
    return {
        doors = doors,
        soonest = {}, -- { [faction] = { [class] = { [speed] = routes } } }
        latest = {}, -- { [faction] = { [flights] = { [seen] = { [land] = { known, byShortcuts } } } } }, see GetWays
        flights = {}, -- { [level] = { places, count } }, see GetFlightsUpTo
    }
end

local playerGoal -- the player, where they were when it was made, or nil
local groupGoal = Estimate:NewGoal({}) -- the one of the group, and of whatever is asked without saying which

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

--- The flight masters that almost anybody of a level has, and how many they are: the ones of a level are always among
--- the ones of a higher one, so two levels with as many have the same.
local function GetFlightsUpTo(goal, level)
    local flights = goal.flights[level]
    if not flights then
        flights = { places = {}, count = 0 }
        goal.flights[level] = flights
        ns.World:ForEachFlightUpTo(level - FLIGHT_LEVELS, function(place)
            flights.places[place], flights.count = true, flights.count + 1
        end)
    end
    return flights
end

--- The flight masters that somebody has at least, and the routes that were already found with them: the ones of their
--- level, of the capitals, of the lands where they were seen and of the one where they are.
local function GetWays(goal, traveler, land)
    local flights = GetFlightsUpTo(goal, traveler.level or 0)
    local seen = traveler.seen
    local ofLands = Reach(Reach(Reach(goal.latest, traveler.faction), flights.count), seen and seen.key or NO_LANDS)
    if ofLands[land] then
        return ofLands[land]
    end

    local known, isNew = {}, false
    local function Know(place)
        isNew = isNew or not known[place]
        known[place] = true
    end
    for place in pairs(flights.places) do
        Know(place)
    end
    for _, capital in ipairs(ns.World.CAPITALS[traveler.faction] or {}) do
        ns.World:ForEachFlight(capital, Know)
    end
    for _, seenLand in ipairs(seen and seen.lands or {}) do
        ns.World:ForEachFlight(seenLand, Know)
    end
    isNew = false
    ns.World:ForEachFlight(land, Know)
    local ways = not isNew and ofLands[NOWHERE] or { known = known, byShortcuts = {} }
    ofLands[isNew and land or NOWHERE], ofLands[land] = ways, ways
    return ways
end

local function GetSoonestRoutes(goal, traveler)
    local routes = Reach(Reach(goal.soonest, traveler.faction), traveler.class or UNKNOWN_CLASS)
    local speed = GetSoonestSpeed(traveler)
    routes[speed] = routes[speed]
        or ns.World:FindRoutes(goal.doors, {
            secondsPerYard = SOONEST_DETOUR / speed,
            flightFactor = SOONEST_FLIGHT,
            waitFactor = 0,
            faction = traveler.faction,
            class = traveler.class,
            takesShortcuts = true,
            knowsFlights = true,
        })
    return routes[speed]
end

local function GetLatestRoutes(goal, traveler, land)
    local speed, takesShortcuts = GetLatestSpeed(traveler), (traveler.level or 0) >= SHORTCUT_LEVEL
    local ways = GetWays(goal, traveler, land)
    local bySpeed = Reach(ways.byShortcuts, takesShortcuts)
    bySpeed[speed] = bySpeed[speed]
        or ns.World:FindRoutes(goal.doors, {
            secondsPerYard = LATEST_DETOUR / speed,
            flightFactor = LATEST_FLIGHT,
            waitFactor = 1,
            faction = traveler.faction,
            takesShortcuts = takesShortcuts,
            known = ways.known,
        })
    return bySpeed[speed]
end

--- The soonest of two ways, where nil is no way.
local function GetSooner(seconds, other)
    return seconds and other and math.min(seconds, other) or seconds or other
end

--- Returns whether somebody can have learned a teleport. Of who has no known level, it is supposed that they have.
local function CanLearn(traveler, teleport)
    return teleport.class == traveler.class
        and (not teleport.faction or teleport.faction == traveler.faction)
        and (not traveler.level or traveler.level >= teleport.level)
end

--- Seconds for who uses the best of the teleports of their class and level, or nil if they have none.
local function GetTeleportSeconds(traveler, routes)
    local best
    for _, teleport in ipairs(ns.Teleport.LEARNED) do
        if CanLearn(traveler, teleport) then
            best = GetSooner(best, ns.World:GetSeconds(routes, teleport.land, teleport.north, teleport.west))
        end
    end
    return best and best + TELEPORT_SECONDS
end

--------------------------------------------------------------------------------
-- Telling it
--------------------------------------------------------------------------------

--- What is told of a member, and what was seen since that is not told yet.
local function NewMemory()
    return { traveler = {}, soonest = false, latest = false, timesSeen = 0 }
end

local function Forget(memory)
    memory.soonest, memory.latest, memory.timesSeen = false, false, 0
end

--- The highest step that is not above some minutes.
local function StepDown(minutes)
    local found = STEPS[1]
    for i = 2, #STEPS do
        found = STEPS[i] <= minutes and STEPS[i] or found
    end
    return found
end

--- The lowest step above some minutes.
local function StepUp(minutes)
    for i = 1, #STEPS do
        if STEPS[i] > minutes then
            return STEPS[i]
        end
    end
end

--- A range as it is told, in minutes: it never seems more exact than it is.
--- @param soonest number seconds
--- @param latest number|nil seconds
--- @return number soonest, number|nil latest nil when it can be much more
function Estimate:Round(soonest, latest)
    soonest, latest = soonest / SECONDS_PER_MINUTE, latest and latest / SECONDS_PER_MINUTE
    local isWide = latest and latest > WIDE_MINUTES and latest >= soonest * WIDE_TIMES
    local isTold = latest and latest < LONGEST_MINUTES and not isWide
    return StepDown(soonest), isTold and StepUp(latest) or nil
end

--------------------------------------------------------------------------------
-- What the others ask
--------------------------------------------------------------------------------

--- Says where the group goes.
--- @param doors table[] see Estimate:NewGoal
function Estimate:SetDoors(doors)
    self:SetGoal(self:NewGoal(doors))
end

--- The same, with a goal that is made already.
function Estimate:SetGoal(goal)
    groupGoal = goal
    for _, memory in pairs(memories) do
        Forget(memory)
    end
end

--- The player as somewhere to go to. It is the same goal while they stay near the place where they were it.
--- @return table|nil goal nil if the game does not say where they are
function Estimate:GetPlayerGoal()
    local north, west, continent = ns.Client:GetPosition("player")
    if not north then
        return nil
    end
    local place = playerGoal and playerGoal.doors[1]
    local known = place and ns.World:GetZone(place.land)
    local zone = ns.World:KeepZone(known, ns.Client:GetZone("player"), north, west, continent)
    local land = ns.World:GetLand(zone, north, west)
    local isSame = place and place.land == land and place.continent == continent
    if not isSame or math.sqrt((north - place.north) ^ 2 + (west - place.west) ^ 2) >= FOLLOW_DISTANCE then
        playerGoal = self:NewGoal({ { north = north, west = west, continent = continent, land = land } })
    end
    return playerGoal
end

--- Seconds to the nearest door from a point. Both are nil if there is no way that the addon knows of, and only the
--- latest if there is one, but not for anybody.
--- @param traveler table { faction, level, class, seen }. The faction is "Alliance" or "Horde", and the class as the
---   game calls it in every language. Without the level or the class, the range is wider. Seen is only of the group:
---   see NoteLand
--- @param land number see World:GetLand
--- @return number|nil soonest, number|nil latest
function Estimate:FromPoint(traveler, land, north, west)
    local routes = GetSoonestRoutes(groupGoal, traveler)
    local soonest = ns.World:GetSeconds(routes, land, north, west)
    soonest = GetSooner(soonest, GetTeleportSeconds(traveler, routes))
    if soonest then
        return soonest, ns.World:GetSeconds(GetLatestRoutes(groupGoal, traveler, land), land, north, west)
    end
end

--- The same for who is only known to be in a zone.
--- @param traveler table see Estimate:FromPoint
--- @param zone number the map of the zone
--- @param goal table|nil the one of the group when there is none
--- @return number|nil soonest, number|nil latest
function Estimate:FromZone(traveler, zone, goal)
    goal = goal or groupGoal
    local routes = GetSoonestRoutes(goal, traveler)
    local soonest = GetSooner(ns.World:GetZoneSeconds(routes, zone), GetTeleportSeconds(traveler, routes))
    if soonest then
        local _, latest = ns.World:GetZoneSeconds(GetLatestRoutes(goal, traveler, zone), zone)
        return soonest, latest
    end
end

--- The same for who flies and is known to go to a flight master.
--- @param traveler table see Estimate:FromPoint
--- @param to number the flight master, as the game numbers it
--- @param from number|nil the one where they took off
--- @param elapsed number seconds since then
--- @return number|nil soonest, number|nil latest
function Estimate:FromFlight(traveler, to, from, elapsed)
    local land, north, west = ns.World:GetFlightMaster(to)
    if not land then
        return nil
    end
    local soonest, latest = self:FromPoint(traveler, land, north, west)
    local flight = ns.World:GetFlightSeconds(from, to)
    if not soonest or not flight then
        return soonest, nil
    end
    local left = flight * LATEST_FLIGHT + LATE_LANDING_SECONDS - elapsed
    soonest = soonest + math.max(0, flight * SOONEST_FLIGHT - elapsed)
    return soonest, latest and left >= 0 and latest + left or nil
end

--- The same for who is carried and nobody knows where to. The soonest is from the best of the places where they can be
--- going, and there is a latest only when it is one.
--- @param traveler table see Estimate:FromPoint
--- @param isFlight boolean false in a boat or a zeppelin
--- @param from number|nil the place of World where they left from
--- @param elapsed number|nil seconds since then
--- @param north number where they are, and west and the continent too
--- @return number|nil soonest, number|nil latest
function Estimate:FromRide(traveler, isFlight, from, elapsed, north, west, continent)
    local routes = GetSoonestRoutes(groupGoal, traveler)
    local soonest, only, left = ns.World:GetRideSeconds(routes, isFlight, from, elapsed, north, west)
    if only then
        local _, latest = self:FromPoint(traveler, ns.World:GetPlace(only))
        return soonest, latest and latest + left + (isFlight and LATE_LANDING_SECONDS or 0) or nil
    elseif soonest or not isFlight then
        return soonest, nil
    end
    return ns.World:GetFlyingSeconds(routes, continent, north, west), nil
end

--- How far a zone is from the doors, in a word: "SAME_ZONE", "NEAR", "FAR" or "OTHER_CONTINENT". Nil if nobody knows.
--- @param zone number
--- @param latest number|nil seconds from there, see Estimate:FromZone
--- @param goal table|nil the one of the group when there is none
--- @return string|nil
function Estimate:GetNearness(zone, latest, goal)
    local doors = (goal or groupGoal).doors
    local continent, isOther = ns.World:GetContinent(zone), true
    if not continent or #doors == 0 then
        return nil
    end
    for i = 1, #doors do
        if ns.World:GetZone(doors[i].land) == zone then
            return "SAME_ZONE"
        end
        isOther = isOther and doors[i].continent ~= continent
    end
    if isOther then
        return "OTHER_CONTINENT"
    end
    return latest and latest <= NEAR_MINUTES * SECONDS_PER_MINUTE and "NEAR" or "FAR"
end

--- How many yards a member got closer to where their journey goes on, see World:GetApproach. Nil if nobody knows where
--- the group goes, or how to get there.
--- @param north number where they were, and west too
--- @param toNorth number where they are, and toWest too
--- @return number|nil
function Estimate:GetApproach(member, north, west, toNorth, toWest)
    local memory, zone = memories[member], ns.Sampler:GetZone(member)
    local isDoor = member.isPlayer and ns.Destination.isToPlayer
    if not zone or isDoor or not memory or not memory.traveler.faction then
        return nil
    elseif groupGoal == playerGoal and not ns.Destination.name then -- nobody said that they were coming
        return nil
    end
    local land = ns.World:GetLand(zone, toNorth, toWest)
    return ns.World:GetApproach(GetSoonestRoutes(groupGoal, memory.traveler), land, north, west, toNorth, toWest)
end

--- How long a member of the group needs, in minutes: from the first to the second one, or that long and maybe much more
--- if there is only the first. Nil if nobody can tell.
--- @return number|nil soonest, number|nil latest
function Estimate:Get(member)
    local memory = memories[member]
    if memory then
        return memory.soonest or nil, memory.latest or nil
    end
end

--------------------------------------------------------------------------------
-- The group
--------------------------------------------------------------------------------

--- Notes how a member travels. What the game does not tell now stays as it was.
local function UpdateTraveler(traveler, unit)
    traveler.level = ns.Client:GetLevel(unit) or traveler.level
    traveler.class = ns.Client:GetClass(unit) or traveler.class
    traveler.faction = ns.Client:GetFaction(unit) or traveler.faction or ns.Client:GetFaction("player")
end

--- Notes that a member was in a land on foot: they have its flight master from now on. Without it, the latest of
--- somebody would grow as they cross to the next zone.
local function NoteLand(traveler, land)
    local seen = traveler.seen
    for i = 1, seen and #seen.lands or 0 do
        if seen.lands[i] == land then
            return
        end
    end
    local lands = { land }
    for i = 1, seen and #seen.lands or 0 do
        lands[i + 1] = seen.lands[i]
    end
    table.sort(lands)
    traveler.seen = { lands = lands, key = table.concat(lands, " ") }
end

--- The range of a member in seconds, from where the game says that they are, or from where they will land.
local function Calculate(member, traveler)
    local to, from, _, startedAt = ns.Flight:Get(member)
    if to and traveler.faction then
        return Estimate:FromFlight(traveler, to, from, GetTime() - startedAt)
    end
    local state, zone = ns.Status:Get(member), ns.Sampler:GetZone(member)
    local north, west, continent = ns.Sampler:GetPosition(member)
    if IS_CARRIED[state] and north and traveler.faction then
        local place, elapsed = ns.Status:GetRide(member)
        return Estimate:FromRide(traveler, state == "FLYING", place, elapsed, north, west, continent)
    elseif not zone or not traveler.faction or state == "TELEPORTING" then -- they will not leave from here
        return nil
    end
    if north and not ns.Sampler:GetLostTime(member) then
        local land = ns.World:GetLand(zone, north, west)
        NoteLand(traveler, land)
        return Estimate:FromPoint(traveler, land, north, west)
    end
    return Estimate:FromZone(traveler, zone)
end

--- Notes in the debug log what is told of a member from now on, to compare it with when they arrive. Nobody arrives to
--- the player, so then there is nothing to compare.
--- @param seconds number|nil the soonest before it was rounded
--- @param latestSeconds number|nil the latest, also when it is not told
local function Note(member, memory, seconds, latestSeconds)
    if ns.Destination.isToPlayer or not ns.Trace:IsOn() then
        return
    end
    ns.Trace:WriteMember(
        "RANGE",
        member,
        memory.soonest or nil,
        memory.latest or nil,
        seconds and math.floor(seconds),
        latestSeconds and math.floor(latestSeconds),
        ns.Destination:GetActivity(),
        memory.traveler.level,
        ns.Client:GetClassNumber(member.unit),
        ns.Sampler:GetZone(member),
        MODEL
    )
end

local function Update(member, memory)
    UpdateTraveler(memory.traveler, member.unit)
    local seconds, latestSeconds = Calculate(member, memory.traveler)
    local soonest, latest
    if seconds then
        soonest, latest = Estimate:Round(seconds, latestSeconds)
    end
    soonest, latest = soonest or false, latest or false
    if soonest == memory.soonest and latest == memory.latest then
        memory.timesSeen = 0
        return
    end
    memory.timesSeen = memory.timesSeen + 1
    if not memory.soonest or memory.timesSeen >= SAMPLES_TO_CHANGE then
        memory.soonest, memory.latest, memory.timesSeen = soonest, latest, 0
        Note(member, memory, seconds, latestSeconds)
    end
end

ns:RegisterMessage(ns.MESSAGES.MEMBER_JOINED, function(_, member)
    memories[member] = NewMemory()
end)

ns:RegisterMessage(ns.MESSAGES.MEMBER_LEFT, function(_, member)
    memories[member] = nil
end)

local function UpdateAll()
    if ns.Sampler.isBlind then
        return
    end
    for member, memory in pairs(memories) do
        Update(member, memory)
    end
end

-- The states have changed by then: Status loads before.
ns:RegisterMessage(ns.MESSAGES.SAMPLED, UpdateAll)
ns:RegisterMessage(ns.MESSAGES.DESTINATION_CHANGED, UpdateAll)
