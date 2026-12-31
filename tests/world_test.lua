local suite = ...
local test, equal = suite.test, suite.equal

--[[
    A made-up world, with every place on a line and distances easy to add:

      PLAIN 0 to 1000   pass   HILLS 1000 to 3000   sea   ISLE 5000 to 6000      ROCK 9000
      city 0          at 1000  dock 2000, keep 3000       dock 5000, camp 6000   with nothing
]]
local PLAIN, HILLS, ISLE, ROCK = 1, 2, 3, 4
local CITY, PASS, DOCK, KEEP, ISLE_DOCK, CAMP = 1, 2, 3, 4, 5, 6

local function MakePlaces()
    return {
        [CITY] = { north = 0, west = 0, lands = { PLAIN } },
        [PASS] = { north = 1000, west = 0, lands = { PLAIN, HILLS } },
        [DOCK] = { north = 2000, west = 0, lands = { HILLS } },
        [KEEP] = { north = 3000, west = 0, lands = { HILLS } },
        [ISLE_DOCK] = { north = 5000, west = 0, lands = { ISLE } },
        [CAMP] = { north = 6000, west = 0, lands = { ISLE } },
    }
end

--- Somebody who needs a second for each yard, and knows no flight.
local function MakeTraveler(changes)
    local traveler = { secondsPerYard = 1, flightFactor = 1, waitFactor = 0, faction = "Alliance", known = {} }
    for field, value in pairs(changes or {}) do
        traveler[field] = value
    end
    return traveler
end

--- Returns a function that gives the seconds from a point of a land to the doors.
local function Travel(links, doors, traveler, places)
    local world = suite.load().World
    world:SetData({ places = places or MakePlaces(), links = links })
    local routes = world:FindRoutes(doors, traveler or MakeTraveler())
    return function(land, north, west)
        return world:GetSeconds(routes, land, north, west or 0)
    end
end

local CITY_DOOR = { north = 100, west = 0, land = PLAIN }
local KEEP_DOOR = { north = 2900, west = 0, land = HILLS }
local CAMP_DOOR = { north = 5900, west = 0, land = ISLE }

local function Flight(from, to, seconds, kind)
    return { from = from, to = to, seconds = seconds, kind = kind or "FLIGHT" }
end

local function Ride(from, to, seconds, wait)
    return { from = from, to = to, seconds = seconds, wait = wait, kind = "RIDE" }
end

test("in the same land it is the distance, in a straight line", function()
    local seconds = Travel({}, { CITY_DOOR })
    equal(seconds(PLAIN, 400), 300)
    equal(seconds(PLAIN, 400, 400), 500)
    equal(seconds(PLAIN, 100), 0)
end)

--- The ground of the plain, in cells of 500 yards, two from north to south and two from west to east. A character is a
--- ratio: "#" is a straight line, and each one after it is twice the one before, so "$" is 2 and "%" is 4.
--- @param walkable string|nil a "#" for each square where somebody can be, and a "." for the others
local function MakeGround(points, walkable)
    local plain = { walkable = walkable or "####", points = points }
    return { cell = 500, step = 2, usual = 3, lands = { [PLAIN] = plain } }
end

--- The same as Travel, in a plain of 1000 yards by 1000 whose ground was measured towards some points.
local function TravelOnGround(points, doors, walkable)
    local world = suite.load().World
    local zones = { [PLAIN] = { continent = 1, north = 1000, south = 0, west = 500, east = -500 } }
    world:SetData({ places = MakePlaces(), links = {}, zones = zones }, MakeGround(points, walkable))
    local routes = world:FindRoutes(doors, MakeTraveler())
    return function(land, north, west)
        return world:GetSeconds(routes, land, north, west or 0)
    end,
        world,
        routes
end

test("where the ground was measured, the way is as much longer as it says there", function()
    local seconds = TravelOnGround({ { north = 100, west = 0, ratios = "$$##" } }, { CITY_DOOR })
    equal(seconds(PLAIN, 750, 250), 2 * math.sqrt(650 ^ 2 + 250 ^ 2), "in the middle of a cell to the north")
    equal(seconds(PLAIN, 250), 150, "between the two cells of the south")
    equal(seconds(PLAIN, 500), 1.5 * 400, "halfway from one to the other")
    equal(seconds(PLAIN, 1000), 2 * 900, "at the edge, where there is nothing beyond")
end)

test("towards a point that nobody measured, it is what is usual", function()
    local seconds = TravelOnGround({ { north = 700, west = 0, ratios = "####" } }, { CITY_DOOR })
    equal(seconds(PLAIN, 300), 3 * 200)
end)

test("a door that was seen some yards from where it was measured is the same one", function()
    local measured = { { north = 130, west = 0, ratios = "$$$$" } }
    equal(TravelOnGround(measured, { CITY_DOOR })(PLAIN, 300), 2 * 200)
end)

test("the way to a pass goes on the ground too, and from there to the door", function()
    local measured = { { north = 1000, west = 0, ratios = "$$$$" } }
    equal(TravelOnGround(measured, { KEEP_DOOR })(PLAIN, 600), 2 * 400 + 3 * 1900)
end)

test("nobody is looked for where nobody can be", function()
    local measured = { { north = 100, west = 0, ratios = "####" } }
    local function GetWorst(walkable)
        local _, world, routes = TravelOnGround(measured, { CITY_DOOR }, walkable)
        return select(2, world:GetZoneSeconds(routes, PLAIN))
    end
    equal(GetWorst("####"), math.sqrt(800 ^ 2 + 400 ^ 2), "the points are 100 yards from the edges at most")
    equal(GetWorst("..##"), math.sqrt(400 ^ 2 + 400 ^ 2), "the north is a mountain")
    equal(GetWorst("...."), nil)
end)

test("whoever goes around a mountain is on a good way, and gets closer in a straight line", function()
    local _, world, routes = TravelOnGround({ { north = 100, west = 0, ratios = "$$$$" } }, { CITY_DOOR })
    equal(world:GetApproach(routes, PLAIN, 700, 0, 650, 0), 50)
end)

test("the way to another land goes through the pass", function()
    local seconds = Travel({}, { KEEP_DOOR })
    equal(seconds(PLAIN, 0), 2900)
    equal(seconds(PLAIN, 1000, 500), 500 + 1900)
end)

test("without a pass, a flight or a boat there is no way", function()
    local seconds = Travel({}, { CAMP_DOOR })
    equal(seconds(HILLS, 3000), nil, "nobody walks over the sea")
    equal(seconds(ISLE, 5000), 900)
    equal(seconds(ROCK, 9000), nil, "a land with nothing in it")
    equal(seconds(nil, 0), nil, "a land that is not known")
end)

test("a door in a land without places is reached only from there", function()
    local seconds = Travel({}, { { north = 9000, west = 0, land = ROCK } })
    equal(seconds(ROCK, 9010), 10)
    equal(seconds(HILLS, 3000), nil)
end)

test("a flight is for who knows both ends, and only in its direction", function()
    local links = { Flight(CITY, KEEP, 200) }
    local known = { [CITY] = true, [KEEP] = true }
    equal(Travel(links, { KEEP_DOOR }, MakeTraveler({ known = known }))(PLAIN, 0), 300)
    equal(Travel(links, { KEEP_DOOR }, MakeTraveler({ known = suite.EVERY_FLIGHT, fliesOver = true }))(PLAIN, 0), 300)
    equal(Travel(links, { KEEP_DOOR }, MakeTraveler({ known = { [CITY] = true } }))(PLAIN, 0), 2900)
    equal(Travel(links, { CITY_DOOR }, MakeTraveler({ known = known }))(HILLS, 3000), 2900)
end)

test("walking away from the door to take a flight is the way when it is shorter", function()
    local seconds = Travel(
        { Flight(CITY, KEEP, 200) },
        { KEEP_DOOR },
        MakeTraveler({ known = suite.EVERY_FLIGHT, fliesOver = true })
    )
    equal(seconds(PLAIN, 500), 500 + 200 + 100)
    equal(seconds(PLAIN, 900), 900 + 200 + 100)
    equal(seconds(HILLS, 2500), 400)
end)

test("the flight that does not land on the way is only for who knows every flight", function()
    local links = { Flight(CITY, DOCK, 200), Flight(DOCK, KEEP, 200), Flight(CITY, KEEP, 350, "LONG_FLIGHT") }
    local known = { [CITY] = true, [DOCK] = true, [KEEP] = true }
    equal(Travel(links, { KEEP_DOOR }, MakeTraveler({ known = known }))(PLAIN, 0), 480, "20 less by not landing")
    equal(Travel(links, { KEEP_DOOR }, MakeTraveler({ known = suite.EVERY_FLIGHT, fliesOver = true }))(PLAIN, 0), 450)
end)

test("a boat takes what the crossing lasts, and the part of the wait that is asked for", function()
    local links = { Ride(DOCK, ISLE_DOCK, 60, 300) }
    equal(Travel(links, { CAMP_DOOR })(HILLS, 2000), 60 + 900)
    equal(Travel(links, { CAMP_DOOR }, MakeTraveler({ waitFactor = 1 }))(HILLS, 2000), 60 + 300 + 900)
end)

test("a faster traveler takes less on the ground, and one with the perk less in the air", function()
    local fast =
        MakeTraveler({ secondsPerYard = 0.5, flightFactor = 0.8, known = suite.EVERY_FLIGHT, fliesOver = true })
    equal(Travel({ Flight(CITY, KEEP, 200) }, { KEEP_DOOR }, fast)(PLAIN, 100), 50 + 160 + 50)
end)

test("a place of the other faction is not on the way", function()
    local places = MakePlaces()
    places[DOCK].faction = "Horde"
    local links = { Ride(DOCK, ISLE_DOCK, 60, 300) }
    equal(Travel(links, { CAMP_DOOR }, MakeTraveler(), places)(HILLS, 2000), nil)
    equal(Travel(links, { CAMP_DOOR }, MakeTraveler({ faction = "Horde" }), places)(HILLS, 2000), 960)
end)

test("with several doors, it is the nearest one to each", function()
    local seconds = Travel({}, { CITY_DOOR, KEEP_DOOR })
    equal(seconds(PLAIN, 0), 100)
    equal(seconds(HILLS, 3000), 100)
end)

test("asking from everywhere, a thousand times, leaves no garbage", function()
    local seconds = Travel({ Ride(DOCK, ISLE_DOCK, 60, 300) }, { CITY_DOOR, CAMP_DOOR })
    collectgarbage("collect")
    collectgarbage("stop")
    local before = collectgarbage("count")
    for i = 1, 1000 do
        seconds(HILLS, i)
    end
    local after = collectgarbage("count")
    collectgarbage("restart")
    equal(after - before < 1, true, "kilobytes: " .. after - before)
end)

test("an island of a zone is not the zone", function()
    local world = suite.load().World
    world:SetData({
        places = {},
        links = {},
        pieces = { { land = 101, zone = PLAIN, north = 300, south = 100, west = 50, east = -50 } },
    })
    equal(world:GetLand(PLAIN, 200, 0), 101)
    equal(world:GetLand(PLAIN, 400, 0), PLAIN)
    equal(world:GetLand(PLAIN, 200, 60), PLAIN)
    equal(world:GetLand(HILLS, 200, 0), HILLS)
    equal(world:GetLand(nil, 200, 0), nil)
    equal(world:GetLand(PLAIN), PLAIN, "somebody without a place")
end)

--- The steps of the way from a point, each as { kind, stop, north of where it ends, land after it, seconds }.
local function GetSteps(links, doors, traveler, land, north)
    local world = suite.load().World
    world:SetData({ places = MakePlaces(), links = links })
    local routes, steps = world:FindRoutes(doors, traveler or MakeTraveler()), {}
    local seconds, start = world:GetSeconds(routes, land, north, 0)
    world:AddSteps(steps, routes, start, seconds, land)
    for i, step in ipairs(steps) do
        steps[i] = { step.kind, step.stop or "", step.point.north, step.land, step.seconds }
    end
    return steps
end

test("the steps of a way are its passes, what is taken and the door", function()
    local links = { Ride(DOCK, ISLE_DOCK, 100, 60) }
    equal(GetSteps(links, { CAMP_DOOR }, MakeTraveler({ waitFactor = 0.5 }), PLAIN, 400), {
        { "WALK", "PASS", 1000, HILLS, 600 },
        { "WALK", "TRAM", 2000, HILLS, 1000 },
        { "TRAM", "", 5000, ISLE, 130 },
        { "WALK", "DOOR", 5900, ISLE, 900 },
    })
end)

test("in the land of the door there is only one step", function()
    equal(GetSteps({}, { CITY_DOOR }, nil, PLAIN, 400), { { "WALK", "DOOR", 100, PLAIN, 300 } })
end)

test("two flights in a row are one, as nobody has to do anything between them", function()
    local traveler = MakeTraveler({ known = { [CITY] = true, [KEEP] = true, [CAMP] = true } })
    local links = { Flight(CITY, KEEP, 50), Flight(KEEP, CAMP, 70) }
    equal(GetSteps(links, { CAMP_DOOR }, traveler, PLAIN, 10), {
        { "WALK", "FLIGHT", 0, PLAIN, 10 },
        { "FLIGHT", "", 6000, ISLE, 100 },
        { "WALK", "DOOR", 5900, ISLE, 100 },
    })
end)

test("a place that is only on the way to another one is no step", function()
    local world = suite.load().World
    local measured = {
        { north = 100, west = 0, ratios = "%%%%" }, -- the door, with a mountain before it
        { north = 0, west = 0, ratios = "####" }, -- the city
    }
    local places = MakePlaces()
    local zones = { [PLAIN] = { continent = 1, north = 1000, south = 0, west = 500, east = -500 } }
    world:SetData({ places = places, links = {}, zones = zones }, MakeGround(measured))
    local routes, steps = world:FindRoutes({ CITY_DOOR }, MakeTraveler()), {}
    local seconds, start = world:GetSeconds(routes, PLAIN, 900, 0)
    equal({ seconds, start }, { 900 + 400, CITY }, "around the mountain, by the city")
    world:AddSteps(steps, routes, start, seconds, PLAIN)
    equal({ #steps, steps[1].stop, steps[1].seconds }, { 1, "DOOR", 1300 })
end)
