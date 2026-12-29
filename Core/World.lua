--[[----------------------------------------------------------------------------
    OMW? - World
    How long it takes to reach a door, for somebody who travels in a given way.

    The world is a list of places where a journey can change: flight masters,
    docks, the ends of the tram and the passes between two zones. It is made of
      places  { north, west, lands, faction, class, stop, taxiNode, isShortcut },
              in yards.
              The faction, "Alliance" or "Horde", and the class are only there when
              nobody else can use the place, and the stop, see STOP_DISTANCES, when
              one waits there. A shortcut is a pass that not everybody takes
      links   { from, to, seconds, kind, wait }, one way each: see KINDS
      zones   { [map] = { north, south, west, east, continent, level } }, the
              rectangle that the map of each one draws, and the level from which
              people go there. A city has none
      pieces  { land, zone, north, south, west, east }, parts of a zone that
              cannot be walked to from the rest of it, such as an island
      doors   { [activity] = { door, ... } }, the ones of each dungeon of the
              group finder: see World:GetDoors
      stones  { [activity] = { north, west, continent } }, where its groups meet
    A land is a part of the world that can be walked from end to end without
    leaving it. Almost always it is a zone, with the number of its map. A pass is
    a place of two lands, and it is the only way to walk from one to the other.

    What is not in the list is not possible: nobody is sent across the sea or
    through a mountain. Where there is no way, there is no time.
------------------------------------------------------------------------------]]

local _, ns = ...

local World = ns:NewModule("World")

--- What a link is, and what it asks of the traveler.
World.KINDS = {
    FLIGHT = "FLIGHT", -- from one flight master to the next: both have to be known
    LONG_FLIGHT = "LONG_FLIGHT", -- without landing on the ones between: only for who knows them all
    RIDE = "RIDE", -- a boat, a zeppelin or the tram: it makes wait, `wait` seconds at most
}

--- How far from its place somebody can be while they wait for each vehicle, in yards. Guesses: a boat is placed by its
--- middle, and a flight master by its feet.
local STOP_DISTANCES = { BOAT = 100, ZEPPELIN = 60, FLIGHT = 40 }

local GATE_DISTANCE = 100 -- yards. Somebody far and mounted goes some 85 between two updates of their place

--- The maps of the capitals. Almost everybody has their flight masters.
World.CAPITALS = {
    Alliance = { 1453, 1455, 1457 }, -- Stormwind, Ironforge and Darnassus
    Horde = { 1454, 1456, 1458 }, -- Orgrimmar, Thunder Bluff and Undercity
}

local places = {}

-- Nobody takes the best way every time. Another one is as good if it takes no longer than this.
local GOOD_WAY_TIMES = 1.5
local GOOD_WAY_SECONDS = 60 -- added to that. With more, in some zones almost any direction is a good one

local FLIGHT_SPEED = 30 -- yards per second, the same as in tools/data/flights.mjs
local LATE_SECONDS = 30 -- whoever has not arrived by then goes to another place

--- Somebody who is only known to be in a zone is looked for in this many rows of as many points.
local GRID_POINTS = 5

local zones = {}
local pieces = {}
local doorsOfActivity = {}
local stonesOfActivity = {}
local placesOfLand = {} -- { [land] = { place, ... } }
local waits = {} -- { [place] = seconds }, the longest one of what leaves from there
local linksFrom = {} -- { [place] = { link, ... } }, the ones that begin there
local linksTo = {} -- { [place] = { link, ... } }, the ones that end there
local flightMasters = {} -- { [taxiNode] = place }

local function Append(lists, key, item)
    local list = lists[key]
    if not list then
        list = {}
        lists[key] = list
    end
    list[#list + 1] = item
end

local function GetDistance(point, north, west)
    return math.sqrt((north - point.north) ^ 2 + (west - point.west) ^ 2)
end

--- Changes the world. The one of the game, in Data/World.lua, is there from the start.
--- @param data table { places, links, zones, pieces, doors, stones }, see above
function World:SetData(data)
    zones, pieces = data.zones or {}, data.pieces or {}
    doorsOfActivity, stonesOfActivity = data.doors or {}, data.stones or {}
    places, placesOfLand, waits, flightMasters = data.places, {}, {}, {}
    linksFrom, linksTo = {}, {}
    for place, details in ipairs(places) do
        if details.taxiNode then
            flightMasters[details.taxiNode] = place
        end
        for _, land in ipairs(details.lands) do
            Append(placesOfLand, land, place)
        end
    end
    for _, link in ipairs(data.links) do
        Append(linksFrom, link.from, link)
        Append(linksTo, link.to, link)
        waits[link.from] = math.max(waits[link.from] or 0, link.wait or 0)
    end
end

function World:OnInitialize()
    self:SetData(ns.WorldData)
end

--- The land of a point: its zone, or the piece of it where it is. Nil if the zone is not known.
--- @param zone number|nil the map of the zone
--- @return number|nil
function World:GetLand(zone, north, west)
    for i = 1, north and #pieces or 0 do
        local piece = pieces[i]
        local isInside = north <= piece.north and north >= piece.south and west <= piece.west and west >= piece.east
        if piece.zone == zone and isInside then
            return piece.land
        end
    end
    return zone
end

--- The zone of a land: itself, or the one that it is a piece of. It is a map of the game, and a piece is not.
--- @param land number|nil
--- @return number|nil
function World:GetZone(land)
    for i = 1, #pieces do
        if pieces[i].land == land then
            return pieces[i].zone
        end
    end
    return land
end

--- The continent of a land, or nil if it is not one of the data.
--- @param land number|nil
--- @return number|nil
function World:GetContinent(land)
    local zone = zones[self:GetZone(land)]
    return zone and zone.continent
end

--- How big the map of a zone is, in square yards. Endless if the zone is not one of the data, such as a continent.
--- @param zone number|nil
--- @return number
function World:GetZoneSize(zone)
    local map = zones[zone]
    return map and (map.north - map.south) * (map.west - map.east) or math.huge
end

--- Returns whether a point is in the map of a zone. The maps are rectangles, so it can be in the ones of two zones.
--- @param zone number|nil
--- @return boolean
function World:IsInZone(zone, north, west)
    local map = zones[zone]
    return map ~= nil and north <= map.north and north >= map.south and west <= map.west and west >= map.east
end

--- The zone where somebody is: the one that the game says, or the one that was known if it only says the continent and
--- they are still in its map. It does so with who swims by a coast.
--- @param known number|nil the last zone that was known
--- @param told number|nil the one that the game says now
--- @return number|nil
function World:KeepZone(known, told, north, west, continent)
    local isLost = self:GetZoneSize(told) == math.huge
    if isLost and self:GetContinent(known) == continent and self:IsInZone(known, north, west) then
        return known
    end
    return told
end

--- Returns whether a zone is a capital, which has walls: nobody leaves it but through a gate, or flying.
--- @param zone number|nil
--- @return boolean
function World:IsCapital(zone)
    for _, capitals in pairs(self.CAPITALS) do
        for i = 1, #capitals do
            if capitals[i] == zone then
                return true
            end
        end
    end
    return false
end

--- Returns whether a point is near a pass from a zone to another one.
--- @param zone number
--- @return boolean
function World:IsNearPass(zone, north, west)
    local near = placesOfLand[zone]
    for i = 1, near and #near or 0 do
        local place = places[near[i]]
        local isPass = #place.lands > 1
        if isPass and math.sqrt((north - place.north) ^ 2 + (west - place.west) ^ 2) <= GATE_DISTANCE then
            return true
        end
    end
    return false
end

--- Runs a function with the map of each zone of the data.
--- @param run fun(zone: number)
function World:ForEachZone(run)
    for zone in pairs(zones) do
        run(zone)
    end
end

--- The doors of a dungeon, or nil if none is known.
--- @param activity number the one of the group finder
--- @return table[]|nil { north, west, continent, land, radius, isMeasured }: see ns.Status:SetDoors. The radius is 0
---   when the place is only good to know how far it is, and not to tell who is there
function World:GetDoors(activity)
    return doorsOfActivity[activity]
end

--- The stone outside of a dungeon, where its groups meet, or nil if nobody marked it.
--- @param activity number the one of the group finder
--- @return table|nil { north, west, continent }
function World:GetStone(activity)
    return stonesOfActivity[activity]
end

--- What stops beside a point: "BOAT", "ZEPPELIN" or "FLIGHT", and how many seconds it can take to leave. Nil if nothing
--- does.
--- @param land number|nil
--- @param faction string|nil the one of who is there: the flight masters of both can be a few yards from each other
--- @return string|nil stop, number|nil wait, number|nil place its number
function World:FindStop(land, north, west, faction)
    local near = placesOfLand[land]
    local nearest, best = nil, math.huge
    for i = 1, near and #near or 0 do
        local place = places[near[i]]
        local isTheirs = not place.faction or not faction or place.faction == faction
        local distance = place.stop and isTheirs and GetDistance(place, north, west) or math.huge
        if distance < best and distance <= STOP_DISTANCES[place.stop] then
            nearest, best = near[i], distance
        end
    end
    if nearest then
        return places[nearest].stop, waits[nearest], nearest
    end
end

--- Runs a function with the number of each flight master of a land.
--- @param land number
--- @param run fun(place: number)
function World:ForEachFlight(land, run)
    for _, place in ipairs(placesOfLand[land] or {}) do
        if places[place].stop == "FLIGHT" then
            run(place)
        end
    end
end

--- The same with the ones of every zone up to a level.
--- @param level number
--- @param run fun(place: number)
function World:ForEachFlightUpTo(level, run)
    for place, details in ipairs(places) do
        local zone = zones[self:GetZone(details.lands[1])]
        if details.stop == "FLIGHT" and zone and zone.level and zone.level <= level then
            run(place)
        end
    end
end

--- Where a place is.
--- @param place number
--- @return number land, number north, number west
function World:GetPlace(place)
    local details = places[place]
    return details.lands[1], details.north, details.west
end

--- Where a flight master is. Nil if it is not one of the data.
--- @param taxiNode number its number in the game
--- @return number|nil land, number|nil north, number|nil west
function World:GetFlightMaster(taxiNode)
    if flightMasters[taxiNode] then
        return self:GetPlace(flightMasters[taxiNode])
    end
end

--- The only flight that leaves from a place. Nil if there is none, or more than one.
--- @param place number
--- @return number|nil to the number of its flight master in the game
--- @return number|nil from the one of the place
function World:GetOnlyFlight(place)
    local links = linksFrom[place]
    if links and #links == 1 and links[1].kind ~= self.KINDS.RIDE then
        return places[links[1].to].taxiNode, places[place].taxiNode
    end
end

--- Seconds that a flight takes, without landing on its way. Nil if nobody knows.
--- @param from number|nil the number of a flight master in the game
--- @param to number
--- @return number|nil
function World:GetFlightSeconds(from, to)
    local start, links = flightMasters[from], linksTo[flightMasters[to]]
    for i = 1, start and links and #links or 0 do
        if links[i].from == start and links[i].kind ~= self.KINDS.RIDE then
            return links[i].seconds
        end
    end
end

--------------------------------------------------------------------------------
-- Routes
--------------------------------------------------------------------------------

--- Seconds of a link for a traveler, or nil if it is not for them.
local function GetLinkSeconds(link, traveler)
    if link.kind == World.KINDS.RIDE then
        return link.seconds + link.wait * traveler.waitFactor
    end
    local isKnown = traveler.knowsFlights
        or link.kind == World.KINDS.FLIGHT and traveler.known[link.from] and traveler.known[link.to]
    return isKnown and link.seconds * traveler.flightFactor or nil
end

local function IsOpen(place, traveler)
    local details = places[place]
    return (not details.faction or details.faction == traveler.faction)
        and (not details.class or details.class == traveler.class)
        and (not details.isShortcut or traveler.takesShortcuts)
end

--- Notes a shorter way from a place, if it is one.
local function Offer(routes, place, seconds)
    if IsOpen(place, routes.traveler) and seconds < (routes.seconds[place] or math.huge) then
        routes.seconds[place] = seconds
    end
end

--- Offers to every place of a land the way that goes on foot to a point of it.
local function OfferOnFoot(routes, land, point, secondsFromPoint)
    for _, place in ipairs(placesOfLand[land] or {}) do
        local distance = GetDistance(point, places[place].north, places[place].west)
        Offer(routes, place, distance * routes.traveler.secondsPerYard + secondsFromPoint)
    end
end

local function FindNearest(seconds, isDone)
    local nearest
    for place, value in pairs(seconds) do
        if not isDone[place] and (not nearest or value < seconds[nearest]) then
            nearest = place
        end
    end
    return nearest
end

--- Finds the shortest way to the doors from every place, going backwards from them. It takes a while and it creates
--- tables, so it is done once for each way of traveling, and not each time that somebody moves.
--- @param doors table[] { north, west, land }
--- @param traveler table
---   secondsPerYard  on the ground, with its detours
---   flightFactor    how much of the usual time their flights take
---   waitFactor      how much of the longest wait they have for a boat: 0 for none, 1 for all
---   faction         "Alliance" or "Horde"
---   class           as the game calls it, or nil when it should not count
---   takesShortcuts  true if they go by the passes that not everybody takes
---   knowsFlights    true if they know every flight master
---   known           otherwise, { [place] = true } with the ones they know
--- @return table routes for World:GetSeconds, with the seconds from each place in routes.seconds
function World:FindRoutes(doors, traveler)
    local routes = { doors = doors, traveler = traveler, seconds = {} }
    for _, door in ipairs(doors) do
        OfferOnFoot(routes, door.land, door, 0)
    end
    local isDone = {}
    local place = FindNearest(routes.seconds, isDone)
    while place do
        isDone[place] = true
        local seconds = routes.seconds[place]
        for _, land in ipairs(places[place].lands) do
            OfferOnFoot(routes, land, places[place], seconds)
        end
        for _, link in ipairs(linksTo[place] or {}) do
            local ride = GetLinkSeconds(link, traveler)
            if ride then
                Offer(routes, link.from, ride + seconds)
            end
        end
        place = FindNearest(routes.seconds, isDone)
    end
    return routes
end

--- Seconds to the nearest door from a point of a land. Nil if there is no way that the addon knows of.
--- @param routes table see World:FindRoutes
--- @param land number
--- @return number|nil
function World:GetSeconds(routes, land, north, west)
    local secondsPerYard, best = routes.traveler.secondsPerYard, math.huge
    for i = 1, #routes.doors do
        local door = routes.doors[i]
        if door.land == land then
            best = math.min(best, GetDistance(door, north, west) * secondsPerYard)
        end
    end
    local near = placesOfLand[land]
    for i = 1, near and #near or 0 do
        local seconds = routes.seconds[near[i]]
        if seconds then
            best = math.min(best, GetDistance(places[near[i]], north, west) * secondsPerYard + seconds)
        end
    end
    return best < math.huge and best or nil
end

--- Seconds that a flight cannot be shorter than, from a point in the air to a place.
local function GetShortestFlight(routes, place, north, west)
    return GetDistance(places[place], north, west) / FLIGHT_SPEED * routes.traveler.flightFactor
end

--- Seconds to the nearest door for somebody who is carried, from the best of the places where they can be going. Nil if
--- there is no way from any. Of who left from a known place, the ones that are too far for the time that is left, or
--- where they would be already, are not among them.
--- @param routes table see World:FindRoutes
--- @param isFlight boolean false in a boat or a zeppelin
--- @param from number|nil the place where they left from
--- @param elapsed number|nil seconds since then
--- @return number|nil soonest
--- @return number|nil place the only one where they can be going, if there is only one
--- @return number|nil left seconds until they get there, at most
function World:GetRideSeconds(routes, isFlight, from, elapsed, north, west)
    local links, soonest, only, longest, count = from and linksFrom[from], math.huge, nil, nil, 0
    for i = 1, links and #links or 0 do
        local link = links[i]
        local left = link.seconds - elapsed
        local reach = isFlight and GetDistance(places[link.to], north, west) / FLIGHT_SPEED or 0
        local isSame = (link.kind ~= self.KINDS.RIDE) == isFlight
        if isSame and IsOpen(link.to, routes.traveler) and reach <= left + LATE_SECONDS and left > -LATE_SECONDS then
            local ride = link.seconds * (isFlight and routes.traveler.flightFactor or 1) - elapsed
            local shortest = isFlight and GetShortestFlight(routes, link.to, north, west) or 0
            soonest = math.min(soonest, math.max(ride, shortest) + (routes.seconds[link.to] or math.huge))
            only, longest, count = link.to, math.max(left, 0), count + 1
        end
    end
    if count == 1 and soonest < math.huge then
        return soonest, only, longest
    end
    return soonest < math.huge and soonest or nil
end

--- The same for who is on a flight and nobody saw where it left from: any flight master of the continent will do.
--- @param continent number
--- @return number|nil soonest
function World:GetFlyingSeconds(routes, continent, north, west)
    local soonest = math.huge
    for place, seconds in pairs(routes.seconds) do
        local details = places[place]
        if details.stop == "FLIGHT" and self:GetContinent(details.lands[1]) == continent then
            soonest = math.min(soonest, GetShortestFlight(routes, place, north, west) + seconds)
        end
    end
    return soonest < math.huge and soonest or nil
end

--- How many yards somebody got closer to a point, or minus infinity if the way through it takes too long.
local function GetGain(point, secondsPerYard, longest, north, west, toNorth, toWest)
    local distance = GetDistance(point, north, west)
    return distance * secondsPerYard <= longest and distance - GetDistance(point, toNorth, toWest) or -math.huge
end

--- How many yards somebody got closer to where a journey to the doors goes on: a door, or whatever leaves the land,
--- such as a pass or a flight master. It is the best of the ones that make a good way, so whoever walks away from the
--- door to take a boat is coming. Less than zero if they are farther from all of them, and nil if there is no way.
--- @param routes table see World:FindRoutes
--- @param land number where they are now
--- @param north number where they were, and west too
--- @param toNorth number where they are, and toWest too
--- @return number|nil
function World:GetApproach(routes, land, north, west, toNorth, toWest)
    local best = self:GetSeconds(routes, land, north, west)
    if not best then
        return nil
    end
    local longest, secondsPerYard = best * GOOD_WAY_TIMES + GOOD_WAY_SECONDS, routes.traveler.secondsPerYard
    local approach = -math.huge
    for i = 1, #routes.doors do
        local door = routes.doors[i]
        if door.land == land then
            approach = math.max(approach, GetGain(door, secondsPerYard, longest, north, west, toNorth, toWest))
        end
    end
    local near = placesOfLand[land]
    for i = 1, near and #near or 0 do
        local left = longest - (routes.seconds[near[i]] or math.huge)
        approach = math.max(approach, GetGain(places[near[i]], secondsPerYard, left, north, west, toNorth, toWest))
    end
    return approach
end

--- Seconds to the nearest door from the best place of a land: beside a door, or where one leaves it.
local function GetBestSeconds(routes, land)
    local best = math.huge
    for _, door in ipairs(routes.doors) do
        best = door.land == land and 0 or best
    end
    for _, place in ipairs(placesOfLand[land] or {}) do
        best = math.min(best, routes.seconds[place] or math.huge)
    end
    return best
end

--- Returns whether a land is closed to a traveler: everything that leaves it is of the other faction, as on the island
--- of Feathermoon for the Horde. A land that nobody knows how to leave is not closed.
local function IsClosedTo(land, travelerFaction)
    local near = placesOfLand[land]
    for i = 1, near and #near or 0 do
        local owner = places[near[i]].faction
        if not owner or owner == travelerFaction then
            return false
        end
    end
    return near ~= nil
end

--- Seconds to the nearest door from the worst place of a zone, looking at points all over its map, without the lands
--- that are closed to the traveler. Infinite if there is no way from any of them, or if no point is left.
local function GetWorstSeconds(routes, zone)
    local map, worst = zones[zone], nil
    for row = 1, GRID_POINTS do
        for column = 1, GRID_POINTS do
            local north = map.south + (map.north - map.south) * (row - 0.5) / GRID_POINTS
            local west = map.east + (map.west - map.east) * (column - 0.5) / GRID_POINTS
            local land = World:GetLand(zone, north, west)
            local seconds = World:GetSeconds(routes, land, north, west)
            if seconds or not IsClosedTo(land, routes.traveler.faction) then
                worst = math.max(worst or 0, seconds or math.huge)
            end
        end
    end
    return worst or math.huge
end

local function ToFinite(seconds)
    return seconds < math.huge and seconds or nil
end

--- Seconds to the nearest door for somebody who can be anywhere in a zone. Nil for what there is no way for.
--- @param routes table see World:FindRoutes
--- @param zone number the map of the zone
--- @return number|nil best, number|nil worst
function World:GetZoneSeconds(routes, zone)
    if not zones[zone] then
        return nil
    end
    routes.zones = routes.zones or {}
    local found = routes.zones[zone] -- it is always the same, and takes a while
    if not found then
        local best = GetBestSeconds(routes, zone)
        for _, piece in ipairs(pieces) do
            best = piece.zone == zone and math.min(best, GetBestSeconds(routes, piece.land)) or best
        end
        found = { best = ToFinite(best), worst = ToFinite(GetWorstSeconds(routes, zone)) }
        routes.zones[zone] = found
    end
    return found.best, found.worst
end
