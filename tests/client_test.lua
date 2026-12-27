local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local KALIMDOR = 1

test("a position is north, west and continent", function()
    game.positions.party1 = { -600.5, -2100, 90, KALIMDOR }
    local north, west, continent = suite.load().Client:GetPosition("party1")
    equal({ north, west, continent }, { -600.5, -2100, KALIMDOR })
end)

test("a position that is missing, or secret in any part, is not known", function()
    local ns = suite.load()
    equal(ns.Client:GetPosition("party1"), nil)
    for _, position in ipairs({
        { game.SECRET, -2100, 90, KALIMDOR },
        { -600.5, game.SECRET, 90, KALIMDOR },
        { -600.5, -2100, 90, game.SECRET },
    }) do
        game.positions.party1 = position
        equal(ns.Client:GetPosition("party1"), nil)
    end
end)

test("a zone is known only when the game tells it", function()
    local ns = suite.load()
    equal(ns.Client:GetZone("party1"), nil)
    game.zones.party1 = game.SECRET
    equal(ns.Client:GetZone("party1"), nil)
    game.zones.party1 = 1413
    equal(ns.Client:GetZone("party1"), 1413)
end)
