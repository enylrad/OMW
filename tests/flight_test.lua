local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local AUBERDINE, RUT_THERAN, MOONGLADE = 26, 27, 49
local CURRENT, REACHABLE, UNREACHABLE = 0, 1, 2
local PLAYER, OTHER = { isPlayer = true }, { isPlayer = false }

--- Opens the flight map of Auberdine. The slots are not in the order of the numbers.
local function OpenMap()
    game.flights = {
        { nodeID = AUBERDINE, name = "Auberdine, Darkshore", slotIndex = 3, state = CURRENT },
        { nodeID = RUT_THERAN, name = "Rut'theran Village, Teldrassil", slotIndex = 1, state = REACHABLE },
        { nodeID = MOONGLADE, name = "Moonglade", slotIndex = 2, state = REACHABLE },
    }
    game.fire("TAXIMAP_OPENED", 1)
end

--- Takes a flight, with the map closed by the time that the addon hears of it.
local function Take(slot)
    OpenMap()
    game.flights = nil
    _G.TakeTaxiNode(slot)
end

local function Get(ns, member)
    return { ns.Flight:Get(member or PLAYER) }
end

test("the flight that the player chooses is known until they land", function()
    local ns = suite.login()
    equal(Get(ns), {})
    Take(1)
    equal(Get(ns), {}, "they are still on the ground")
    local startedAt = _G.GetTime()
    game.pass(4)
    game.taxi.player = true
    equal(Get(ns), { RUT_THERAN, AUBERDINE, "Rut'theran Village, Teldrassil", startedAt })
    equal(Get(ns, OTHER), {}, "nobody knows of the others")
    game.pass(100)
    equal(Get(ns)[1], RUT_THERAN)
    game.taxi.player = nil
    game.pass(2)
    game.taxi.player = true
    equal(Get(ns), {}, "this one is not of a flight map")
end)

test("a flight that does not leave is forgotten", function()
    local ns = suite.login()
    Take(1)
    game.pass(12)
    game.taxi.player = true
    equal(Get(ns), {})
end)

test("whoever asks to land before goes nobody knows where", function()
    local ns = suite.login()
    Take(1)
    game.taxi.player = true
    _G.TaxiRequestEarlyLanding()
    equal(Get(ns), {})
end)

test("the flight stays through a /reload, and not when the computer starts again", function()
    suite.login()
    Take(2)
    game.taxi.player = true
    game.pass(30)
    equal(Get(suite.login(_G.OMWDB))[1], MOONGLADE)
    _G.OMWCharDB.flight.startedAt = _G.GetTime() + 1
    equal(Get(suite.login(_G.OMWDB)), {})
end)

test("who landed while the game was closed does not fly any more", function()
    suite.login()
    Take(1)
    local ns = suite.login(_G.OMWDB)
    game.pass(12)
    equal({ Get(ns), _G.OMWCharDB.flight.to }, { {}, false })
end)

local MOONGLADE_ZONE, TELDRASSIL, KALIMDOR_MAP = 1450, 1438, 1414
local NIGHTHAVEN, KALIMDOR = 7794, 1

--- Logs in beside the flight masters of Nighthaven with somebody else, and with the world of the game. Returns a
--- function that takes both to the west, which is where they fly.
local function StartInNighthaven(faction)
    game.names.player, game.names.party1 = { "Tarn", "Hollow" }, { "Aldric", "Vey" }
    game.party = 1
    for _, unit in ipairs({ "player", "party1" }) do
        game.positions[unit], game.zones[unit] = { NIGHTHAVEN, -2403, 0, KALIMDOR }, MOONGLADE_ZONE
        game.factions[unit], game.classes[unit] = faction, "DRUID"
    end
    game.zoneNames[TELDRASSIL], game.zoneNames[KALIMDOR_MAP] = "Teldrassil", "Kalimdor"
    game.parentMaps[TELDRASSIL] = KALIMDOR_MAP
    game.flightMasters[KALIMDOR_MAP] = { { nodeID = RUT_THERAN, name = "Rut'theran Village, Teldrassil" } }
    local ns = suite.login()
    game.pass(20)
    return ns,
        function(seconds)
            for second = 1, seconds do
                for _, unit in ipairs({ "player", "party1" }) do
                    game.positions[unit] = { NIGHTHAVEN, -2403 + 30 * second, 0, KALIMDOR }
                end
                game.pass(1)
            end
        end
end

test("the flight of the druids has no map, and it is known by where it leaves from, also of the others", function()
    local ns, Fly = StartInNighthaven("Alliance")
    local member = ns.Roster.members[2]
    equal(Get(ns, member), {}, "on the ground")
    game.taxi.player = true
    Fly(30)
    for _, traveler in ipairs(ns.Roster.members) do
        local to, _, name, startedAt = ns.Flight:Get(traveler)
        equal({ to, name }, { RUT_THERAN, "Rut'theran Village, Teldrassil" })
        equal(math.abs(_G.GetTime() - 30 - startedAt) <= 2, true, "since they took off")
    end
end)

test("the one of the Horde is beside it, and goes somewhere else", function()
    local THUNDER_BLUFF = 22
    local ns, Fly = StartInNighthaven("Horde")
    Fly(30)
    local to, _, name = ns.Flight:Get(ns.Roster.members[2])
    equal({ to, name }, { THUNDER_BLUFF, nil }, "the game does not tell its name here")
end)

test("beside a flight master with several flights nobody knows which one it is", function()
    local ns, Fly = StartInNighthaven("Alliance")
    local MOONGLADE_NORTH, MOONGLADE_WEST = 7458, -2487
    game.positions.party1 = { MOONGLADE_NORTH, MOONGLADE_WEST, 0, KALIMDOR }
    game.pass(20)
    Fly(30)
    equal(ns.Status:Get(ns.Roster.members[2]), "FLYING")
    equal(Get(ns, ns.Roster.members[2]), {})
end)

local EASTERN_KINGDOMS, KALIMDOR_FLIGHTS = 1463, 1464
local STORMWIND, IRONFORGE, NOT_IN_THE_DATA, OF_THE_DRUIDS = 2, 6, 99999, 62
local ORGRIMMAR = 23

--- Opens a flight map with the state of each flight master in it, and returns the ones that the player has as they are
--- told to the others.
local function See(ns, map, states)
    game.flightMap, game.flights = map, {}
    for number, state in pairs(states) do
        table.insert(game.flights, { nodeID = number, name = "?", slotIndex = #game.flights + 1, state = state })
    end
    game.fire("TAXIMAP_OPENED", 1)
    game.flights = nil
    local masters = ns.Flight:GetMasters(PLAYER)
    return masters and masters.key
end

test("the flight map tells which flight masters the player has, and they are kept", function()
    local ns = suite.login()
    equal(ns.Flight:GetMasters(PLAYER), nil)
    equal(See(ns, EASTERN_KINGDOMS, { [STORMWIND] = CURRENT, [IRONFORGE] = UNREACHABLE }), "-6 2")
    equal(
        See(ns, KALIMDOR_FLIGHTS, { [AUBERDINE] = CURRENT, [RUT_THERAN] = REACHABLE }),
        "-6 2 26 27",
        "both continents"
    )
    equal(suite.login(_G.OMWDB).Flight:GetMasters(PLAYER).key, "-6 2 26 27", "also after a /reload")
    equal(ns.Flight:GetMasters(OTHER), nil)
end)

test("a flight master that the player had once is theirs, and one that they did not have can be", function()
    local ns = suite.login()
    See(ns, EASTERN_KINGDOMS, { [STORMWIND] = CURRENT, [IRONFORGE] = UNREACHABLE })
    equal(See(ns, EASTERN_KINGDOMS, { [STORMWIND] = UNREACHABLE, [IRONFORGE] = CURRENT }), "2 6")
end)

test("nothing is noted of the ones that are not for the player, nor of what makes no sense", function()
    local ns = suite.login()
    equal(See(ns, EASTERN_KINGDOMS, { [ORGRIMMAR] = UNREACHABLE, [OF_THE_DRUIDS] = UNREACHABLE }), nil)
    equal(See(ns, EASTERN_KINGDOMS, { [NOT_IN_THE_DATA] = REACHABLE, [STORMWIND] = 7 }), nil)
    ns = suite.login({ schema = 2 }, { flightMasters = { [STORMWIND] = "?", x = true, [IRONFORGE] = true } })
    equal(ns.Flight:GetMasters(PLAYER).key, "6", "damaged data")
end)

test("a new character does not have the flight masters of the deleted one with the same name", function()
    game.guid = "Player-1-0000000A"
    See(suite.login({ schema = 2 }), EASTERN_KINGDOMS, { [STORMWIND] = CURRENT })
    game.guid = "Player-1-0000000B"
    equal(suite.login(_G.OMWDB).Flight:GetMasters(PLAYER), nil)
end)
