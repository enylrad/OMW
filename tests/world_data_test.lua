local suite = ...
local test, equal = suite.test, suite.equal

-- Flights of the Alliance timed in the game, in seconds: { from, to, seconds }, with the numbers of the flight masters.
local TIMED_FLIGHTS = {
    { 5, 2, 112 },
    { 2, 5, 113 },
    { 32, 39, 157 },
    { 2, 6, 259.2 },
    { 2, 19, 244.4 },
    { 6, 2, 210.3 },
    { 79, 39, 103 },
    { 27, 26, 85 },
    { 26, 32, 675 },
    { 6, 7, 128 },
    { 32, 37, 334 },
    { 2, 12, 116 },
    { 26, 37, 291 },
    { 2, 7, 342.5 },
    { 7, 19, 490 },
    { 2, 14, 443.2 },
    { 2, 3276, 244.6 },
    { 6, 3276, 282.4 },
}
local TOLERANCE = 0.015 -- of the time

test("the flights last what they do in the game", function()
    local data = suite.load().WorldData
    for _, flight in ipairs(TIMED_FLIGHTS) do
        local from, to, timed = unpack(flight)
        local seconds
        for _, link in ipairs(data.links) do
            if data.places[link.from].taxiNode == from and data.places[link.to].taxiNode == to then
                seconds = link.seconds
            end
        end
        local label = from .. " > " .. to .. ": " .. tostring(seconds)
        equal(seconds ~= nil and math.abs(seconds - timed) <= timed * TOLERANCE, true, label)
    end
end)

test("no flight is faster than the straight line, so none is ruled out while it lasts", function()
    local world = suite.login().World
    local data, routes = suite.load().WorldData, { seconds = {}, traveler = { flightFactor = 1 } }
    for place in ipairs(data.places) do
        routes.seconds[place] = 0
    end
    for i, link in ipairs(data.links) do
        if link.kind ~= "RIDE" then
            local from, to = data.places[link.from], data.places[link.to]
            routes.traveler.faction = to.faction or from.faction or "Alliance"
            local straight = math.sqrt((from.north - to.north) ^ 2 + (from.west - to.west) ^ 2) / 30
            equal(straight <= link.seconds + 30, true, "link " .. i .. ": " .. straight .. ", " .. link.seconds)
            local soonest = world:GetRideSeconds(routes, true, link.from, link.seconds, to.north, to.west)
            equal(soonest, 0, "link " .. i .. ", landing")
        end
    end
end)

test("every place is in a continent, also the ones in a piece of a zone", function()
    local world = suite.login().World
    for i, place in ipairs(suite.load().WorldData.places) do
        equal(type(world:GetContinent(place.lands[1])), "number", "place " .. i)
    end
end)

test("a boat takes the crossing, and as much as a whole turn of waiting", function()
    local world = suite.login().World
    local theramore = { north = -4016, west = -4741, land = 1445 }
    local traveler = { secondsPerYard = 1, flightFactor = 1, waitFactor = 0, faction = "Alliance", known = {} }
    local function FromMenethil()
        return world:GetSeconds(world:FindRoutes({ theramore }, traveler), 1437, -3905, -586)
    end
    equal(FromMenethil(), 89)
    traveler.waitFactor = 1
    equal(FromMenethil(), 89 + 342)
    traveler.faction = "Horde"
    equal(FromMenethil() > 10000, true, "on foot to the boat of Booty Bay, and across Kalimdor")
end)

test("the world of the game is there from the start", function()
    local world = suite.login().World
    local lakeshire = { north = -9429, west = -2231, land = 1433 }
    local traveler = {
        secondsPerYard = 1,
        flightFactor = 1,
        waitFactor = 0,
        faction = "Alliance",
        known = suite.EVERY_FLIGHT,
        fliesOver = true,
    }
    local seconds = world:GetSeconds(world:FindRoutes({ lakeshire }, traveler), 1453, -8833, 479)
    equal(seconds, 113, "from the flight master of Stormwind")
end)

--- Minutes on foot at 7 yards per second, without a flight nor a wait, from somewhere to a dungeon.
local function GetMinutes(world, activity, zone, north, west)
    local traveler = { secondsPerYard = 1 / 7, flightFactor = 1, waitFactor = 0, faction = "Alliance", known = {} }
    local routes = world:FindRoutes(world:GetDoors(activity), traveler)
    local seconds = world:GetSeconds(routes, world:GetLand(zone, north, west), north, west)
    return seconds and math.floor(seconds / 60 + 0.5)
end

test("the ground has a character for each square, and somewhere to be in each land", function()
    local ns = suite.login()
    local ground, rectangles = ns.GroundData, {}
    for zone, map in pairs(ns.WorldData.zones) do
        rectangles[zone] = map
    end
    for _, piece in ipairs(ns.WorldData.pieces) do
        rectangles[piece.land] = piece
    end
    for land, measured in pairs(ground.lands) do
        local map = rectangles[land]
        local squares = math.ceil((map.north - map.south) / ground.cell)
            * math.ceil((map.west - map.east) / ground.cell)
        equal(#measured.walkable, squares, land)
        equal(measured.walkable:find("#") ~= nil, true, land)
        for _, point in ipairs(measured.points) do
            equal(#point.ratios, squares, land .. ": " .. point.north .. ", " .. point.west)
        end
    end
end)

test("the ground knows the way around what a straight line goes through", function()
    local world = suite.login().World
    local traveler = { secondsPerYard = 1, flightFactor = 1, waitFactor = 0, faction = "Alliance", known = {} }
    local function GetYards(activity, zone, north, west)
        return world:GetSeconds(world:FindRoutes(world:GetDoors(activity), traveler), zone, north, west)
    end
    local STOCKADES, STORMWIND = 802, 1453
    local yards = GetYards(STOCKADES, STORMWIND, -8584, 1211)
    equal(yards > 550 and yards < 850, true, "406 in a straight line from the harbor, and 786 were walked: " .. yards)

    local BLACKROCK_DEPTHS, SEARING_GORGE = 811, 1427
    yards = GetYards(BLACKROCK_DEPTHS, SEARING_GORGE, -6559, -1169)
    equal(yards > 1500 and yards < 2100, true, "664 in a straight line, and 1852 down to its door: " .. yards)

    local WAILING_CAVERNS, BARRENS = 796, 1413
    yards = GetYards(WAILING_CAVERNS, BARRENS, -437, -2596)
    equal(yards > 1100 and yards < 1500, true, "495 in a straight line, and 1309 through its cave: " .. yards)
end)

test("one can walk from zone to zone", function()
    local world = suite.login().World
    local DEADMINES, WAILING_CAVERNS = 799, 796
    equal(GetMinutes(world, DEADMINES, 1453, -8833, 479), 7, "from Stormwind")
    equal(GetMinutes(world, WAILING_CAVERNS, 1454, 1600, -4400), 10, "from Orgrimmar, and through its cave")
end)

test("one can walk to the zones that are new in Forever, and out of them", function()
    local world = suite.login().World
    local KROLDOK, MARAUDON, ZUL_FARRAK = 1986, 809, 808
    equal(GetMinutes(world, KROLDOK, 1433, -9200, -2300), 5, "from Redridge to Riverglades")
    equal(GetMinutes(world, KROLDOK, 1418, -6634, -2180), 6, "from the Badlands to Riverglades")
    equal(GetMinutes(world, KROLDOK, 1435, -10200, -4400), 8, "from the Swamp of Sorrows to Riverglades")
    equal(GetMinutes(world, MARAUDON, 2652, -2500, 1200), 6, "from Shen'dralas, by Desolace")
    equal(GetMinutes(world, ZUL_FARRAK, 2482, 5000, -2000), 61, "from Mount Hyjal, by the gorge of Winterspring")
end)

test("who is in Feralas has a latest to every dungeon, also the Horde, who has no way out of the island", function()
    local ns = suite.login()
    local FERALAS = 1444
    for activity, doors in pairs(ns.WorldData.doors) do
        ns.Estimate:SetDoors(doors)
        for _, faction in ipairs({ "Alliance", "Horde" }) do
            local _, latest = ns.Estimate:FromZone({ faction = faction, level = 45, class = "WARRIOR" }, FERALAS)
            equal(latest ~= nil, true, faction .. ", " .. activity)
        end
    end
end)

test("a dungeon that is new in Forever has the door that was found in the game", function()
    local ns = suite.login()
    local CITY_OF_DALARAN, ALTERAC, HILLSBRAD = 1983, 1416, 1424
    ns.Estimate:SetDoors(ns.World:GetDoors(CITY_OF_DALARAN))
    local traveler = { faction = "Alliance", level = 30, class = "WARRIOR" }
    local soonest = ns.Estimate:FromPoint(traveler, ALTERAC, 376, 523)
    equal(math.floor(soonest), 0, "at the door")
    local latest
    soonest, latest = ns.Estimate:FromPoint(traveler, HILLSBRAD, -711, -515)
    equal(
        { ns.Estimate:Round(soonest, latest) },
        { 3, 6 },
        "1510 yards in a straight line from Southshore, by the pass"
    )
end)

test("the door under Ironforge has the place that was found in the game", function()
    local ns = suite.login()
    local HALL_OF_THANES, IRONFORGE = 1984, 1455
    ns.Estimate:SetDoors(ns.World:GetDoors(HALL_OF_THANES))
    local traveler = { faction = "Alliance", level = 15, class = "PALADIN" }
    equal(math.floor((ns.Estimate:FromPoint(traveler, IRONFORGE, -4824, -931))), 0, "at the door")
    local soonest, latest = ns.Estimate:FromPoint(traveler, IRONFORGE, -4821, -1152)
    equal({ ns.Estimate:Round(soonest, latest) }, { 0, 2 }, "221 yards in a straight line from the flight master")
end)

test("a new dungeon that nobody has walked into yet says how far it is, and never who is there", function()
    local ns = suite.login()
    local DROWNED_CITY, STRANGLETHORN = 1985, 1434
    local doors = ns.World:GetDoors(DROWNED_CITY)
    equal({ #doors, doors[1].radius, doors[1].isMeasured }, { 1, 0, false })
    ns.Estimate:SetDoors(doors)
    local traveler = { faction = "Horde", level = 38, class = "WARRIOR" }
    local soonest, latest = ns.Estimate:FromPoint(traveler, STRANGLETHORN, -12410, 145)
    equal({ ns.Estimate:Round(soonest, latest) }, { 2, 4 }, "720 yards in a straight line, from Grom'gol")
end)

test("only a druid counts on the flight of Nighthaven", function()
    local ns = suite.login()
    local MOONGLADE, DARNASSUS = 1450, 1457
    ns.Estimate:SetDoors({ { north = 9950, west = 2280, land = DARNASSUS } })
    local function GetSoonest(class)
        return (ns.Estimate:FromPoint({ faction = "Alliance", level = 20, class = class }, MOONGLADE, 7794, -2403))
    end
    equal(GetSoonest("DRUID") < GetSoonest("PRIEST"), true)
    equal(GetSoonest("PRIEST"), GetSoonest(nil))
end)

test("from where each teleport arrives there is a way on", function()
    local ns = suite.login()
    local DEADMINES = 799
    for _, faction in ipairs({ "Alliance", "Horde" }) do
        for _, teleport in ipairs(ns.Teleport.LEARNED) do
            local routes = ns.World:FindRoutes(ns.World:GetDoors(DEADMINES), {
                secondsPerYard = 1,
                flightFactor = 1,
                waitFactor = 0,
                faction = faction,
                class = teleport.class,
                known = suite.EVERY_FLIGHT,
                fliesOver = true,
            })
            local isTheirs = not teleport.faction or teleport.faction == faction
            local seconds = ns.World:GetSeconds(routes, teleport.land, teleport.north, teleport.west)
            equal(seconds ~= nil or not isTheirs, true, faction .. ", " .. teleport.spell)
        end
    end
end)

test("each teleport arrives inside of its zone, and a druid as far from their flight master as it was timed", function()
    local ns = suite.login()
    local MOONGLADE, TIMED_SECONDS, NIGHT_ELF_SPEED = 1450, 49, 7.14
    for _, teleport in ipairs(ns.Teleport.LEARNED) do
        local zone = ns.WorldData.zones[teleport.land]
        local isNorth = teleport.north <= zone.north and teleport.north >= zone.south
        local isWest = teleport.west <= zone.west and teleport.west >= zone.east
        equal(isNorth and isWest, true, teleport.spell)
        if teleport.land == MOONGLADE then
            local NIGHTHAVEN_NORTH, NIGHTHAVEN_WEST = 7794, -2403
            local yards = math.sqrt((teleport.north - NIGHTHAVEN_NORTH) ^ 2 + (teleport.west - NIGHTHAVEN_WEST) ^ 2)
            equal(math.abs(yards / NIGHT_ELF_SPEED - TIMED_SECONDS) < 3, true, yards)
        end
    end
end)

test("every zone with a flight master or a door is joined to the world", function()
    local ns = suite.login()
    local data, routes = ns.WorldData, {}
    for _, faction in ipairs({ "Alliance", "Horde" }) do
        local traveler =
            { secondsPerYard = 1, flightFactor = 1, waitFactor = 0, known = suite.EVERY_FLIGHT, fliesOver = true }
        traveler.takesShortcuts = true
        traveler.faction, traveler.class = faction, "DRUID" -- there are flight masters only for them
        routes[faction] = ns.World:FindRoutes(data.doors[799], traveler)
    end
    for i, place in ipairs(data.places) do
        local isJoined = false
        for faction in pairs(routes) do
            local isTheirs = not place.faction or place.faction == faction
            isJoined = isJoined or isTheirs and routes[faction].seconds[i] ~= nil
        end
        equal(isJoined, true, "place " .. i)
    end
end)

test("there is a way from its capital to every town where a faction can go", function()
    local ns = suite.login()
    local CAPITALS = { Alliance = { 1453, -8833, 479 }, Horde = { 1454, 1678, -4316 } } -- Stormwind and Orgrimmar
    for faction, capital in pairs(CAPITALS) do
        local count = 0
        for _, town in ipairs(ns.World:GetTowns(faction)) do
            ns.Estimate:SetDoors(ns.World:GetTownDoors(town.area, faction))
            local traveler = { faction = faction, level = 60, class = "WARRIOR" }
            local _, latest = ns.Estimate:FromPoint(traveler, unpack(capital))
            equal(latest ~= nil, true, faction .. ", " .. town.area)
            count = count + 1
        end
        equal(count > 30, true, faction)
    end
end)

test("the stone of a dungeon is outside of its door, and not far", function()
    local ns = suite.login()
    local FARTHEST = 400
    local count = 0
    for activity, stone in pairs(ns.WorldData.stones) do
        local door = ns.World:GetDoors(activity)[1]
        local yards = math.sqrt((stone.north - door.north) ^ 2 + (stone.west - door.west) ^ 2)
        equal(yards > door.radius and yards < FARTHEST and stone.continent == door.continent, true, activity)
        count = count + 1
    end
    equal(count, 6)
end)

test("the flight masters of a level are the ones that somebody of it had in the game", function()
    local ns = suite.login()
    local known = {}
    ns.World:ForEachFlightUpTo(40 - 5, false, function(place)
        local details = ns.WorldData.places[place]
        known[details.taxiNode or 0] = true
    end)
    local BOOTY_BAY, SOUTHSHORE, REFUGE_POINTE, THELSAMAR = 19, 14, 16, 8
    for _, node in ipairs({ BOOTY_BAY, SOUTHSHORE, REFUGE_POINTE, THELSAMAR }) do
        equal(known[node], true, node)
    end
    local AERIE_PEAK, THORIUM_POINT, NETHERGARDE, CHILLWIND, MOONGLADE = 43, 74, 45, 66, 49
    for _, node in ipairs({ AERIE_PEAK, THORIUM_POINT, NETHERGARDE, CHILLWIND, MOONGLADE }) do
        equal(known[node], nil, node)
    end
end)

test("the towns are where the hearthstones go", function()
    local GOLDSHIRE, STORMWIND_CITY = 87, 1519
    local world = suite.login().World
    equal({ world:GetHome(GOLDSHIRE) }, { 1429, -9480, 64 })
    equal({ world:GetHome(STORMWIND_CITY) }, { 1453, -8833, 479 })
    equal({ world:GetHome(nil) }, {})
end)

-- The same of a character who had some flight masters of the Eastern Kingdoms, and not others that are on the way.
local HAD, MISSING = { 2, 4, 5, 6, 7, 8, 12, 14, 16, 19, 43 }, { 45, 66, 67, 71, 74, 3276 }
local TIMED_WITH_THOSE =
    { { 6, 5, 309 }, { 12, 6, 333 }, { 12, 14, 517 }, { 12, 7, 416 }, { 2, 7, 342.5 }, { 7, 19, 490 } }
local LONGEST_DIFFERENCE = 20 -- seconds

test("a long flight goes only by the flight masters that the player has", function()
    local ns = suite.login()
    local states = {}
    for _, number in ipairs(HAD) do
        states[number] = true
    end
    for _, number in ipairs(MISSING) do
        states[number] = false
    end
    local masters = ns.Flight:NewMasters(states)
    for _, flight in ipairs(TIMED_WITH_THOSE) do
        local from, to, seconds = unpack(flight)
        local told = ns.World:GetFlightSeconds(from, to, masters)
        equal(math.abs(told - seconds) <= LONGEST_DIFFERENCE, true, ("%d to %d: %d"):format(from, to, told))
    end
end)

test("without a way by the flight masters that the player has, the flight is the usual one", function()
    local LAKESHIRE, IRONFORGE = 5, 6
    local ns = suite.login()
    local function Get(states)
        return ns.World:GetFlightSeconds(IRONFORGE, LAKESHIRE, ns.Flight:NewMasters(states))
    end
    equal({ Get({ [IRONFORGE] = true, [LAKESHIRE] = true }), Get({ [LAKESHIRE] = true }), Get({}) }, { 201, 201, 201 })
end)
