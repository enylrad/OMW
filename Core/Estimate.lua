--[[----------------------------------------------------------------------------
    OMW? - Estimate
    How long somebody needs to reach the doors, as a range and never as a number.

    The game does not say what another player has, so everything is calculated
    twice over the same world (see World):
      the soonest  on a good day: the best mount of their level, the flight
                   masters of the zones a bit above it too, and a short wait for
                   the boat
      the latest   on a bad day: the mount or the form that almost anybody of
                   their level has, the flight masters too, a long wait for each
                   boat and some time lost on the way
    It is a likely range, and not one that can never be wrong: with the best and
    the worst that can happen it was so wide that it said nothing. The second one
    is never better than the first in anything, so the range is always the right
    way round. A mage and a druid use the teleports of their level. Which flight
    masters somebody has is supposed only until they are known, see
    Flight:GetMasters: those are the same on both days. What cannot be
    known at all is not in the range. The hearthstone is not in it either: with it
    there is another range, told apart when it saves enough. See
    Estimate:GetWithStone.

    Of who is far the game tells only the zone. The soonest is then the one from
    its best place, and the latest from the worst.

    The way to the doors is looked for once for each way of traveling, and kept
    until the doors change. After that, looking at the group creates no table.
------------------------------------------------------------------------------]]

local _, ns = ...

local Estimate = ns:NewModule("Estimate")

local MOUNT_LEVEL = 40
local COMMON_MOUNT_LEVEL = 45 -- a few levels later almost anybody has paid for it. A guess
local FAST_MOUNT_LEVEL = 60

-- Yards per second.
local ON_FOOT_SPEED = 7
local MOUNT_SPEED = 11.2
local FAST_MOUNT_SPEED = 14

-- What each class travels as before it has a mount, the fastest first. The cat only runs with a talent, so on a bad day
-- a druid does not have it.
local FORMS = {
    SHAMAN = { { level = 20, speed = 9.8 } }, -- the ghost wolf
    DRUID = { { level = 30, speed = 9.8 }, { level = 20, speed = 9.1, isTalent = true } }, -- the travel form, the cat
    HUNTER = { { level = 20, speed = 9.1 } }, -- the aspect of the cheetah
}
local NO_FORMS = {}

-- The numbers that the game gives to the races that travel faster.
local TAUREN, WINDSHAPER = 6, 96

-- A tauren on foot gets faster and faster, up to 11.2 after two minutes and a half. This is what it comes to in some
-- 2600 yards, which are 4 minutes. Damage and stops take it away, so it is only of a good day.
local PLAINSRUNNING_SPEED = 10

-- A Windshaper goes 30 % faster for 30 seconds of every 120, on foot and mounted, for an hour after being near an
-- elemental convergence. Nobody knows who was.
local SKYSIGHT_FACTOR = 1.075

-- What a good day and a bad one are made of. The detour is how much longer than the shortest way on the ground somebody
-- walks, by the roads and around the monsters, and the wait how much of the longest one for a boat. Guesses that hold
-- the eight journeys that were timed, all of a druid of level 40, who walked 1.05 times the shortest way.
--
-- Of the flight masters, they have the ones of the zones up to so many levels over theirs. The one of level 40 that was
-- seen had all of them up to a zone of 36, and none from 41. Whoever made the effort of going further is an exception.
local GOOD_DAY = { detour = 1, wait = 0.25, flightLevels = 5 }
local BAD_DAY = { detour = 1.3, wait = 0.8, flightLevels = -5 }

-- What the player is guided by: between both, but only with the flight masters that almost anybody of their level has.
local USUAL_DAY = { detour = 1.15, wait = 0.5, flightLevels = -5 }

-- On a bad day somebody also sells, fights or looks at the map: this share of the way, up to so many seconds. Guesses.
local LOST_SHARE, LONGEST_LOST_SECONDS = 0.2, 180

local LATE_LANDING_SECONDS = 30 -- after this, the flight goes another way and nobody knows how long it takes

local TELEPORT_SECONDS = ns.Teleport.USE_SECONDS
local LONGEST_LOAD_SECONDS = 10 -- until they appear at the other place. It was 9 the time that it was seen
local COMMON_TELEPORT_LEVELS = 10 -- after learning a teleport, until it is supposed that they use it also on a bad day

-- With the hearthstone there is a range of its own when it is ready, or almost, and it saves this many seconds and this
-- share of the way. Guesses: for less, nobody spends what takes an hour to be ready again.
local LONGEST_STONE_WAIT = 300
local STONE_SAVED_SECONDS, STONE_SAVED_SHARE = 180, 0.25

-- From this level nobody is afraid of the monsters of a shortcut. There is only one, from Dalaran. A guess.
local SHORTCUT_LEVEL = 30

local NOWHERE = 0 -- the land of who is where every flight master is one that they had already
local NO_MASTERS = {} -- stands for the flight masters of who did not say which ones they have
local NO_LANDS = "" -- the key of who was seen in no land with a flight master

local UNKNOWN_CLASS = "UNKNOWN" -- while the game does not tell the one of somebody

local SECONDS_PER_MINUTE = 60

-- What a range is told with, in minutes. A range always grows to the nearest of these. A latest over the last one is
-- not told, and then there is only the soonest, as in "60+ min".
local STEPS = { 0, 1, 2, 3, 4, 5, 6, 8, 10, 12, 15, 20, 25, 30, 40, 50, 60, 75, 90 }

-- A range that is told only gets narrower when it is this much beyond a step. Without it, who stands where a step is
-- would have one range and another all the time.
local STEP_MARGIN = 1.1

local NEAR_MINUTES = 12

local FOLLOW_DISTANCE = 200 -- yards that the player moves before the way to them is looked for again

-- A range has to be seen this many times in a row before it takes the place of the one that is told.
local SAMPLES_TO_CHANGE = 3

--- While somebody is carried, their place says nothing of how long they need: it matters where they will get off.
local IS_CARRIED = { FLYING = true, ON_BOAT = true, ON_ZEPPELIN = true }

-- Which way of calculating wrote an entry of the debug log. It is one more with each change of what is told, so that
-- how often it was right is not measured over two of them.
local MODEL = 10

local memories = {} -- { [member] = memory }, see NewMemory

--- Somewhere to go to, with the ways that were already looked for.
--- @param doors table[] { north, west, continent, land }, in yards
--- @return table goal for the functions that take one
function Estimate:NewGoal(doors)
    return {
        doors = doors,
        -- By the flight masters that they are known to have, day, faction, class, how many they are supposed to have,
        -- lands where they were seen and land: see GetWays. A list that nobody has any more goes away with its ways.
        ways = setmetatable({}, { __mode = "k" }),
        flights = {}, -- { [day] = { [level] = { places, count } } }, see GetFlights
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

--- How fast somebody goes without a mount.
local function GetUnmountedSpeed(traveler, level, hasTalents)
    for _, form in ipairs(FORMS[traveler.class] or NO_FORMS) do
        if level >= form.level and (hasTalents or not form.isTalent) then
            return form.speed
        end
    end
    return ON_FOOT_SPEED
end

local function GetSoonestSpeed(traveler)
    local level = traveler.level or FAST_MOUNT_LEVEL
    local speed = GetUnmountedSpeed(traveler, level, true)
    if level >= FAST_MOUNT_LEVEL then
        speed = FAST_MOUNT_SPEED
    elseif level >= MOUNT_LEVEL then
        speed = MOUNT_SPEED
    elseif traveler.race == TAUREN then
        speed = PLAINSRUNNING_SPEED
    end
    return traveler.race == WINDSHAPER and speed * SKYSIGHT_FACTOR or speed
end

local function GetLatestSpeed(traveler)
    local level = traveler.level or 0
    if level >= COMMON_MOUNT_LEVEL then
        return MOUNT_SPEED
    end
    return GetUnmountedSpeed(traveler, level, false)
end

--- Returns whether somebody has a teleport. Of who has no known level, it is supposed that they have.
--- @param levels number|nil how many levels ago they could learn it at least
local function CanLearn(traveler, teleport, levels)
    return teleport.class == traveler.class
        and (not teleport.faction or teleport.faction == traveler.faction)
        and (not traveler.level or traveler.level >= teleport.level + (levels or 0))
end

--- Returns whether almost anybody like them has a teleport, and uses it.
local function HasCommonTeleport(traveler, teleport)
    return traveler.level ~= nil and CanLearn(traveler, teleport, COMMON_TELEPORT_LEVELS)
end

-- Which teleports count each day.
GOOD_DAY.hasTeleport, BAD_DAY.hasTeleport = CanLearn, HasCommonTeleport

function USUAL_DAY.hasTeleport(_, teleport)
    return ns.Client:KnowsSpell(teleport.spell)
end

--- The class of who has a teleport on that day, since the way goes on from where it arrives. Of anybody else it changes
--- nothing, and one key is enough for all.
local function GetTeleportClass(day, traveler)
    for _, teleport in ipairs(ns.Teleport.LEARNED) do
        if day.hasTeleport(traveler, teleport) then
            return traveler.class
        end
    end
    return UNKNOWN_CLASS
end

--- The flight masters that somebody of a level has on that day, and how many they are: the ones of a level are always
--- among the ones of a higher one, so two levels with as many have the same.
local function GetFlights(goal, day, level)
    local ofDay = Reach(goal.flights, day)
    local flights = ofDay[level]
    if not flights then
        flights = { places = {}, count = 0 }
        ofDay[level] = flights
        ns.World:ForEachFlightUpTo(level + day.flightLevels, day == GOOD_DAY, function(place)
            flights.places[place], flights.count = true, flights.count + 1
        end)
    end
    return flights
end

--- The flight masters that somebody has on that day, and the routes that were already found with them, as
--- { known, had, byShortcuts = { [takesShortcuts] = { [speed] = routes } } }. They have the ones of their
--- level, of the capitals, of where they teleport to, of the lands where they were seen and of the one where they are.
--- What is known for sure, which is had, goes before all of that but the last one: who gets to a flight master has it.
--- @param land number|nil the one where they are, or nil if nobody knows where they will land
local function GetWays(goal, day, traveler, land)
    local flights = GetFlights(goal, day, traveler.level or day == GOOD_DAY and FAST_MOUNT_LEVEL or 0)
    local seen, had = traveler.seen, traveler.masters and traveler.masters.places
    local ofDay = Reach(Reach(goal.ways, traveler.masters or NO_MASTERS), day)
    local ofClass = Reach(Reach(ofDay, traveler.faction), GetTeleportClass(day, traveler))
    local ofLands = Reach(Reach(ofClass, flights.count), seen and seen.key or NO_LANDS)
    land = land or NOWHERE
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
    for _, teleport in ipairs(ns.Teleport.LEARNED) do
        if day.hasTeleport(traveler, teleport) then
            ns.World:ForEachFlight(teleport.land, Know)
        end
    end
    for place, isHad in pairs(had or known) do
        known[place] = isHad or nil
    end
    isNew = false
    ns.World:ForEachFlight(land, Know)
    local ways = not isNew and ofLands[NOWHERE] or { known = known, had = had, byShortcuts = {} }
    ofLands[isNew and land or NOWHERE], ofLands[land] = ways, ways
    return ways
end

--- The routes of somebody on a good day or on a bad one.
local function GetRoutes(goal, day, traveler, land, speed, takesShortcuts)
    local ways = GetWays(goal, day, traveler, land)
    local bySpeed = Reach(ways.byShortcuts, takesShortcuts)
    bySpeed[speed] = bySpeed[speed]
        or ns.World:FindRoutes(goal.doors, {
            secondsPerYard = day.detour / speed,
            flightFactor = 1,
            waitFactor = day.wait,
            faction = traveler.faction,
            class = GetTeleportClass(day, traveler),
            takesShortcuts = takesShortcuts,
            fliesOver = day == GOOD_DAY,
            known = ways.known,
            had = ways.had,
        })
    return bySpeed[speed]
end

local function GetSoonestRoutes(goal, traveler, land)
    return GetRoutes(goal, GOOD_DAY, traveler, land, GetSoonestSpeed(traveler), true)
end

local function GetLatestRoutes(goal, traveler, land)
    local takesShortcuts = (traveler.level or 0) >= SHORTCUT_LEVEL
    return GetRoutes(goal, BAD_DAY, traveler, land, GetLatestSpeed(traveler), takesShortcuts)
end

--- The soonest of two ways, where nil is no way.
local function GetSooner(seconds, other)
    return seconds and other and math.min(seconds, other) or seconds or other
end

--- Seconds for who uses the best of the teleports that they have, or nil if they have none.
--- @param has fun(traveler: table, teleport: table): boolean
local function GetTeleportSeconds(traveler, routes, has)
    local best
    for _, teleport in ipairs(ns.Teleport.LEARNED) do
        if has(traveler, teleport) then
            best = GetSooner(best, ns.World:GetSeconds(routes, teleport.land, teleport.north, teleport.west))
        end
    end
    return best and best + TELEPORT_SECONDS
end

--- The latest of a way that takes so many seconds if nothing goes wrong, or that long with a teleport.
local function GetLate(seconds, withTeleport)
    seconds = GetSooner(seconds, withTeleport)
    return seconds and seconds + math.min(seconds * LOST_SHARE, LONGEST_LOST_SECONDS)
end

--------------------------------------------------------------------------------
-- Telling it
--------------------------------------------------------------------------------

--- What is told of a member, and what was seen since that is not told yet.
local function NewMemory()
    return {
        traveler = {},
        soonest = false,
        latest = false,
        timesSeen = 0,
        withStone = { soonest = false, latest = false, timesSeen = 0 },
    }
end

--- @param told table a memory, or its part with the hearthstone
local function Forget(told)
    told.soonest, told.latest, told.timesSeen = false, false, 0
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
--- @param toldSoonest number|nil the minutes that are told now, if there are any, and toldLatest too
--- @return number soonest, number|nil latest nil when it can be much more
function Estimate:Round(soonest, latest, toldSoonest, toldLatest)
    soonest, latest = soonest / SECONDS_PER_MINUTE, latest and latest / SECONDS_PER_MINUTE
    local from, to = StepDown(soonest), latest and StepUp(latest)
    if toldSoonest and from > toldSoonest then
        from = math.max(toldSoonest, StepDown(soonest / STEP_MARGIN))
    end
    if toldLatest and to and to < toldLatest then
        to = math.min(toldLatest, StepUp(latest * STEP_MARGIN) or toldLatest)
    end
    return from, to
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
        Forget(memory.withStone)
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
--- @param traveler table { faction, level, class, seen, masters }. The faction is "Alliance" or "Horde", and the class
---   as the game calls it in every language. Without the level or the class, the range is wider. Seen is only of the
---   group: see NoteLand. The masters are the flight masters that they have, see Flight:GetMasters
--- @param land number see World:GetLand
--- @return number|nil soonest, number|nil latest
function Estimate:FromPoint(traveler, land, north, west)
    local routes = GetSoonestRoutes(groupGoal, traveler, land)
    local soonest = ns.World:GetSeconds(routes, land, north, west)
    soonest = GetSooner(soonest, GetTeleportSeconds(traveler, routes, CanLearn))
    if soonest then
        local lateRoutes = GetLatestRoutes(groupGoal, traveler, land)
        local latest = ns.World:GetSeconds(lateRoutes, land, north, west)
        return soonest, GetLate(latest, GetTeleportSeconds(traveler, lateRoutes, HasCommonTeleport))
    end
end

--- The same for who is only known to be in a zone.
--- @param traveler table see Estimate:FromPoint
--- @param zone number the map of the zone
--- @param goal table|nil the one of the group when there is none
--- @return number|nil soonest, number|nil latest
function Estimate:FromZone(traveler, zone, goal)
    goal = goal or groupGoal
    local routes = GetSoonestRoutes(goal, traveler, zone)
    local soonest = GetSooner(ns.World:GetZoneSeconds(routes, zone), GetTeleportSeconds(traveler, routes, CanLearn))
    if soonest then
        local lateRoutes = GetLatestRoutes(goal, traveler, zone)
        local _, latest = ns.World:GetZoneSeconds(lateRoutes, zone)
        return soonest, GetLate(latest, GetTeleportSeconds(traveler, lateRoutes, HasCommonTeleport))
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
    local flight = ns.World:GetFlightSeconds(from, to, traveler.masters)
    if not soonest or not flight then
        return soonest, nil
    end
    local left = flight + LATE_LANDING_SECONDS - elapsed
    soonest = soonest + math.max(0, flight - elapsed)
    return soonest, latest and left >= 0 and latest + left or nil
end

--- The same for who is carried and nobody knows where to. The soonest is from the best of the places where they can be
--- going, and the latest from the worst one of the ones that make a good way.
--- @param traveler table see Estimate:FromPoint
--- @param isFlight boolean false in a boat or a zeppelin
--- @param from number|nil the place of World where they left from
--- @param elapsed number|nil seconds since then
--- @param north number where they are, and west and the continent too
--- @return number|nil soonest, number|nil latest
function Estimate:FromRide(traveler, isFlight, from, elapsed, north, west, continent)
    local routes = GetSoonestRoutes(groupGoal, traveler)
    local soonest, place, left, isOnly = ns.World:GetRideSeconds(routes, isFlight, from, elapsed, north, west)
    if not soonest and isFlight then
        soonest, place, left = ns.World:GetFlyingSeconds(routes, continent, north, west)
    end
    if not soonest then
        return nil
    end
    -- Where they land they know the flight master, so the way goes on from there as for anybody who is there.
    local first, latest = self:FromPoint(traveler, ns.World:GetPlace(place))
    if isOnly then
        soonest = soonest - routes.seconds[place] + first
    end
    latest = latest and latest + left + (isFlight and LATE_LANDING_SECONDS or 0)
    return soonest, latest and math.max(soonest, latest)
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
    return ns.World:GetApproach(GetSoonestRoutes(groupGoal, memory.traveler, land), land, north, west, toNorth, toWest)
end

--- The routes to the doors of the group for the player on a usual day.
--- @param member table the player
--- @param land number|nil the one where they are, or nil while they are carried
--- @param isHopeful boolean true for the ones of a good day, with flight masters that they may not have
--- @return table|nil routes see World:FindRoutes. Nil while nobody knows how they travel
function Estimate:GetOwnRoutes(member, land, isHopeful)
    local traveler = memories[member] and memories[member].traveler
    if not traveler or not traveler.faction then
        return nil
    elseif isHopeful then
        return GetSoonestRoutes(groupGoal, traveler, land)
    end
    local takesShortcuts = (traveler.level or 0) >= SHORTCUT_LEVEL
    return GetRoutes(groupGoal, USUAL_DAY, traveler, land, GetLatestSpeed(traveler), takesShortcuts)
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

--- The same with their hearthstone, with what they still have to wait for it. Nil too if it is far from ready or saves
--- little.
--- @return number|nil soonest, number|nil latest
function Estimate:GetWithStone(member)
    local memory = memories[member]
    if memory and memory.withStone.soonest then
        return memory.withStone.soonest, memory.withStone.latest or nil
    end
end

--------------------------------------------------------------------------------
-- The group
--------------------------------------------------------------------------------

--- Notes how a member travels. What the game does not tell now stays as it was.
local function UpdateTraveler(traveler, member)
    local unit = member.unit
    traveler.level = ns.Client:GetLevel(unit) or traveler.level
    traveler.class = ns.Client:GetClass(unit) or traveler.class
    traveler.race = ns.Client:GetRaceNumber(unit) or traveler.race
    traveler.faction = ns.Client:GetFaction(unit) or traveler.faction or ns.Client:GetFaction("player")
    traveler.masters = ns.Flight:GetMasters(member)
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

--- The range in seconds from where somebody appears with a hearthstone or a teleport. Nil if nobody knows where.
--- @param left number seconds until they have finished using it, if nothing interrupts them
local function CalculateArrival(traveler, left, land, north, west)
    if not land then
        return nil
    end
    local soonest, latest = Estimate:FromPoint(traveler, land, north, west)
    return soonest and soonest + left, latest and latest + left + LONGEST_LOAD_SECONDS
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
    elseif not traveler.faction then
        return nil
    elseif state == "TELEPORTING" then -- they will not leave from here
        return CalculateArrival(traveler, TELEPORT_SECONDS, ns.Teleport:GetArrival(member))
    elseif not zone then
        return nil
    end
    if north and not ns.Sampler:GetLostTime(member) then
        local land = ns.World:GetLand(zone, north, west)
        NoteLand(traveler, land)
        return Estimate:FromPoint(traveler, land, north, west)
    end
    return Estimate:FromZone(traveler, zone)
end

--- What somebody needs more or less, to compare two ranges.
local function GetMiddle(soonest, latest)
    return latest and (soonest + latest) / 2 or soonest
end

--- The range of a member in seconds with their hearthstone, or nil if nobody would use it.
--- @param soonest number|nil seconds without it, and latest too
local function CalculateWithStone(member, traveler, soonest, latest)
    local area, wait = ns.Teleport:GetStone(member)
    local state = ns.Status:Get(member)
    if not soonest or not area or wait > LONGEST_STONE_WAIT or state == "FLYING" or state == "TELEPORTING" then
        return nil
    end
    local left = wait + TELEPORT_SECONDS
    local soonestWithStone, latestWithStone = CalculateArrival(traveler, left, ns.World:GetHome(area))
    if not latestWithStone then -- without a latest, nobody knows if it saves anything
        return nil
    end
    local middle = GetMiddle(soonest, latest)
    local saved = middle - GetMiddle(soonestWithStone, latestWithStone)
    if saved >= math.max(STONE_SAVED_SECONDS, STONE_SAVED_SHARE * middle) then
        return soonestWithStone, latestWithStone
    end
end

--- Notes in the debug log what is told of a member from now on, to compare it with when they arrive at a dungeon.
--- @param seconds number|nil the soonest before it was rounded
--- @param latestSeconds number|nil the latest
local function Note(member, memory, seconds, latestSeconds)
    if ns.Destination.isToPlayer or not ns.Destination:GetActivity() or not ns.Trace:IsOn() then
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

--- Tells a range from now on, if it was seen enough times.
--- @param told table a memory, or its part with the hearthstone
--- @param seconds number|nil the soonest, and latestSeconds the latest
--- @return boolean isChanged whether what is told is another one
local function Tell(told, seconds, latestSeconds)
    local soonest, latest
    if seconds then
        soonest, latest = Estimate:Round(seconds, latestSeconds, told.soonest or nil, told.latest or nil)
    end
    soonest, latest = soonest or false, latest or false
    if soonest == told.soonest and latest == told.latest then
        told.timesSeen = 0
        return false
    end
    told.timesSeen = told.timesSeen + 1
    if told.soonest and told.timesSeen < SAMPLES_TO_CHANGE then
        return false
    end
    told.soonest, told.latest, told.timesSeen = soonest, latest, 0
    return true
end

local function Update(member, memory)
    local traveler = memory.traveler
    UpdateTraveler(traveler, member)
    local seconds, latestSeconds = Calculate(member, traveler)
    if Tell(memory, seconds, latestSeconds) then
        Note(member, memory, seconds, latestSeconds)
    end
    Tell(memory.withStone, CalculateWithStone(member, traveler, seconds, latestSeconds))
end

ns:RegisterMessage(ns.MESSAGES.MEMBER_JOINED, function(_, member)
    memories[member] = NewMemory()
end)

ns:RegisterMessage(ns.MESSAGES.MEMBER_LEFT, function(_, member)
    memories[member] = nil
end)

-- Whoever begins or cancels a teleport needs something else at once, and it takes too little to wait for more samples.
ns:RegisterMessage(ns.MESSAGES.TELEPORT_CHANGED, function(_, member)
    local memory = memories[member]
    if memory and not ns.Sampler.isBlind then
        Forget(memory)
        Forget(memory.withStone)
        Update(member, memory)
    end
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
