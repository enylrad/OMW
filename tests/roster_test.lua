local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local ALDRIC, MIRA, BORIN = { "Aldric", "Vey" }, { "Mira", "Sol" }, { "Borin", "Tak" }
local UNKNOWN = { "Unknown" } -- what the game says before it knows who it is

--- Puts these in the group, in this order, without telling the addon.
local function Place(...)
    game.party = select("#", ...)
    for i = 1, 4 do
        game.names["party" .. i] = (select(i, ...))
    end
end

local function Group(...)
    Place(...)
    game.fire("GROUP_ROSTER_UPDATE")
end

--- Logs in, alone unless the test placed somebody. Returns the module, and a list with who joins and leaves from then.
local function Start()
    game.names.player = { "Tarn", "Hollow" }
    local ns, heard = suite.login(), {}
    ns:RegisterMessage(ns.MESSAGES.MEMBER_JOINED, function(_, member)
        heard[#heard + 1] = "+" .. member.key
    end)
    ns:RegisterMessage(ns.MESSAGES.MEMBER_LEFT, function(_, member)
        heard[#heard + 1] = "-" .. member.key
    end)
    return ns.Roster, heard
end

--- The members in order, each one as "unit key".
local function List(roster)
    local lines = {}
    for i, member in ipairs(roster.members) do
        lines[i] = member.unit .. " " .. member.key
    end
    return lines
end

test("alone there is nobody, not even the player", function()
    local roster, heard = Start()
    game.fire("GROUP_ROSTER_UPDATE")
    equal(roster.members, {})
    equal(heard, {})
end)

test("a group is the player and the others, and each one is told once", function()
    local roster, heard = Start()
    Group(ALDRIC, MIRA)
    Group(ALDRIC, MIRA)
    equal(List(roster), { "player Tarn Hollow", "party1 Aldric Vey", "party2 Mira Sol" })
    equal(heard, { "+Tarn Hollow", "+Aldric Vey", "+Mira Sol" })
    equal({ roster.members[1].isPlayer, roster.members[2].isPlayer }, { true, false })
end)

test("a group that was there before a /reload is known from the start", function()
    Place(ALDRIC)
    equal(List((Start())), { "player Tarn Hollow", "party1 Aldric Vey" })
end)

test("who leaves is told, and the others go on being the same in another unit", function()
    local roster, heard = Start()
    Group(ALDRIC, MIRA, BORIN)
    local aldric, mira = roster.members[2], roster.members[3]
    Group(MIRA, BORIN)
    equal(List(roster), { "player Tarn Hollow", "party1 Mira Sol", "party2 Borin Tak" })
    equal(roster.members[2] == mira, true)
    equal(aldric.unit, nil)
    equal(heard[#heard], "-Aldric Vey")
    equal(#heard, 5)
end)

test("one can leave and another join at once", function()
    local roster, heard = Start()
    Group(ALDRIC, MIRA)
    Group(MIRA, BORIN)
    equal(List(roster), { "player Tarn Hollow", "party1 Mira Sol", "party2 Borin Tak" })
    equal({ heard[4], heard[5], heard[6] }, { "-Aldric Vey", "+Borin Tak" })
end)

test("when the group ends everybody leaves, and somebody who comes back is new", function()
    local roster, heard = Start()
    Group(ALDRIC)
    local aldric = roster.members[2]
    Group()
    equal(roster.members, {})
    equal({ heard[3], heard[4] }, { "-Tarn Hollow", "-Aldric Vey" })
    Group(ALDRIC)
    equal(roster.members[2] == aldric, false)
    equal(aldric.unit, nil)
end)

test("alone the player is there while they go somewhere, and it is the same one with a group", function()
    local roster, heard = Start()
    roster:FollowPlayer(true)
    local player = roster.members[1]
    equal({ List(roster), roster:GetGroupSize() }, { { "player Tarn Hollow" }, 0 })
    Group(ALDRIC)
    equal({ roster.members[1] == player, roster:GetGroupSize() }, { true, 2 })
    Group()
    equal({ List(roster), roster:GetGroupSize() }, { { "player Tarn Hollow" }, 0 })
    roster:FollowPlayer(false)
    equal(roster.members, {})
    equal(heard, { "+Tarn Hollow", "+Aldric Vey", "-Aldric Vey", "-Tarn Hollow" })
end)

test("a raid is not followed", function()
    local roster, heard = Start()
    Group(ALDRIC)
    game.isRaid = true
    game.fire("GROUP_ROSTER_UPDATE")
    equal(roster.members, {})
    equal(#heard, 4)
end)

test("who joins is known when the game tells the name", function()
    local roster, heard = Start()
    Group(ALDRIC, UNKNOWN)
    equal(List(roster), { "player Tarn Hollow", "party1 Aldric Vey" })
    game.names.party2 = MIRA
    game.fire("UNIT_NAME_UPDATE", "nameplate7")
    game.fire("UNIT_NAME_UPDATE", game.SECRET)
    equal(#heard, 2)
    game.fire("UNIT_NAME_UPDATE", "party2")
    equal(List(roster), { "player Tarn Hollow", "party1 Aldric Vey", "party2 Mira Sol" })
end)

test("when the game hides the names, everybody stays while nobody comes or leaves", function()
    local roster, heard = Start()
    local hidden = { game.SECRET, game.SECRET }
    Group(ALDRIC, MIRA)
    Group(hidden, hidden)
    equal(List(roster), { "player Tarn Hollow", "party1 Aldric Vey", "party2 Mira Sol" })
    equal(#heard, 3)
    Group(hidden)
    equal(List(roster), { "player Tarn Hollow" }, "nobody can tell who is left")
end)

test("a name is never given to the unit of another", function()
    local roster = Start()
    Group(ALDRIC, MIRA)
    Group(MIRA, UNKNOWN)
    equal(List(roster), { "player Tarn Hollow", "party1 Mira Sol" })
end)

test("the debug log tells who joined and left without their names", function()
    Start()
    _G.OMWDB.debug.isOn = true
    Group(ALDRIC, MIRA)
    Group(MIRA)
    equal(_G.OMWDB.debug.entries, {
        "1800000000 JOINED ME 3",
        "1800000000 JOINED P1 3",
        "1800000000 JOINED P2 3",
        "1800000000 LEFT P1 2",
    })
end)
