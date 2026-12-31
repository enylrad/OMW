local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

--[[
    A made-up world on a line, in yards, with a door at the end of the isle:

      STORMWIND            PLAIN   pass    HILLS            ISLE
      flight 0            flight 7000      dock 9000       dock 30000   door 30700
                           7000 to 8000    8000 to 9000

    The player is a warrior of level 20, who goes at 7 yards per second. The guide counts with 1.15 times the way, so
    700 yards are 115 seconds and 1000 are 164.
]]
local STORMWIND, PLAIN, HILLS, ISLE = 1453, 1, 2, 3
local KINGDOMS, KALIMDOR = 0, 1
local DUNGEON, OTHER_DUNGEON = 9001, 9002
local CAPITAL_NODE, PLAIN_NODE = 10, 30
local TELEPORT_TO_STORMWIND = 3561

local PLACES = {
    { north = 0, west = 0, lands = { STORMWIND }, stop = "FLIGHT", taxiNode = CAPITAL_NODE },
    { north = 7000, west = 0, lands = { PLAIN }, stop = "FLIGHT", taxiNode = PLAIN_NODE },
    { north = 8000, west = 0, lands = { PLAIN, HILLS } },
    { north = 9000, west = 0, lands = { HILLS }, stop = "BOAT" },
    { north = 30000, west = 0, lands = { ISLE }, stop = "BOAT" },
}
local LINKS = {
    { from = 1, to = 2, seconds = 240, kind = "FLIGHT" },
    { from = 4, to = 5, seconds = 100, wait = 300, kind = "RIDE" },
}
local ZONES = {
    [STORMWIND] = { north = 1000, south = -9500, west = 1000, east = -1000, continent = KINGDOMS },
    [PLAIN] = { north = 8000, south = 6000, west = 2000, east = -2000, continent = KINGDOMS, level = 14 },
    [HILLS] = { north = 9500, south = 8000, west = 2000, east = -2000, continent = KINGDOMS, level = 14 },
    [ISLE] = { north = 31000, south = 29500, west = 2000, east = -2000, continent = KALIMDOR },
}

local function Place(zone, north, west)
    game.zones.player = zone
    game.positions.player = { north, west or 0, 0, zone == ISLE and KALIMDOR or KINGDOMS }
end

--- Logs in with one more in the group, 700 yards to the east of the flight master of the capital, and chooses the
--- dungeon at the end of the isle.
local function Start(options)
    options = options or {}
    for activity, name in pairs({ [DUNGEON] = "The Isle", [OTHER_DUNGEON] = "The Plain" }) do
        game.activities[activity] = { fullName = name, categoryID = 2 }
    end
    game.names.player, game.names.party1 = { "Tarn", "Hollow" }, { "Aldric", "Vey" }
    game.levels.player, game.classes.player = options.level or 20, "WARRIOR"
    game.party = options.party or 1
    Place(STORMWIND, 0, -700)
    local ns = suite.login()
    ns.World:SetData({
        places = PLACES,
        links = LINKS,
        zones = ZONES,
        doors = {
            [DUNGEON] = {
                { north = 30700, west = 0, continent = KALIMDOR, land = ISLE, radius = options.radius or 40 },
            },
            [OTHER_DUNGEON] = { { north = 7700, west = 300, continent = KINGDOMS, land = PLAIN, radius = 40 } },
        },
    })
    ns.Destination:Choose(DUNGEON)
    game.pass(2)
    return ns
end

local function Round(value)
    return value and math.floor(value + 0.5)
end

--- The way as it is told: each step as "kind stop seconds", then the current one and what is left of it.
local function GetWay(ns)
    local steps, current, left = ns.Guide:GetWay()
    local told = {}
    for i, step in ipairs(steps or {}) do
        told[i] = ("%s %s %s"):format(step.kind, step.stop or "-", step.seconds and Round(step.seconds) or "?")
    end
    return told, current, Round(left)
end

local function GetStep(ns)
    local _, current, left = GetWay(ns)
    return { current, left }
end

--- The degrees to the left of the north, and the yards.
local function GetDirection(ns)
    local bearing, yards = ns.Guide:GetDirection()
    return { bearing and Round(math.deg(bearing)) or false, yards and Round(yards) }
end

local WHOLE_WAY = {
    "WALK FLIGHT 115",
    "FLIGHT - 240",
    "WALK PASS 164",
    "WALK BOAT 164",
    "BOAT - 250", -- half of the longest wait, and the way
    "WALK DOOR 115",
}

test("the whole way is told, with the direction and the distance of the next step", function()
    local ns = Start()
    equal({ GetWay(ns) }, { WHOLE_WAY, 1, 115 })
    equal(GetDirection(ns), { 90, 700 }, "to the west")
    Place(STORMWIND, 300, 300)
    equal(GetDirection(ns), { -135, 424 }, "without waiting for the next look: to the southeast")
    Place(STORMWIND, -350)
    game.pass(2)
    equal({ GetStep(ns), GetDirection(ns) }, { { 1, 58 }, { 0, 350 } }, "to the north")
end)

test("the steps that are done stay in the list", function()
    local ns = Start()
    Place(STORMWIND, 30)
    game.pass(2)
    equal(
        { GetStep(ns), GetDirection(ns) },
        { { 2, 240 }, { false } },
        "beside the flight master there is a flight to take"
    )

    game.flights = { { nodeID = CAPITAL_NODE, name = "Here", slotIndex = 1, state = 0 } }
    game.flights[2] = { nodeID = PLAIN_NODE, name = "The Plain", slotIndex = 2, state = 1 }
    game.fire("TAXIMAP_OPENED")
    _G.TakeTaxiNode(2)
    game.taxi.player = true
    game.pass(1)
    Place(STORMWIND, 900)
    game.pass(40)
    equal({ (GetWay(ns)), GetStep(ns)[1], GetDirection(ns) }, { WHOLE_WAY, 2, { false } })
    local _, left = unpack(GetStep(ns))
    equal(left >= 198 and left <= 202, true, "what is left of the flight")

    game.taxi.player = false
    Place(PLAIN, 7010)
    game.pass(2)
    equal({ (GetWay(ns)), GetStep(ns) }, { WHOLE_WAY, { 3, 163 } })
    Place(PLAIN, 7970)
    game.pass(2)
    equal({ GetStep(ns)[1], GetDirection(ns) }, { 4, { 0, 1030 } }, "at the pass it points beyond it")
    Place(HILLS, 8100)
    game.pass(2)
    equal({ (GetWay(ns)), GetStep(ns) }, { WHOLE_WAY, { 4, 148 } })
    Place(HILLS, 8950)
    game.pass(2)
    equal(GetStep(ns), { 5, 250 }, "at the dock")
    Place(ISLE, 30000)
    game.pass(2)
    equal(GetStep(ns), { 6, 115 })
    Place(ISLE, 30680)
    game.pass(2)
    equal({ GetStep(ns), GetDirection(ns) }, { { 7, 0 }, { false } }, "at the door")
end)

test("on the boat its step goes on, with what is left of it", function()
    local ns = Start()
    Place(HILLS, 9000)
    game.pass(60)
    equal(GetStep(ns), { 5, 250 }, "at the dock")
    for second = 1, 40 do
        Place(HILLS, 9000 + 15 * second)
        game.pass(1)
    end
    equal(ns.Status:Get(ns.Roster.members[1]), "ON_BOAT")
    local current, left = unpack(GetStep(ns))
    equal({ current, left >= 58 and left <= 75, GetDirection(ns) }, { 5, true, { false } }, "it takes 100 seconds")
end)

test("near a door that is only known roughly there is a distance and no direction", function()
    local ns = Start({ radius = 0 })
    Place(ISLE, 30100)
    game.pass(2)
    equal(GetDirection(ns), { 0, 600 })
    Place(ISLE, 30550)
    game.pass(2)
    equal({ GetStep(ns)[1], GetDirection(ns) }, { 6, { false, 150 } })
end)

test("another way is told once it is seen some times in a row", function()
    local ns = Start()
    Place(STORMWIND, 0)
    game.pass(2)
    equal(GetStep(ns)[1], 2)
    Place(STORMWIND, 100)
    game.pass(4)
    equal(GetStep(ns)[1], 2, "they only went for a walk")
    game.pass(2)
    equal(GetStep(ns), { 1, 16 })
end)

test("the place where the way begins stays while another one saves little", function()
    local ns = Start()
    ns.World:SetData({
        places = {
            { north = 1000, west = 0, lands = { PLAIN, HILLS } },
            { north = 1000, west = 1000, lands = { PLAIN, HILLS } },
        },
        links = {},
        zones = ZONES,
        doors = { [OTHER_DUNGEON] = { { north = 2000, west = 500, continent = 0, land = HILLS, radius = 40 } } },
    })
    Place(PLAIN, 1000, 450)
    ns.Destination:Choose(OTHER_DUNGEON)
    equal(GetDirection(ns), { -90, 450 })
    Place(PLAIN, 1000, 550)
    game.pass(10)
    equal(GetDirection(ns), { -90, 550 }, "the other one saves 16 seconds")
    Place(PLAIN, 1000, 650)
    game.pass(10)
    equal(GetDirection(ns), { 90, 350 }, "49 seconds")
end)

test("a teleport that the player has learned is the first step, and not one that they could have", function()
    local ns = Start()
    game.classes.player = "MAGE"
    Place(ISLE, 30000, 2000)
    ns.Destination:Choose(OTHER_DUNGEON)
    game.pass(6)
    equal({ GetWay(ns) }, { {} }, "nobody leaves the isle")
    game.spells[TELEPORT_TO_STORMWIND] = true
    game.pass(2)
    local steps = GetWay(ns)
    equal({ steps[1], steps[3], #steps }, { "TELEPORT - 10", "FLIGHT - 240", 4 })
    equal(GetDirection(ns), { false })
end)

test("without a flight master that is usual at their level, the way is the one of a good day", function()
    equal((GetWay(Start({ level = 10 }))), {
        "WALK FLIGHT 100",
        "FLIGHT - 240",
        "WALK PASS 143",
        "WALK BOAT 143",
        "BOAT - 175",
        "WALK DOOR 100",
    })
    equal((GetWay(Start({ level = 5 }))), {}, "nobody has it yet")
end)

test("who goes to a dungeon is guided, also without a group", function()
    local alone, group = GetWay(Start({ party = 0 })), GetWay(Start())
    equal({ #alone > 0, alone }, { true, group })
end)

test("only who is alive and out of the dungeon is guided", function()
    local ns = Start()
    game.dead.player = true
    game.pass(10)
    equal((GetWay(ns)), {})
    game.dead.player = false
    game.pass(10)
    equal((GetWay(ns)), WHOLE_WAY)
    local here = game.positions.player
    game.positions.player = nil
    game.pass(2)
    equal({ (GetWay(ns)), GetDirection(ns) }, { {}, { false } }, "inside, the game does not say where")
    game.positions.player = here
    game.pass(2)
    equal((GetWay(ns)), WHOLE_WAY)
    ns.Destination:Choose(nil)
    equal((GetWay(ns)), {})
end)

test(
    "the player is never sent to a flight master that they do not have, and always to the ones that they have",
    function()
        local CURRENT, REACHABLE, UNREACHABLE = 0, 1, 2
        local function Open(state)
            game.flights = {
                { nodeID = CAPITAL_NODE, name = "The Capital", slotIndex = 1, state = CURRENT },
                { nodeID = PLAIN_NODE, name = "The Plain", slotIndex = 2, state = state },
            }
            game.fire("TAXIMAP_OPENED", 1)
            game.flights = nil
            game.pass(10)
        end
        local ns = Start()
        equal((GetWay(ns)), WHOLE_WAY)
        Open(UNREACHABLE)
        equal((GetWay(ns)), {}, "at their level almost anybody has it")
        Open(REACHABLE)
        equal((GetWay(ns)), WHOLE_WAY)

        ns = Start({ level = 5 })
        equal((GetWay(ns)), {}, "nobody has it yet")
        Open(REACHABLE)
        equal((GetWay(ns)), WHOLE_WAY)
    end
)
