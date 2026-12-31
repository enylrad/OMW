local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

--[[
    A made-up world on a line, in yards. The capital of the Alliance and a zone are 7000 apart, with a zone between them
    that nobody can cross on foot:

      STORMWIND            FAR                    PLAIN   pass   HILLS             ISLE
      flight 0             flight 20000           flight 7000     dock 9000        dock 30000
                                                  7000 to 8000    8000 to 9000
]]
local STORMWIND, ORGRIMMAR, FAR, PLAIN, HILLS, ISLE = 1453, 1454, 1, 2, 3, 4

local PLACES = {
    { north = 0, west = 0, lands = { STORMWIND }, stop = "FLIGHT", faction = "Alliance", taxiNode = 10 },
    { north = 20000, west = 0, lands = { FAR }, stop = "FLIGHT", taxiNode = 20 },
    { north = 7000, west = 0, lands = { PLAIN }, stop = "FLIGHT", taxiNode = 30 },
    { north = 8000, west = 0, lands = { PLAIN, HILLS } },
    { north = 9000, west = 0, lands = { HILLS }, stop = "BOAT" },
    { north = 30000, west = 0, lands = { ISLE }, stop = "BOAT" },
    { north = -5000, west = 0, lands = { ORGRIMMAR }, stop = "FLIGHT", faction = "Horde" },
    { north = -8992, west = 849, lands = { STORMWIND }, faction = "Alliance" }, -- the tower, where a mage arrives
}
local LINKS = {
    { from = 1, to = 3, seconds = 240, kind = "FLIGHT" },
    { from = 2, to = 1, seconds = 600, kind = "FLIGHT" },
    { from = 2, to = 3, seconds = 720, kind = "LONG_FLIGHT" },
    { from = 6, to = 5, seconds = 100, wait = 300, kind = "RIDE" },
    { from = 8, to = 3, seconds = 200, wait = 0, kind = "RIDE" },
}
local ZONES = {
    [PLAIN] = { north = 8000, south = 7000, west = 500, east = -500, continent = 0, level = 14 },
    [HILLS] = { north = 9000, south = 8000, west = 500, east = -500, continent = 0 },
    [FAR] = { north = 20500, south = 19500, west = 500, east = -500, continent = 0 },
    [ISLE] = { north = 30500, south = 29500, west = 500, east = -500, continent = 1 },
}
local PLAIN_DOOR = { north = 7700, west = 0, continent = 0, land = PLAIN }

local function Round(seconds)
    return seconds and math.floor(seconds + 0.5)
end

--- Returns a function that gives { soonest, latest } from a point, in whole seconds, for somebody of the Alliance.
local function Start(links)
    local ns = suite.load()
    ns.World:SetData({ places = PLACES, links = links or LINKS, zones = ZONES })
    ns.Estimate:SetDoors({ PLAIN_DOOR })
    return function(land, north, level, class, faction, race)
        local traveler = { faction = faction or "Alliance", level = level, class = class, race = race }
        local soonest, latest = ns.Estimate:FromPoint(traveler, land, north, 0)
        return { Round(soonest), Round(latest) }
    end
end

--- The same with the world of the game, for the doors of one of its dungeons.
local function StartInGame(activity)
    local ns = suite.login()
    ns.Estimate:SetDoors(ns.World:GetDoors(activity))
    return function(land, north, west, level, class)
        local traveler = { faction = "Alliance", level = level, class = class }
        local soonest, latest = ns.Estimate:FromPoint(traveler, land, north, west)
        return { Round(soonest), Round(latest) }
    end
end

test("on the ground it depends on the level and the class", function()
    local get = Start()
    equal(get(PLAIN, 6300, 19, "WARRIOR"), { 200, 312 }, "1400 yards on foot")
    equal(get(PLAIN, 6300, 40, "WARRIOR"), { 125, 312 }, "maybe with a mount")
    equal(get(PLAIN, 6300, 45, "WARRIOR"), { 125, 195 }, "a few levels later almost anybody has one")
    equal(get(PLAIN, 6300, 60, "WARRIOR"), { 100, 195 }, "with one or the other")
    equal(get(PLAIN, 6300, 19, "DRUID"), { 200, 312 })
    equal(get(PLAIN, 6300, 20, "DRUID"), { 154, 312 }, "maybe as a cat with its talent")
    equal(get(PLAIN, 6300, 30, "DRUID"), { 143, 223 }, "in travel form")
    equal(get(PLAIN, 6300, 20, "HUNTER"), { 154, 240 })
end)

test("some races may be faster, but nobody is sure of it", function()
    local get = Start()
    local TAUREN, WINDSHAPER = 6, 96
    equal(get(PLAIN, 6300, 19, "WARRIOR", "Horde", TAUREN), { 140, 312 }, "a tauren gets faster while running")
    equal(get(PLAIN, 6300, 40, "WARRIOR", "Horde", TAUREN), { 125, 312 }, "a mount is better")
    equal(get(PLAIN, 6300, 19, "WARRIOR", "Horde", WINDSHAPER), { 186, 312 }, "with the blessing of the elements")
    equal(get(PLAIN, 6300, 60, "WARRIOR", "Horde", WINDSHAPER), { 93, 195 }, "also with a mount")
end)

test("without the level or the class the range is as wide as it can be", function()
    equal(Start()(PLAIN, 6300), { 100, 312 })
end)

test("a flight has no stops only for who knows them all", function()
    local get = Start()
    equal(get(STORMWIND, 0, 20), { 240 + 100, 240 + 130 + 74 }, "a fifth more is lost on the way")
    equal(get(FAR, 20000, 20), { 720 + 100, 600 + 240 - 20 + 130 + 180 }, "but nobody loses more than three minutes")
end)

test("nobody is sure to have the flight master of a zone until they are 5 levels above it", function()
    local get = Start()
    equal(get(STORMWIND, 0, 19), { 340, 444 })
    equal(
        get(STORMWIND, 0, 18),
        { 340, 1677 + 200 + 130 + 180 },
        "also when it is the one of the dungeon: by the tower"
    )
    equal(get(PLAIN, 6300, 10)[2], 312, "on foot nobody needs it")
end)

test("nobody is supposed to have the flight master of a zone more than 5 levels above theirs", function()
    local get = Start()
    equal(get(STORMWIND, 0, 9), { 340, 2187 }, "240 seconds of flight, and 100 on foot")
    equal(get(STORMWIND, 0, 8), { 1290 + 200 + 100, 2187 }, "9032 yards to the tower")
    equal(get(PLAIN, 6300, 8)[1], 200, "on foot nobody needs it")
end)

--- Returns a function as the one of Start, for a warrior who has the flight masters of these places, or does not.
local function StartWithMasters()
    local ns = suite.load()
    ns.World:SetData({ places = PLACES, links = LINKS, zones = ZONES })
    ns.Estimate:SetDoors({ PLAIN_DOOR })
    return function(land, north, level, had)
        local masters = had and { key = "", places = had, flights = {} }
        local traveler = { faction = "Alliance", level = level, class = "WARRIOR", masters = masters }
        local soonest, latest = ns.Estimate:FromPoint(traveler, land, north, 0)
        return { Round(soonest), Round(latest) }
    end
end

local IN_STORMWIND, IN_FAR, IN_PLAIN = 1, 2, 3 -- the places with a flight master

test("who is known to have a flight master flies to it at any level, and who does not have it never does", function()
    local get = StartWithMasters()
    equal(get(STORMWIND, 0, 19), { 340, 444 }, "at their level almost anybody has it")
    equal(get(STORMWIND, 0, 19, { [IN_PLAIN] = false }), { 1590, 2187 }, "by the tower, as who is of level 8")
    equal(get(STORMWIND, 0, 5, { [IN_PLAIN] = true }), { 340, 444 })
    equal(get(STORMWIND, 0, 19), { 340, 444 }, "somebody else of the same level")
end)

test("who does not have the one of a capital does not fly by it", function()
    local get = StartWithMasters()
    equal(get(FAR, 20000, 19, { [IN_STORMWIND] = false, [IN_FAR] = true, [IN_PLAIN] = true }), {})
end)

test("a flight goes only by the ones that they have, also on a good day", function()
    local get = StartWithMasters()
    local all = { [IN_STORMWIND] = true, [IN_FAR] = true, [IN_PLAIN] = true }
    equal(get(FAR, 20000, 19, all), { 600 + 240 - 20 + 100, 1130 })
    equal(get(FAR, 20000, 19, { [IN_PLAIN] = true }), { 820, 1130 }, "of the one where they are nothing is known")
end)

test("who is where a flight master is has it by the time they need it", function()
    local get = StartWithMasters()
    equal(get(FAR, 20000, 19, { [IN_STORMWIND] = true, [IN_FAR] = false, [IN_PLAIN] = true }), { 920, 1130 })
end)

test("a newcomer of Ironforge does not fly to the Plaguelands, as a druid of level 40 did not", function()
    local RUINS_OF_LORDAERON, IRONFORGE = 1982, 1455
    local get = StartInGame(RUINS_OF_LORDAERON)
    local newcomer = get(IRONFORGE, -4821, -1152, 1, "PALADIN")
    equal(newcomer[1] > 20 * 60, true, "by the boats, and not in the 10 minutes of who has it: " .. newcomer[1])
    equal(get(IRONFORGE, -4821, -1152, 50, "PALADIN")[1] < 10 * 60, true)
end)

test("a boat may be leaving, or have just left", function()
    equal(
        Start()(ISLE, 30000, 20),
        { 75 + 100 + 186, 698 },
        "240 seconds of waiting, 100 aboard and 241 on foot, and a fifth more"
    )
end)

test("the ways that were walked in the game took what is told", function()
    local HILLSBRAD, DARKSHORE, ALTERAC = 1424, 1439, 1416
    local DALARAN, BLACKFATHOM, SHADOWFANG = 1983, 801, 800
    equal(StartInGame(DALARAN)(HILLSBRAD, -445, -247, 40, "DRUID"), { 105, 188 }, "from Southshore: 142")
    equal(StartInGame(BLACKFATHOM)(DARKSHORE, 4479, 722, 40, "DRUID"), { 94, 168 }, "by the coast: 101")
    equal(StartInGame(SHADOWFANG)(ALTERAC, 418, 536, 40, "DRUID"), { 134, 239 }, "straight down from Dalaran: 152")
end)

test("the journeys that were timed in the game took what is told at their start", function()
    local STORMWIND_CITY, WESTFALL, DUN_MOROGH, IRONFORGE = 1453, 1436, 1426, 1455
    local BADLANDS, ALTERAC, SILVERPINE, ASHENVALE = 1418, 1416, 1421, 1440
    local journeys = { -- the dungeon, where it began, and the seconds to the door
        { 799, STORMWIND_CITY, -8874, 583, 207 },
        { 803, WESTFALL, -11081, 1557, 674 },
        { 1984, DUN_MOROGH, -5206, 602, 243 },
        { 807, IRONFORGE, -4820, -937, 321 },
        { 1983, BADLANDS, -6098, -3303, 522 },
        { 800, ALTERAC, 418, 536, 149 },
        { 801, SILVERPINE, -233, 1512, 613 },
        { 802, ASHENVALE, 4075, 820, 762 },
    }
    local traveler = { faction = "Alliance", level = 40, class = "DRUID" }
    for _, journey in ipairs(journeys) do
        local activity, land, north, west, seconds = unpack(journey, 1, 5)
        local ns = suite.login()
        ns.Estimate:SetDoors(ns.World:GetDoors(activity))
        local soonest, latest = ns.Estimate:Round(ns.Estimate:FromPoint(traveler, land, north, west))
        local minutes = seconds / 60
        local label = activity .. ": " .. soonest .. " to " .. tostring(latest) .. ", and it took " .. minutes
        equal(soonest <= minutes and minutes <= (latest or 0), true, label)
    end
end)

test("a shortcut is for whoever may take it, and for sure only for who is of a high level", function()
    local ALTERAC, SHADOWFANG = 1416, 800
    local get = StartInGame(SHADOWFANG)
    equal(get(ALTERAC, 418, 536, 29, "WARRIOR"), { 215, 590 }, "around by Hillsbrad, at worst")
    equal(get(ALTERAC, 418, 536, 30, "WARRIOR"), { 215, 335 })
    equal(get(ALTERAC, 418, 536, nil, "WARRIOR")[2], 590)
end)

test("where only who knows every flight master gets, there is no latest", function()
    equal(Start({ LINKS[1], LINKS[3] })(FAR, 20000, 20), { 820, nil })
end)

test("where nobody gets, there is no range", function()
    local get = Start()
    equal(get(ORGRIMMAR, -5000, 20, "WARRIOR", "Horde"), {})
    equal(get(99, 0, 20), {}, "a zone that is not in the data")
end)

test("on a flight it is what is left of it, and then the way from where it lands", function()
    local ns = suite.load()
    ns.World:SetData({ places = PLACES, links = LINKS, zones = ZONES })
    ns.Estimate:SetDoors({ PLAIN_DOOR })
    local function Get(to, from, elapsed)
        local traveler = { faction = "Alliance", level = 20, class = "WARRIOR" }
        local soonest, latest = ns.Estimate:FromFlight(traveler, to, from, elapsed)
        return { Round(soonest), Round(latest) }
    end
    equal(Get(30, 20, 0), { 720 + 100, 720 + 30 + 156 }, "taking off")
    equal(Get(30, 20, 300), { 420 + 100, 420 + 30 + 156 })
    equal(Get(30, 20, 700), { 20 + 100, 20 + 30 + 156 }, "about to land")
    equal(Get(30, 20, 751), { 100 }, "it should have landed")
    equal(Get(30, 10, 60), { 180 + 100, 180 + 30 + 156 }, "another flight to the same place")
    equal(Get(30, nil, 0), { 100 }, "nobody knows where it took off")
    equal(Get(10, 30, 0), { 240 + 100 }, "a flight that is not in the data, and then another one")
    equal(Get(99, 20, 0), {}, "a place that is not in the data")
end)

--- Returns a function that gives the range of somebody who is carried, at so many yards north.
local function StartRide(faction, links)
    local ns = suite.load()
    ns.World:SetData({ places = PLACES, links = links or LINKS, zones = ZONES })
    ns.Estimate:SetDoors({ PLAIN_DOOR })
    local traveler = { faction = faction or "Alliance", level = 20, class = "WARRIOR" }
    return function(isFlight, from, elapsed, north, continent)
        local soonest, latest = ns.Estimate:FromRide(traveler, isFlight, from, elapsed, north, 0, continent or 0)
        return { Round(soonest), Round(latest) }
    end
end

test("of a flight that goes nobody knows where, the latest is from the worst place that makes sense", function()
    local get, FROM_FAR = StartRide(), 2
    equal(get(true, FROM_FAR, 0, 18500), { 720 + 100, 600 + 30 + 444 }, "to the capital, and to the plain from there")
    equal(get(true, FROM_FAR, 300, 12500), { 420 + 100, 420 + 30 + 156 }, "too far to be in the capital on time")
    equal(get(true, FROM_FAR, 700, 7100), { 20 + 100, 20 + 30 + 156 }, "about to land")
end)

test("nobody is supposed to fly away from the dungeon", function()
    local FROM_PLAIN = 3
    local get = StartRide("Alliance", {
        { from = 1, to = 3, seconds = 240, kind = "FLIGHT" },
        { from = 2, to = 3, seconds = 720, kind = "FLIGHT" },
        { from = 3, to = 1, seconds = 240, kind = "FLIGHT" },
        { from = 3, to = 2, seconds = 720, kind = "FLIGHT" },
    })
    local toCapital = { 240 + 340, 240 + 30 + 444 }
    equal(get(true, FROM_PLAIN, 0, 7000), toCapital, "and not 1540 by the far one")
end)

test("of who took off nobody knows where, or did not land on time, any flight master will do", function()
    local get = StartRide()
    equal(get(true, nil, nil, 12500), { 183 + 100, 275 + 30 + 156 }, "5500 yards to the one of the plain")
    equal(get(true, 2, 800, 12500), { 183 + 100, 275 + 30 + 156 })
    equal(get(true, 5, 10, 12500), { 183 + 100, 275 + 30 + 156 }, "nobody flies from a dock")
    equal(get(true, nil, nil, 12500, 1), {}, "there is none in the other continent")
end)

test("a boat goes where it goes, and there is nothing more to wait", function()
    local get, FROM_ISLE = StartRide(), 6
    equal(get(false, FROM_ISLE, 40, 29000), { 60 + 186, 60 + 290 })
    equal(get(false, FROM_ISLE, 110, 29000), { 186, 290 }, "arriving")
    equal(get(false, FROM_ISLE, 140, 29000), {}, "it should be there")
    equal(get(false, nil, nil, 29000), {}, "nobody saw which one it is")
end)

test("nobody flies to a place of the other side", function()
    equal(StartRide("Horde")(true, 1, 0, 0), { 240 + 100, 240 + 30 + 156 })
    equal(StartRide("Horde")(true, 2, 0, 20000), { 720 + 100, 720 + 30 + 156 }, "the capital is of the Alliance")
end)

--- Returns a function that gives the soonest of somebody in a land with no way out, who can only teleport. From where
--- they arrive it is 100 seconds to the flight master of PLAIN, and 700 yards more to the door.
local function StartStranded(arrival)
    local NOWHERE, PLAIN_FLIGHT = 99, 3
    local ns, places = suite.load(), { unpack(PLACES) }
    places[#places + 1] = arrival
    ns.World:SetData({
        places = places,
        links = { { from = #places, to = PLAIN_FLIGHT, seconds = 100, wait = 0, kind = "RIDE" } },
        zones = ZONES,
    })
    ns.Estimate:SetDoors({ PLAIN_DOOR })
    return function(level, class, faction)
        local traveler = { faction = faction or "Alliance", level = level, class = class }
        return Round((ns.Estimate:FromPoint(traveler, NOWHERE, 0, 0)))
    end
end

test("a mage learns the teleport of each capital at its level", function()
    local DARNASSUS, THUNDER_BLUFF, UNDERCITY = 1457, 1456, 1458
    local get = StartStranded({ north = 9660, west = 2508, lands = { DARNASSUS }, faction = "Alliance" })
    equal({ get(29, "MAGE"), get(30, "MAGE") }, { nil, 10 + 100 + 100 })
    equal(get(30, "MAGE", "Horde"), nil)
    equal(get(60, "PRIEST"), nil)
    get = StartStranded({ north = -964, west = 283, lands = { THUNDER_BLUFF }, faction = "Horde" })
    equal({ get(29, "MAGE", "Horde"), get(30, "MAGE", "Horde") }, { nil, 210 })
    get = StartStranded({ north = 1770, west = 62, lands = { UNDERCITY }, faction = "Horde" })
    equal({ get(19, "MAGE", "Horde"), get(20, "MAGE", "Horde") }, { nil, 210 })
end)

test("from where the teleport arrives there is still a way to walk", function()
    local STORMWIND_FLIGHT = { north = -8832, west = 479, lands = { STORMWIND }, faction = "Alliance" }
    equal(StartStranded(STORMWIND_FLIGHT)(20, "MAGE"), 10 + 58 + 100 + 100, "403 yards from the tower of the mages")
end)

test("only a mage of the Alliance teleports to Dalaran", function()
    local ALTERAC = 1416
    local get = StartStranded({ north = 545, west = 424, lands = { ALTERAC } })
    equal({ get(49, "MAGE"), get(50, "MAGE") }, { nil, 10 + 100 + 63 })
    equal(get(50, "MAGE", "Horde"), nil)
end)

test("a druid of any faction teleports to Moonglade", function()
    local MOONGLADE = 1450
    local get = StartStranded({ north = 7993, west = -2680, lands = { MOONGLADE }, class = "DRUID" })
    equal({ get(9, "DRUID"), get(10, "DRUID") }, { nil, 210 })
    equal(get(10, "DRUID", "Horde"), 210)
    equal(get(nil, "DRUID"), 10 + 100 + 50, "of an unknown level: it could be 60, with the fastest mount")
    equal(get(60, "MAGE"), nil)
end)

test("a mage may teleport to a capital, if that is better", function()
    local get = Start()
    equal(get(FAR, 20000, 20, "MAGE"), { 10 + 300, 1130 })
    equal(get(FAR, 20000, 19, "MAGE"), { 820, 1130 })
    equal(get(PLAIN, 6300, 20, "MAGE"), { 200, 312 })
    equal(get(99, 0, 20, "MAGE"), { 310 }, "from anywhere")
    equal(get(99, 0, 20, "MAGE", "Horde"), {}, "there is no way from their capitals")
end)

test("ten levels after learning a teleport it is also the latest", function()
    local get = Start()
    equal(get(FAR, 20000, 29, "MAGE"), { 310, 1130 })
    equal(get(FAR, 20000, 30, "MAGE"), { 310, 408 }, "10 seconds, 200 from the tower and 130 on foot, and a fifth more")
    equal(get(99, 0, 30, "MAGE"), { 310, 408 }, "from anywhere")
    equal(get(FAR, 20000, nil, "MAGE")[2], 2787, "of an unknown level nothing is supposed")
    equal(get(FAR, 20000, 30, "WARRIOR")[2], 1130, "also after looking for the way of a mage")
end)

test("other doors, another range", function()
    local ns = suite.load()
    ns.World:SetData({ places = PLACES, links = LINKS })
    local traveler = { faction = "Alliance", level = 20 }
    equal({ ns.Estimate:FromPoint(traveler, PLAIN, 6300, 0) }, {}, "nobody said where the group goes")
    ns.Estimate:SetDoors({ PLAIN_DOOR })
    equal(Round((ns.Estimate:FromPoint(traveler, PLAIN, 6300, 0))), 200)
    ns.Estimate:SetDoors({ { north = 6300, west = 0, land = PLAIN } })
    equal({ ns.Estimate:FromPoint(traveler, PLAIN, 6300, 0) }, { 0, 0 })
end)

test("the soonest is never later than the latest, anywhere in the game", function()
    local ns = suite.login()
    local travelers = {
        { faction = "Alliance", level = 20, class = "MAGE" },
        { faction = "Horde", level = 60, class = "SHAMAN" },
        { faction = "Horde" },
    }
    for _, activity in ipairs({ 799, 796, 816 }) do
        ns.Estimate:SetDoors(ns.World:GetDoors(activity))
        for _, traveler in ipairs(travelers) do
            for i, place in ipairs(ns.WorldData.places) do
                local soonest, latest = ns.Estimate:FromPoint(traveler, place.lands[1], place.north + 300, place.west)
                equal((soonest or math.huge) <= (latest or math.huge), true, activity .. ", place " .. i)
            end
        end
    end
end)

--------------------------------------------------------------------------------
-- From a zone
--------------------------------------------------------------------------------

--- Returns a function that gives { soonest, latest } of a warrior who is somewhere in a zone, and the addon.
local function StartInZone(pieces, places)
    local ns = suite.load()
    ns.World:SetData({ places = places or PLACES, links = LINKS, zones = ZONES, pieces = pieces })
    ns.Estimate:SetDoors({ PLAIN_DOOR })
    return function(zone, class)
        local traveler = { faction = "Alliance", level = 20, class = class or "WARRIOR" }
        local soonest, latest = ns.Estimate:FromZone(traveler, zone)
        return { Round(soonest), Round(latest) }
    end,
        ns
end

test("in a zone the range goes from its best place to its worst", function()
    local get = StartInZone()
    equal(get(PLAIN), { 0, 161 }, "at the door, or 721 yards from it at the farthest corner")
    equal(get(HILLS), { 43, 286 }, "at the pass, or 985 yards from it")
    equal(get(FAR), { 820, 1235 }, "at the flight master, or 566 yards from it")
    equal(get(FAR, "MAGE"), { 310, 1235 })
end)

test("of a zone that is not in the data nothing is known", function()
    equal(StartInZone()(99), {})
end)

test("an island of the zone counts, for good and for bad", function()
    local island = { land = 201, zone = HILLS, north = 9000, south = 8800, west = 500, east = -500 }
    equal(StartInZone({ island })(HILLS), { 43, nil }, "nobody knows how to leave it")
end)

test("an island of the other faction does not count", function()
    local ISLAND, OTHER_ISLAND = 201, 202
    local pieces = {
        { land = ISLAND, zone = HILLS, north = 9000, south = 8800, west = 500, east = -500 },
        { land = OTHER_ISLAND, zone = FAR, north = 20500, south = 19500, west = 500, east = -500 },
    }
    local places = { unpack(PLACES) }
    places[#places + 1] = { north = 8900, west = 0, lands = { ISLAND }, stop = "BOAT", faction = "Horde" }
    places[#places + 1] = { north = 20000, west = 0, lands = { OTHER_ISLAND }, stop = "BOAT", faction = "Horde" }
    local get = StartInZone(pieces, places)
    equal(get(HILLS), { 43, 247 }, "at the pass, or 806 yards from it: the farthest corner is out of the island")
    equal(get(FAR), { 820, nil }, "all of the zone is of the other faction")
    places[#places] = nil
    places[#places + 1] = { north = 8950, west = 0, lands = { ISLAND }, stop = "FLIGHT", taxiNode = 40 }
    equal(StartInZone(pieces, places)(HILLS), { 43, nil }, "a place of it is for both")
end)

test("a zone is told as near or far with a word", function()
    local _, ns = StartInZone()
    equal(ns.Estimate:GetNearness(PLAIN, 165), "SAME_ZONE")
    equal(ns.Estimate:GetNearness(HILLS, 720), "NEAR")
    equal(ns.Estimate:GetNearness(HILLS, 721), "FAR")
    equal(ns.Estimate:GetNearness(HILLS), "FAR", "there is a way, but not for anybody")
    equal(ns.Estimate:GetNearness(ISLE, 60), "OTHER_CONTINENT")
    equal(ns.Estimate:GetNearness(99, 60), nil)
    ns.Estimate:SetDoors({})
    equal(ns.Estimate:GetNearness(PLAIN, 60), nil)
end)

--------------------------------------------------------------------------------
-- As it is told
--------------------------------------------------------------------------------

test("a range grows to round minutes, and has its latest unless nobody would wait that long", function()
    local estimate = suite.load().Estimate
    local ranges = { -- in minutes: soonest, latest, and what is told
        { 0, 0, { 0, 1 } },
        { 1.2, 1.8, { 1, 2 } },
        { 2, 3, { 2, 4 } },
        { 3.5, 4.5, { 3, 5 } },
        { 11, 19, { 10, 20 } },
        { 1, 9, { 1, 10 } },
        { 3, 11, { 3, 12 } },
        { 20, 39, { 20, 40 } },
        { 35, 40, { 30, 50 } },
        { 12, nil, { 12 } },
        { 50, 90, { 50 } },
        { 200, 300, { 90 } },
    }
    for _, range in ipairs(ranges) do
        local soonest, latest, told = unpack(range, 1, 3)
        local label = soonest .. " to " .. tostring(latest)
        equal({ estimate:Round(soonest * 60, latest and latest * 60) }, told, label)
    end
end)

test("a range that is told grows at once, and gets narrower only well beyond a step", function()
    local estimate = suite.load().Estimate
    local ranges = { -- in minutes: soonest and latest, and what is told, where it was 10 to 20
        { 9.9, 20, { 8, 25 } },
        { 12.1, 14.9, { 10, 20 } },
        { 13.3, 13.5, { 12, 15 } },
        { 30, 40, { 25, 50 } },
        { 10, nil, { 10 } },
        { 2, 3, { 2, 4 } },
    }
    for _, range in ipairs(ranges) do
        local soonest, latest, told = unpack(range, 1, 3)
        local label = soonest .. " to " .. tostring(latest)
        equal({ estimate:Round(soonest * 60, latest and latest * 60, 10, 20) }, told, label)
    end
end)

--------------------------------------------------------------------------------
-- Of a member
--------------------------------------------------------------------------------

local function Place(north, continent)
    game.positions.party1 = north and { north, 0, 0, continent or 0 } or nil
end

--- A group with somebody of level 20 who is 7000 yards from the door, on foot and in the same zone. Returns a function
--- that gives their range.
local function StartGroup()
    game.names.player, game.names.party1 = { "Tarn", "Hollow" }, { "Aldric", "Vey" }
    game.positions.player = { 0, 0, 0, 0 }
    game.levels.party1, game.classes.party1, game.zones.party1 = 20, "WARRIOR", PLAIN
    game.party = 1
    Place(700)
    local ns = suite.login()
    ns.World:SetData({ places = PLACES, links = LINKS, zones = ZONES })
    ns.Estimate:SetDoors({ PLAIN_DOOR })
    game.pass(2)
    return function()
        return { ns.Estimate:Get(ns.Roster.members[2]) }
    end, ns
end

test("each member has a range, that gets shorter as they come", function()
    local get = StartGroup()
    equal(get(), { 15, 25 }, "7000 yards")
    Place(3500)
    game.pass(4)
    equal(get(), { 15, 25 }, "it is not told until it lasts")
    game.pass(2)
    equal(get(), { 10, 20 }, "4200 yards")
end)

test("the race of a member counts, also after the game does not tell it any more", function()
    local TAUREN = 6
    game.races.party1 = TAUREN
    local get, ns = StartGroup()
    equal(get(), { 10, 25 }, "7000 yards")
    game.races.party1 = nil
    ns.Estimate:SetDoors({ PLAIN_DOOR })
    game.pass(6)
    equal(get(), { 10, 25 })
end)

test("a range that comes and goes is not told", function()
    local get = StartGroup()
    for _ = 1, 5 do
        Place(3500)
        game.pass(4)
        Place(700)
        game.pass(2)
        equal(get(), { 15, 25 })
    end
end)

test("of who is in another continent there is the range of the zone", function()
    local get = StartGroup()
    Place(nil)
    game.zones.party1 = ISLE
    game.pass(6)
    equal(get(), { 6, 20 }, "at the boat, or 566 yards from it when it has just left")
end)

test("without a place or a zone there is no range", function()
    local get = StartGroup()
    Place(nil)
    game.zones.party1 = nil
    game.pass(6)
    equal(get(), {})
end)

test("of who is on a flight there is a range, from where they are in the air", function()
    local get = StartGroup()
    game.taxi.party1 = true
    game.pass(6)
    equal(get(), { 5, 10 }, "6300 yards to the flight master, and 700 on foot from it")
end)

test("of a flight of the player there is one, from where they will land", function()
    local _, ns = StartGroup()
    game.zones.player, game.levels.player, game.classes.player = FAR, 20, "WARRIOR"
    game.taxi.player = true
    ns.Destination.isToPlayer = false -- the doors of this test are the ones of a dungeon
    local startedAt = _G.GetTime()
    ns.Flight.Get = function(_, member)
        if member.isPlayer then
            return 30, 20, "Plain", startedAt
        end
    end
    game.pass(20)
    equal({ ns.Estimate:Get(ns.Roster.members[1]) }, { 12, 20 }, "from 800 to 886 seconds")
end)

test("the flight master of a zone where somebody was seen stays known after they leave it", function()
    game.names.player, game.names.party1, game.party = { "Tarn", "Hollow" }, { "Aldric", "Vey" }, 1
    game.positions.player, game.zones.player = { 0, 0, 0, 0 }, STORMWIND
    game.positions.party1, game.zones.party1 = { 0, 0, 0, 0 }, STORMWIND
    game.levels.party1, game.classes.party1 = 10, "WARRIOR"
    local ns = suite.login()
    ns.World:SetData({ places = PLACES, links = LINKS, zones = ZONES })
    ns.Estimate:SetDoors({ PLAIN_DOOR })
    local function Stand(zone, north)
        game.zones.party1 = zone
        Place(north)
        game.pass(20)
        return { ns.Estimate:Get(ns.Roster.members[2]) }
    end
    equal(Stand(STORMWIND, 0), { 5, 40 }, "a newcomer")
    equal(Stand(PLAIN, 7000), { 1, 3 })
    equal(Stand(STORMWIND, 0), { 5, 8 }, "340 to 444 seconds")
end)

test("while the player sees nobody, the range stays", function()
    local get = StartGroup()
    game.positions.player = nil
    Place(7000)
    game.pass(20)
    equal(get(), { 15, 25 })
end)

test("a level that comes later, or stops coming, makes the range better", function()
    local get = StartGroup()
    game.levels.party1 = 60
    game.pass(6)
    equal(get(), { 8, 20 })
    game.levels.party1 = 0
    game.pass(20)
    equal(get(), { 8, 20 })
end)

test("with other doors the range is a new one at once", function()
    local get, ns = StartGroup()
    ns.Estimate:SetDoors({ { north = 700, west = 0, continent = 0, land = PLAIN } })
    equal(get(), {})
    game.pass(2)
    equal(get(), { 0, 1 })
    game.party = 0
    game.fire("GROUP_ROSTER_UPDATE")
    equal(get(), {})
end)

test("telling the ranges makes no garbage", function()
    local _, ns = StartGroup()
    _G.xpcall = function(run, _, ...)
        run(...)
        return true
    end
    _G.geterrorhandler = function() end
    local function Sample(times)
        for i = 1, times do
            Place(i % 2 == 0 and 3500 or 700)
            game.zones.party1 = i % 3 == 0 and ISLE or PLAIN
            ns:SendMessage(ns.MESSAGES.SAMPLED)
        end
    end
    Sample(10)
    -- Placing somebody makes a table in the test, so the places are not changed while it is measured.
    collectgarbage("collect")
    collectgarbage("stop")
    ns:SendMessage(ns.MESSAGES.SAMPLED)
    local before = collectgarbage("count")
    for i = 1, 1000 do
        game.zones.party1 = i % 3 == 0 and ISLE or PLAIN
        ns:SendMessage(ns.MESSAGES.SAMPLED)
    end
    local grown = collectgarbage("count") - before
    collectgarbage("restart")
    equal(grown < 1, true, grown .. " KB")
end)

--------------------------------------------------------------------------------
-- With a hearthstone or a teleport
--------------------------------------------------------------------------------

local TOWN, HAMLET, NOWHERE = 100, 101, 102

--- The same group, with a town 700 yards from the door, a hamlet that is not much nearer to it than the member, and
--- what the addon of the member says of their hearthstone. Returns a function that gives their range with it.
local function StartWithStone(text)
    local get, ns = StartGroup()
    local homes = {
        [TOWN] = { land = PLAIN, north = 7000, west = 0 },
        [HAMLET] = { land = PLAIN, north = 2400, west = 0 },
    }
    ns.World:SetData({ places = PLACES, links = LINKS, zones = ZONES, homes = homes })
    local function Hear(message)
        game.fire("CHAT_MSG_ADDON", "OMWParty", message, "PARTY", "Aldric Vey", "", 0, 0, "", 0)
    end
    Hear(text)
    game.pass(2)
    return function()
        return { ns.Estimate:GetWithStone(ns.Roster.members[2]) }
    end, Hear, get
end

test("a hearthstone that saves a lot has a range of its own", function()
    local getWithStone, _, get = StartWithStone("1 STONE " .. TOWN .. " 0")
    equal(getWithStone(), { 1, 3 }, "from 110 to 176 seconds")
    equal(get(), { 15, 25 }, "and the usual one is the same")
end)

test("what is left until it is ready is in the range, if it is not much", function()
    equal(StartWithStone("1 STONE " .. TOWN .. " 242")(), { 5, 8 }, "from 350 to 416 seconds")
    local getWithStone = StartWithStone("1 STONE " .. TOWN .. " 320")
    equal(getWithStone(), {}, "318 seconds")
    game.pass(20)
    equal(getWithStone(), { 6, 8 }, "298 seconds: from 408 to 474")
end)

test("a hearthstone that saves little, or goes nobody knows where, says nothing", function()
    equal(StartWithStone("1 STONE " .. HAMLET .. " 0")(), {}, "it saves 265 seconds of 1240")
    equal(StartWithStone("1 STONE " .. NOWHERE .. " 0")(), {})
    local getWithStone = StartWithStone("1 STONE " .. TOWN .. " 0")
    Place(6300)
    game.pass(6)
    equal(getWithStone(), {}, "113 seconds of 256")
end)

test("nobody uses it on a flight", function()
    local getWithStone = StartWithStone("1 STONE " .. TOWN .. " 0")
    game.taxi.party1 = true
    game.pass(6)
    equal(getWithStone(), {})
end)

test("who is using it, or a teleport, has the range from the other place at once", function()
    local getWithStone, Hear, get = StartWithStone("1 STONE " .. TOWN .. " 0")
    Hear("1 TELEPORT 1 " .. TOWN)
    equal(get(), { 1, 3 })
    equal(getWithStone(), {})
    Hear("1 TELEPORT 0 0")
    equal(get(), { 15, 25 })
    equal(getWithStone(), { 1, 3 })
    Hear("1 TELEPORT 2 1519")
    equal(get(), { 5, 8 }, "from the tower of Stormwind: from 310 to 416 seconds")
    Hear("1 TELEPORT 1 " .. NOWHERE)
    equal(get(), {})
end)
