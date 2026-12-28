local suite = ...
local test, equal = suite.test, suite.equal

--[[
    A made-up world on a line, in yards. The capital of the Alliance and a zone are 7000 apart, with a zone between them
    that nobody can cross on foot:

      STORMWIND            FAR                    PLAIN   pass   HILLS             ISLE
      flight 0             flight 20000           flight 7000     dock 9000        dock 30000
                                                  7000 to 8000    8000 to 9000
]]
local STORMWIND, ORGRIMMAR, FAR, PLAIN, HILLS, ISLE = 1453, 1454, 1, 2, 3, 4

local PLACES = {
    { north = 0, west = 0, lands = { STORMWIND }, stop = "FLIGHT", faction = "Alliance" },
    { north = 20000, west = 0, lands = { FAR }, stop = "FLIGHT" },
    { north = 7000, west = 0, lands = { PLAIN }, stop = "FLIGHT" },
    { north = 8000, west = 0, lands = { PLAIN, HILLS } },
    { north = 9000, west = 0, lands = { HILLS }, stop = "BOAT" },
    { north = 30000, west = 0, lands = { ISLE }, stop = "BOAT" },
    { north = -5000, west = 0, lands = { ORGRIMMAR }, stop = "FLIGHT", faction = "Horde" },
}
local LINKS = {
    { from = 1, to = 3, seconds = 240, kind = "FLIGHT" },
    { from = 2, to = 1, seconds = 600, kind = "FLIGHT" },
    { from = 2, to = 3, seconds = 720, kind = "LONG_FLIGHT" },
    { from = 6, to = 5, seconds = 100, wait = 300, kind = "RIDE" },
}
local PLAIN_DOOR = { north = 7700, west = 0, land = PLAIN }

local function Round(seconds)
    return seconds and math.floor(seconds + 0.5)
end

--- Returns a function that gives { soonest, latest } from a point, in whole seconds, for somebody of the Alliance.
local function Start(links)
    local ns = suite.load()
    ns.World:SetData({ places = PLACES, links = links or LINKS })
    ns.Estimate:SetDoors({ PLAIN_DOOR })
    return function(land, north, level, class, faction)
        local traveler = { faction = faction or "Alliance", level = level, class = class }
        local soonest, latest = ns.Estimate:FromPoint(traveler, land, north, 0)
        return { Round(soonest), Round(latest) }
    end
end

test("on the ground it depends on the level and the class", function()
    local get = Start()
    equal(get(PLAIN, 6300, 19, "WARRIOR"), { 230, 320 }, "1400 yards on foot")
    equal(get(PLAIN, 6300, 40, "WARRIOR"), { 144, 320 }, "maybe with a mount")
    equal(get(PLAIN, 6300, 60, "WARRIOR"), { 115, 200 }, "with one or the other")
    equal(get(PLAIN, 6300, 19, "DRUID"), { 230, 320 })
    equal(get(PLAIN, 6300, 20, "DRUID"), { 164, 320 })
    equal(get(PLAIN, 6300, 20, "HUNTER"), { 177, 320 })
end)

test("without the level or the class the range is as wide as it can be", function()
    equal(Start()(PLAIN, 6300), { 115, 320 })
end)

test("a flight may be faster, and without stops only for who knows them all", function()
    local get = Start()
    equal(get(STORMWIND, 0, 20), { 200 + 115, 240 + 160 })
    equal(get(FAR, 20000, 20), { 600 + 115, 600 + 240 + 160 })
end)

test("a boat may be leaving, or have just left", function()
    equal(Start()(ISLE, 30000, 20), { 314, 697 })
end)

test("where only who knows every flight master gets, there is no latest", function()
    equal(Start({ LINKS[1], LINKS[3] })(FAR, 20000, 20), { 715, nil })
end)

test("where nobody gets, there is no range", function()
    local get = Start()
    equal(get(ORGRIMMAR, -5000, 20, "WARRIOR", "Horde"), {})
    equal(get(99, 0, 20), {}, "a zone that is not in the data")
end)

test("a mage may teleport to a capital, if that is better", function()
    local get = Start()
    equal(get(FAR, 20000, 20, "MAGE"), { 10 + 315, 1000 })
    equal(get(FAR, 20000, 19, "MAGE"), { 715, 1000 })
    equal(get(PLAIN, 6300, 20, "MAGE"), { 230, 320 })
    equal(get(99, 0, 20, "MAGE"), { 325 }, "from anywhere")
    equal(get(99, 0, 20, "MAGE", "Horde"), {}, "there is no way from their capitals")
end)

test("other doors, another range", function()
    local ns = suite.load()
    ns.World:SetData({ places = PLACES, links = LINKS })
    local traveler = { faction = "Alliance", level = 20 }
    equal({ ns.Estimate:FromPoint(traveler, PLAIN, 6300, 0) }, {}, "nobody said where the group goes")
    ns.Estimate:SetDoors({ PLAIN_DOOR })
    equal(Round((ns.Estimate:FromPoint(traveler, PLAIN, 6300, 0))), 230)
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
