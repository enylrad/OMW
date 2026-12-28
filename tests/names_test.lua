local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

test("a player has one key, however the game writes the name", function()
    local names = suite.load().Names
    equal(names:GetKey("Aldric", "Vey"), "Aldric Vey")
    equal(names:GetKey("Aldric Vey"), "Aldric Vey")
    equal(names:GetKey("Aldric-Vey"), "Aldric Vey")
    equal(names:GetKey(" Aldric  Vey "), "Aldric Vey")
end)

test("somebody without a surname has a key too", function()
    local names = suite.load().Names
    equal(names:GetKey("Aldric"), "Aldric")
    equal(names:GetKey("Aldric", ""), "Aldric")
    equal(names:GetKey("Aldric-"), "Aldric")
end)

test("two players who share a part of the name are not the same", function()
    local names = suite.load().Names
    equal(names:GetKey("Aldric", "Vey") ~= names:GetKey("Aldric", "Sol"), true)
    equal(names:GetKey("Aldric", "Vey") ~= names:GetKey("Mira", "Vey"), true)
    equal(names:GetKey("Aldric", "Vey") ~= names:GetKey("Aldric"), true)
end)

test("letters with an accent stay as they are", function()
    equal(suite.load().Names:GetKey("Ýsel", "Dörn"), "Ýsel Dörn")
end)

test("a name that is missing, empty or secret in any part has no key", function()
    local names = suite.load().Names
    equal(names:GetKey(nil), nil)
    equal(names:GetKey(""), nil)
    equal(names:GetKey(" - "), nil)
    equal(names:GetKey(nil, "Vey"), nil)
    equal(names:GetKey(game.SECRET, "Vey"), nil)
    equal(names:GetKey("Aldric", game.SECRET), nil)
end)

test("a unit has the key of its name", function()
    local names = suite.load().Names
    game.names.player = { "Tarn", "Hollow" }
    game.names.party1 = { "Aldric", "Vey" }
    game.names.party2 = { "Mira" }
    equal(names:GetUnitKey("player"), "Tarn Hollow")
    equal(names:GetUnitKey("party1"), names:GetKey("Aldric-Vey"))
    equal(names:GetUnitKey("party2"), "Mira")
end)

test("a unit has no key while the game does not say who it is", function()
    local names = suite.load().Names
    equal(names:GetUnitKey("party1"), nil, "nobody")
    game.names.party1 = { "Unknown" }
    equal(names:GetUnitKey("party1"), nil, "not loaded yet")
    game.names.party1 = { game.SECRET, "Vey" }
    equal(names:GetUnitKey("party1"), nil, "secret name")
    game.names.party1 = { "Aldric", game.SECRET }
    equal(names:GetUnitKey("party1"), nil, "secret surname")
end)
