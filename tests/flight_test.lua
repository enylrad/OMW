local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local AUBERDINE, RUT_THERAN, MOONGLADE = 26, 27, 49
local CURRENT, REACHABLE = 0, 1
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
    _G.OMWDB.flight.startedAt = _G.GetTime() + 1
    equal(Get(suite.login(_G.OMWDB)), {})
end)

test("who landed while the game was closed does not fly any more", function()
    suite.login()
    Take(1)
    local ns = suite.login(_G.OMWDB)
    game.pass(12)
    equal({ Get(ns), _G.OMWDB.flight.to }, { {}, false })
end)
