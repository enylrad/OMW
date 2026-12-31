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
      homes   { [area] = { land, north, west, owner } }, the towns, by the number
              of their area in the game: see World:GetHome. The owner is
              "Alliance", "Horde" or "Neutral", and nobody goes to one without it
    A land is a part of the world that can be walked from end to end without
    leaving it. Almost always it is a zone, with the number of its map. A pass is
    a place of two lands, and it is the only way to walk from one to the other.

    The ground is how much longer than a straight line the way on foot is. It is
    made of
      cell    the side of the squares that the map of a land is cut in, in yards
      step    how much more each character of the ratios is than the one before
      usual   the ratio towards a point that was not measured
      lands   { [land] = { walkable, points } }, with a character for each square,
              row by row from the north and each row from the west. It is a "." in
              walkable where nobody can be. The points are { north, west, ratios },
              the ones that were measured: its places and its doors. In the ratios
              the first character of all, "#", is a straight line
    Without it, everybody walks in a straight line.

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
local PLACE_DISTANCE = 40 -- the same for a pass, the tram and a portal, from where who is there has arrived. A guess

-- Who goes on from a flight master to the next one does not land, so both flights take less than one after the other.
-- The nine that were timed saved 22 seconds for each flight master on the way, and from none to 46 in each one.
local PASSING_SECONDS = 20

local GATE_DISTANCE = 100 -- yards. Somebody far and mounted goes some 85 between two updates of their place

local NEUTRAL = "Neutral" -- the owner of a town where both factions can go

--- How far from the middle of a town who is there can be, in yards. Guesses: the point is the one of its flight master,
--- and in a city he can be far from where people go.
local TOWN_RADIUS = 80
local CITY_RADIUS = 200

--- The maps of the capitals. Almost everybody has their flight masters.
World.CAPITALS = {
    Alliance = { 1453, 1455, 1457 }, -- Stormwind, Ironforge and Darnassus
    Horde = { 1454, 1456, 1458 }, -- Orgrimmar, Thunder Bluff and Undercity
}

local places = {}
local homes = {}

-- Nobody takes the best way every time. Another one is as good if it takes no longer than this.
local GOOD_WAY_TIMES = 1.5
local GOOD_WAY_SECONDS = 60 -- added to that. With more, in some zones almost any direction is a good one
local GOOD_RIDE_TIMES = 1.25 -- the same for who is carried. Whoever flies chose where to, and seldom takes a bad way

local STRAIGHT_BYTE = 35 -- the character of the ground for a straight line, "#"
local LAST_BYTE = 126 -- of the characters that can be written
local BLOCKED_BYTE = 46 -- the one of a square where nobody can be, "."
local SAME_POINT_DISTANCE = 60 -- yards from where a point was measured to where it is. Beyond that it is another one

local FLIGHT_SPEED = 30 -- yards per second, the same as in tools/data/flights.mjs
local FLIGHT_DETOUR = 1.5 -- how many times a straight line a flight is, as half of them are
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

local cellSize, usualRatio = 1, 1
local squaresOfLand = {} -- { [land] = squares }, see ReadGround
local groundsOfLand = {} -- { [land] = { ground, ... } }
local groundOfPlace = {} -- { [land] = { [place] = ground } }
local ratioOfByte = {} -- { [the byte of a character] = ratio }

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

--- The rectangle of a land: the map of its zone, or the piece of it that it is.
local function GetRectangle(land)
    for i = 1, #pieces do
        if pieces[i].land == land then
            return pieces[i]
        end
    end
    return zones[land]
end

--- The ground towards a point of a land, or nil if nobody measured it.
local function FindGround(land, point)
    local nearest, best = nil, SAME_POINT_DISTANCE
    for _, ground in ipairs(groundsOfLand[land] or {}) do
        local distance = GetDistance(ground.point, point.north, point.west)
        if distance <= best then
            nearest, best = ground, distance
        end
    end
    return nearest
end

--- Notes what was measured, ready to be asked at any point. The squares of a land are { north, west, rows, columns,
--- walkable }, from its corner, and the ground towards one of its points { point, ratios, squares }.
local function ReadGround(data)
    cellSize, usualRatio = data.cell or 1, data.usual or 1
    squaresOfLand, groundsOfLand, groundOfPlace, ratioOfByte = {}, {}, {}, {}
    for byte = STRAIGHT_BYTE, LAST_BYTE do
        ratioOfByte[byte] = (data.step or 1) ^ (byte - STRAIGHT_BYTE)
    end
    for land, measured in pairs(data.lands or {}) do
        local map = GetRectangle(land)
        local squares = {
            north = map.north,
            west = map.west,
            rows = math.ceil((map.north - map.south) / cellSize),
            columns = math.ceil((map.west - map.east) / cellSize),
            walkable = measured.walkable,
        }
        squaresOfLand[land] = squares
        for _, point in ipairs(measured.points) do
            Append(groundsOfLand, land, { point = point, ratios = point.ratios, squares = squares })
        end
    end
    for land, near in pairs(placesOfLand) do
        groundOfPlace[land] = {}
        for _, place in ipairs(near) do
            groundOfPlace[land][place] = FindGround(land, places[place])
        end
    end
end

--- The byte of a square of a land in one of its texts. Beyond its edge it is the one of the edge.
local function GetSquare(squares, text, row, column)
    row = math.max(0, math.min(squares.rows - 1, row))
    column = math.max(0, math.min(squares.columns - 1, column))
    return text:byte(row * squares.columns + column + 1)
end

--- Returns whether somebody can be around a point of a land. Where the ground was not measured, everywhere.
local function IsWalkable(land, north, west)
    local squares = squaresOfLand[land]
    if not squares then
        return true
    end
    local row, column = (squares.north - north) / cellSize, (squares.west - west) / cellSize
    return GetSquare(squares, squares.walkable, math.floor(row), math.floor(column)) ~= BLOCKED_BYTE
end

local function GetSquareRatio(ground, row, column)
    return ratioOfByte[GetSquare(ground.squares, ground.ratios, row, column)]
end

--- Yards on the ground from somewhere in a land to a point of it. Between the middle of a square and the ones around
--- it changes little by little, so that nobody jumps when they cross from one to the next.
--- @param ground table|nil the one towards the point, or nil if nobody measured it
local function GetYards(point, ground, north, west)
    local distance = GetDistance(point, north, west)
    if not ground then
        return distance * usualRatio
    end
    local squares = ground.squares
    local y, x = (squares.north - north) / cellSize - 0.5, (squares.west - west) / cellSize - 0.5
    local row, column = math.floor(y), math.floor(x)
    y, x = y - row, x - column
    local upper = GetSquareRatio(ground, row, column) * (1 - x) + GetSquareRatio(ground, row, column + 1) * x
    local lower = GetSquareRatio(ground, row + 1, column) * (1 - x) + GetSquareRatio(ground, row + 1, column + 1) * x
    return distance * (upper * (1 - y) + lower * y)
end

--- Changes the world. The one of the game, in Data/, is there from the start.
--- @param data table { places, links, zones, pieces, doors, stones }, see above
--- @param ground table|nil { cell, step, usual, lands }, see above
function World:SetData(data, ground)
    zones, pieces = data.zones or {}, data.pieces or {}
    doorsOfActivity, stonesOfActivity = data.doors or {}, data.stones or {}
    homes = data.homes or {}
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
    ReadGround(ground or {})
end

function World:OnInitialize()
    self:SetData(ns.WorldData, ns.GroundData)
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

local function IsCity(home)
    for _, cities in pairs(World.CAPITALS) do
        for _, land in ipairs(cities) do
            if land == home.land then
                return true
            end
        end
    end
    return false
end

--- The doors of a dungeon, or nil if none is known.
--- @param activity number the one of the group finder
--- @return table[]|nil { north, west, continent, land, radius, isMeasured }: see ns.Status:SetDoors. The radius is 0
---   when the place is only good to know how far it is, and not to tell who is there
function World:GetDoors(activity)
    return doorsOfActivity[activity]
end

--- The towns and the cities where somebody of a faction can go: theirs and the neutral ones, in no order.
--- @param faction string|nil "Alliance" or "Horde"
--- @return table[] { area, land, isCity }
function World:GetTowns(faction)
    local towns = {}
    for area, home in pairs(homes) do
        if home.owner and (home.owner == faction or home.owner == NEUTRAL) then
            towns[#towns + 1] = { area = area, land = home.land, isCity = IsCity(home) }
        end
    end
    return towns
end

--- A town as somewhere to go to: one door, in its middle. Nil if it is not one where somebody of the faction can go.
--- @param area number the one of the game
--- @param faction string|nil "Alliance" or "Horde"
--- @return table[]|nil doors see World:GetDoors. isTown is true, as nobody goes in through it, and isCity tells which
---   ones are a city
function World:GetTownDoors(area, faction)
    local home = homes[area]
    if not home or not home.owner or home.owner ~= faction and home.owner ~= NEUTRAL then
        return nil
    end
    return {
        {
            north = home.north,
            west = home.west,
            continent = zones[self:GetZone(home.land)].continent,
            land = home.land,
            radius = IsCity(home) and CITY_RADIUS or TOWN_RADIUS,
            isTown = true,
            isCity = IsCity(home),
        },
    }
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
--- @param withUnknown boolean whether the zones whose level nobody knows count too
--- @param run fun(place: number)
function World:ForEachFlightUpTo(level, withUnknown, run)
    for place, details in ipairs(places) do
        local zone = zones[self:GetZone(details.lands[1])]
        local zoneLevel = zone and zone.level or withUnknown and level
        if details.stop == "FLIGHT" and zoneLevel and zoneLevel <= level then
            run(place)
        end
    end
end

--- Where a place is.
--- @param place number
--- @return number land, number north, number west
--- @return table details with whatever is known of it
function World:GetPlace(place)
    local details = places[place]
    return details.lands[1], details.north, details.west, details
end

--- Where a town is, for whoever goes there with their hearthstone. Nil if it is not one of the data.
--- @param area number|nil the one of the game
--- @return number|nil land, number|nil north, number|nil west
function World:GetHome(area)
    local home = homes[area]
    if home then
        return home.land, home.north, home.west
    end
end

--- Where a flight master is. Nil if it is not one of the data.
--- @param taxiNode number its number in the game
--- @return number|nil land, number|nil north, number|nil west
function World:GetFlightMaster(taxiNode)
    if flightMasters[taxiNode] then
        return self:GetPlace(flightMasters[taxiNode])
    end
end

--- The place of a flight master. Nil if it is not one of the data.
--- @param taxiNode number its number in the game
--- @return number|nil place
function World:FindFlightMaster(taxiNode)
    return flightMasters[taxiNode]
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

--------------------------------------------------------------------------------
-- Routes
--------------------------------------------------------------------------------

--- Seconds of a link for a traveler, or nil if it is not for them.
local function GetLinkSeconds(link, traveler)
    if link.kind == World.KINDS.RIDE then
        return link.seconds + link.wait * traveler.waitFactor
    end
    local fliesOver = traveler.fliesOver and (not traveler.had or traveler.had[link.from] == nil)
    local isTaken = link.kind == World.KINDS.FLIGHT or fliesOver
    local isKnown = traveler.known[link.from] and traveler.known[link.to]
    return isTaken and isKnown and link.seconds * traveler.flightFactor or nil
end

local function IsOpen(place, traveler)
    local details = places[place]
    return (not details.faction or details.faction == traveler.faction)
        and (not details.class or details.class == traveler.class)
        and (not details.isShortcut or traveler.takesShortcuts)
end

--- Notes a shorter way from a place, if it is one.
--- @param leg table how it goes on from there: a link, or { land, to } on foot, to a place or to a door
local function Offer(routes, place, seconds, leg)
    if IsOpen(place, routes.traveler) and seconds < (routes.seconds[place] or math.huge) then
        routes.seconds[place], routes.legs[place] = seconds, leg
    end
end

--- Offers to every place of a land the way that goes on foot to a point of it.
--- @param to number|table the place that the point is, or the door
--- @param ground table|nil the one towards the point
local function OfferOnFoot(routes, land, to, point, ground, secondsFromPoint)
    local leg = { land = land, to = to }
    for _, place in ipairs(placesOfLand[land] or {}) do
        local yards = GetYards(point, ground, places[place].north, places[place].west)
        Offer(routes, place, yards * routes.traveler.secondsPerYard + secondsFromPoint, leg)
    end
end

--- Seconds of a flight that goes on in another one, or lands, as the one after it says.
--- @param nextKind string|nil the kind of what is taken where it ends, or nil on foot
local function GetPassingSeconds(link, nextKind)
    local isPassing = link.kind ~= World.KINDS.RIDE and nextKind and nextKind ~= World.KINDS.RIDE
    return isPassing and PASSING_SECONDS or 0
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

--- Seconds of the shortest flight between two places that only goes by the flight masters that somebody has. Nil if
--- there is none.
--- @param had table { [place] = whether they have it }
--- @param withMissing boolean true to go also by the ones that they do not have
local function FindFlight(start, finish, had, withMissing)
    local seconds, isDone, place = { [finish] = 0 }, {}, finish
    while place and place ~= start do
        isDone[place] = true
        for _, link in ipairs(linksTo[place] or {}) do
            if link.kind == World.KINDS.FLIGHT and (had[link.from] or withMissing and had[link.from] == false) then
                local passing = place ~= finish and PASSING_SECONDS or 0
                local whole = seconds[place] + link.seconds - passing
                seconds[link.from] = math.min(seconds[link.from] or math.huge, whole)
            end
        end
        place = FindNearest(seconds, isDone)
    end
    return seconds[start]
end

--- Seconds that a flight takes, without landing on its way. Nil if nobody knows.
--- @param from number|nil the number of a flight master in the game
--- @param to number
--- @param masters table|nil the ones of who flies, see Flight:NewMasters. Without them, they are supposed to have all
--- @return number|nil
function World:GetFlightSeconds(from, to, masters)
    local start, finish = flightMasters[from], flightMasters[to]
    local links, flight = linksTo[finish], nil
    for i = 1, start and links and #links or 0 do
        if links[i].from == start and links[i].kind ~= self.KINDS.RIDE then
            flight = links[i]
        end
    end
    if not flight or flight.kind == self.KINDS.FLIGHT or not masters or not masters.places[start] then
        return flight and flight.seconds
    end
    local seconds = masters.flights[flight]
    if not seconds then
        seconds = FindFlight(start, finish, masters.places, false)
        if not seconds or seconds == FindFlight(start, finish, masters.places, true) then
            seconds = flight.seconds -- they miss none of the usual way, and that one was measured on its path
        end
        masters.flights[flight] = seconds
    end
    return seconds
end

--- Finds the shortest way to the doors from every place, going backwards from them. It takes a while and it creates
--- tables, so it is done once for each way of traveling, and not each time that somebody moves.
--- @param doors table[] { north, west, land }
--- @param traveler table
---   secondsPerYard  on the ground, with what they walk of more on it
---   flightFactor    how much of the usual time their flights take
---   waitFactor      how much of the longest wait they have for a boat: 0 for none, 1 for all
---   faction         "Alliance" or "Horde"
---   class           as the game calls it, or nil when it should not count
---   takesShortcuts  true if they go by the passes that not everybody takes
---   known           { [place] = true } with the flight masters they know
---   fliesOver       true if they know the ones that a long flight goes over too
---   had             { [place] = boolean } with the ones that it is known for sure whether they have, or nil. From one
---                   of them a flight goes only by the ones they know
--- @return table routes for World:GetSeconds, with the seconds from each place in routes.seconds, and how the way goes
---   on from it in routes.legs: see Offer
function World:FindRoutes(doors, traveler)
    local routes = { doors = doors, grounds = {}, traveler = traveler, seconds = {}, legs = {} }
    for i, door in ipairs(doors) do
        routes.grounds[i] = FindGround(door.land, door)
        OfferOnFoot(routes, door.land, door, door, routes.grounds[i], 0)
    end
    local isDone = {}
    local place = FindNearest(routes.seconds, isDone)
    while place do
        isDone[place] = true
        local seconds, nextKind = routes.seconds[place], routes.legs[place].kind
        for _, land in ipairs(places[place].lands) do
            OfferOnFoot(routes, land, place, places[place], groundOfPlace[land][place], seconds)
        end
        for _, link in ipairs(linksTo[place] or {}) do
            local ride = GetLinkSeconds(link, traveler)
            if ride then
                Offer(routes, link.from, ride + seconds - GetPassingSeconds(link, nextKind), link)
            end
        end
        place = FindNearest(routes.seconds, isDone)
    end
    return routes
end

--- Seconds to the nearest door from a point of a land. Nil if there is no way that the addon knows of.
--- @param routes table see World:FindRoutes
--- @param land number
--- @return number|nil seconds
--- @return number|table|nil start where the way goes first: a place, or a door
function World:GetSeconds(routes, land, north, west)
    local secondsPerYard, best, start = routes.traveler.secondsPerYard, math.huge, nil
    for i = 1, #routes.doors do
        local door = routes.doors[i]
        local seconds = door.land == land and GetYards(door, routes.grounds[i], north, west) * secondsPerYard
        if seconds and seconds < best then
            best, start = seconds, door
        end
    end
    local near, grounds = placesOfLand[land], groundOfPlace[land]
    for i = 1, near and #near or 0 do
        local place = near[i]
        local seconds = routes.seconds[place]
        seconds = seconds and GetYards(places[place], grounds[place], north, west) * secondsPerYard + seconds
        if seconds and seconds < best then
            best, start = seconds, place
        end
    end
    if start then
        return best, start
    end
end

--- The same for who goes first to a place, whether or not it is the best one. Nil if there is nothing to do in it: it
--- is not of that land, or the way goes on by the same land.
--- @param place number
--- @return number|nil seconds
function World:GetSecondsBy(routes, place, land, north, west)
    local ground, leg = groundOfPlace[land], routes.legs[place]
    if ground and leg and leg.land ~= land and tContains(places[place].lands, land) then
        local yards = GetYards(places[place], ground[place], north, west)
        return yards * routes.traveler.secondsPerYard + routes.seconds[place]
    end
end

--- What carries somebody in a link: "FLIGHT", "BOAT", "ZEPPELIN", "TRAM" or "PORTAL".
local function GetVehicle(link)
    if link.kind ~= World.KINDS.RIDE then
        return "FLIGHT"
    end
    return places[link.from].stop or link.wait > 0 and "TRAM" or "PORTAL"
end

--- Adds to a list the steps of the way that begins in a place or in a door. Each one is
---   kind     "WALK", or what carries them: see GetVehicle
---   stop     where a walk goes: "DOOR", "PASS" to another land, or what is taken there, as in kind
---   point    where it ends, { north, west }: a door, or a place with whatever it has
---   land     the one where they are after it. Of a pass, the one behind it
---   radius   how near of the point a walk is over, in yards. Of a door that nobody knows well it is 0
---   seconds  what it takes, with the wait
--- A place that is only on the way to another one of the same land is no step, nor is a landing between two flights.
--- @param steps table[]
--- @param routes table see World:FindRoutes
--- @param start number|table see World:GetSeconds
--- @param left number|nil seconds to the door before the first of them, or nil for who is carried to the start
--- @param land number|nil where they walk to the start, or nil for the same
function World:AddSteps(steps, routes, start, left, land)
    left = left or routes.seconds[start]
    local flight -- the last step, while it is a flight that can go on
    local function Add(step, leftAfter)
        step.seconds, left = left - leftAfter, leftAfter
        steps[#steps + 1] = step
    end
    while type(start) == "number" do
        local point, leg = places[start], routes.legs[start]
        local vehicle = leg.kind and GetVehicle(leg)
        if land and land ~= leg.land then
            Add({
                kind = "WALK",
                stop = vehicle or "PASS",
                point = point,
                land = leg.land or land,
                radius = STOP_DISTANCES[point.stop] or PLACE_DISTANCE,
            }, routes.seconds[start])
        end
        if vehicle then
            local arrival, leftAfter = places[leg.to], routes.seconds[leg.to]
            if flight and vehicle == "FLIGHT" then
                flight.point, flight.land = arrival, arrival.lands[1]
                flight.seconds, left = flight.seconds + left - leftAfter, leftAfter
            else
                Add({ kind = vehicle, point = arrival, land = arrival.lands[1] }, leftAfter)
                flight = vehicle == "FLIGHT" and steps[#steps] or nil
            end
            land = nil
        else
            land, flight = leg.land, nil
        end
        start = leg.to
    end
    Add({ kind = "WALK", stop = "DOOR", point = start, land = start.land, radius = start.radius or 0 }, 0)
end

--- Where somebody who left from a place in a boat or a zeppelin goes: where their way does, or the only place where it
--- goes. Nil if they can be going to more than one.
--- @param place number
--- @return number|nil to
--- @return number|nil seconds that it takes
function World:GetRide(routes, place)
    local ride, leg = nil, routes.legs[place]
    if leg and leg.kind == self.KINDS.RIDE then
        return leg.to, leg.seconds
    end
    for _, link in ipairs(linksFrom[place] or {}) do
        if link.kind == self.KINDS.RIDE then
            if ride then
                return nil
            end
            ride = link
        end
    end
    if ride then
        return ride.to, ride.seconds
    end
end

--- Seconds that a flight cannot be shorter than, from a point in the air to a place.
local function GetShortestFlight(routes, place, north, west)
    return GetDistance(places[place], north, west) / FLIGHT_SPEED * routes.traveler.flightFactor
end

--- Seconds to the nearest door for who goes in a link, through where it ends, and until it ends. Nothing if they
--- cannot be in it: it is too far for the time that is left, or they would be there already.
--- @param elapsed number seconds since they left
local function GetLinkRide(routes, link, isFlight, elapsed, north, west)
    local left = link.seconds - elapsed
    local reach = isFlight and GetDistance(places[link.to], north, west) / FLIGHT_SPEED or 0
    local isSame = (link.kind ~= World.KINDS.RIDE) == isFlight
    if not isSame or not IsOpen(link.to, routes.traveler) or reach > left + LATE_SECONDS or left <= -LATE_SECONDS then
        return nil
    end
    local ride = link.seconds * (isFlight and routes.traveler.flightFactor or 1) - elapsed
    local shortest = isFlight and GetShortestFlight(routes, link.to, north, west) or 0
    return math.max(ride, shortest) + (routes.seconds[link.to] or math.huge), math.max(left, 0)
end

--- Seconds to the nearest door for somebody who is carried and left from a known place, from the best of the places
--- where they can be going. Nil if there is no way from any.
--- @param routes table see World:FindRoutes
--- @param isFlight boolean false in a boat or a zeppelin
--- @param from number|nil the place where they left from
--- @param elapsed number|nil seconds since then
--- @return number|nil soonest
--- @return number|nil place the worst one of the ones that make a good way: nobody flies away from the door
--- @return number|nil left seconds until they get to that one, at most
--- @return boolean|nil isOnly whether they can be going to no other place
function World:GetRideSeconds(routes, isFlight, from, elapsed, north, west)
    local links, soonest, count = from and linksFrom[from], math.huge, 0
    for i = 1, links and #links or 0 do
        local seconds = GetLinkRide(routes, links[i], isFlight, elapsed, north, west)
        if seconds then
            soonest, count = math.min(soonest, seconds), count + 1
        end
    end
    if soonest == math.huge then
        return nil
    end
    local longest, worst, place, worstLeft = soonest * GOOD_RIDE_TIMES + GOOD_WAY_SECONDS, -1, nil, nil
    for i = 1, #links do
        local seconds, left = GetLinkRide(routes, links[i], isFlight, elapsed, north, west)
        if seconds and seconds <= longest and seconds > worst then
            worst, place, worstLeft = seconds, links[i].to, left
        end
    end
    return soonest, place, worstLeft, count == 1
end

--- Seconds to the nearest door for who flies to a place, if it is a flight master of a continent.
local function GetSecondsThrough(routes, place, continent, north, west)
    local details = places[place]
    if details.stop == "FLIGHT" and World:GetContinent(details.lands[1]) == continent then
        return GetShortestFlight(routes, place, north, west) + routes.seconds[place]
    end
    return math.huge
end

--- The same for who is on a flight and nobody saw where it left from: any flight master of the continent will do.
--- @param continent number
--- @return number|nil soonest
--- @return number|nil place see World:GetRideSeconds
--- @return number|nil left
function World:GetFlyingSeconds(routes, continent, north, west)
    local soonest = math.huge
    for place in pairs(routes.seconds) do
        soonest = math.min(soonest, GetSecondsThrough(routes, place, continent, north, west))
    end
    if soonest == math.huge then
        return nil
    end
    local longest, worst, worstPlace = soonest * GOOD_RIDE_TIMES + GOOD_WAY_SECONDS, -1, nil
    for place in pairs(routes.seconds) do
        local seconds = GetSecondsThrough(routes, place, continent, north, west)
        if seconds <= longest and seconds > worst then
            worst, worstPlace = seconds, place
        end
    end
    return soonest, worstPlace, GetDistance(places[worstPlace], north, west) / FLIGHT_SPEED * FLIGHT_DETOUR
end

--- How many yards somebody got closer to a point, or minus infinity if the way through it takes too long. Closer is in
--- a straight line: the squares of the ground are too big to tell it of a few steps.
local function GetGain(point, ground, secondsPerYard, longest, north, west, toNorth, toWest)
    if GetYards(point, ground, north, west) * secondsPerYard > longest then
        return -math.huge
    end
    return GetDistance(point, north, west) - GetDistance(point, toNorth, toWest)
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
            local ground = routes.grounds[i]
            local gain = GetGain(door, ground, secondsPerYard, longest, north, west, toNorth, toWest)
            approach = math.max(approach, gain)
        end
    end
    local near, grounds = placesOfLand[land], groundOfPlace[land]
    for i = 1, near and #near or 0 do
        local place = near[i]
        local left = longest - (routes.seconds[place] or math.huge)
        local gain = GetGain(places[place], grounds[place], secondsPerYard, left, north, west, toNorth, toWest)
        approach = math.max(approach, gain)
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

--- Seconds to the nearest door from the worst place of a zone, looking at points all over its map, without the ones
--- where nobody can be and the lands that are closed to the traveler. Infinite if there is no way from any of them, or
--- if no point is left.
local function GetWorstSeconds(routes, zone)
    local map, worst = zones[zone], nil
    for row = 1, GRID_POINTS do
        for column = 1, GRID_POINTS do
            local north = map.south + (map.north - map.south) * (row - 0.5) / GRID_POINTS
            local west = map.east + (map.west - map.east) * (column - 0.5) / GRID_POINTS
            local land = World:GetLand(zone, north, west)
            local seconds = World:GetSeconds(routes, land, north, west)
            local isOpen = seconds or not IsClosedTo(land, routes.traveler.faction)
            if isOpen and IsWalkable(land, north, west) then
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
