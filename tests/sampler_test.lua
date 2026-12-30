local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local KINGDOMS, KALIMDOR = 0, 1
local FAR_UPDATE = 5 -- seconds between two positions of somebody far, as the probe saw

--- Logs in with one more in the group, both placed. Returns the module and the other member.
local function Start(saved)
    game.names.player, game.names.party1 = { "Tarn", "Hollow" }, { "Aldric", "Vey" }
    game.positions.player = { 0, 0, 0, KINGDOMS }
    game.positions.party1 = { 1000, 1000, 0, KINGDOMS }
    game.party = 1
    local ns = suite.login(saved)
    return ns.Sampler, ns.Roster.members[2], ns
end

--- Somebody goes north for some seconds, and the game tells it only every so many. Calls `check` on each second.
local function Travel(speed, seconds, every, check)
    local from = game.positions.party1
    for second = 1, seconds do
        if second % every == 0 then
            game.positions.party1 = { from[1] + speed * second, from[2], 0, from[4] }
        end
        game.pass(1)
        if check then
            check(second)
        end
    end
end

local function IsAbout(actual, expected, margin)
    equal(actual ~= nil and math.abs(actual - expected) <= margin, true, tostring(actual) .. " for " .. expected)
end

test("a position is the last one that the game told", function()
    local sampler, member = Start()
    equal(sampler:GetPosition(member), nil)
    game.pass(2)
    equal({ sampler:GetPosition(member) }, { 1000, 1000, KINGDOMS })
    game.positions.party1 = nil
    game.pass(2)
    equal({ sampler:GetPosition(member) }, { 1000, 1000, KINGDOMS })
end)

test("nothing is known of the speed at first, and it is zero for who stands still", function()
    local sampler, member = Start()
    game.pass(4)
    equal(sampler:GetSpeed(member, 4), nil)
    game.pass(8)
    equal(sampler:GetSpeed(member, 4), 0)
end)

test("who is near has their speed", function()
    local sampler, member = Start()
    game.pass(2)
    Travel(7, 20, 1)
    IsAbout(sampler:GetSpeed(member, 4), 7, 0.01)
    IsAbout(sampler:GetSpeed(member, 16), 7, 0.01)
end)

test("who flies far away is always seen flying, and never jumping", function()
    local sampler, member = Start()
    game.pass(2)
    Travel(30, 120, FAR_UPDATE, function(second)
        if second > 15 then
            IsAbout(sampler:GetSpeed(member, 4), 30, 9)
        end
    end)
    Travel(36, 120, FAR_UPDATE)
    equal(sampler:GetJumpTime(member), nil)
end)

test("over a longer time, the speed of who is far tells a mount from a walk", function()
    local sampler, member = Start()
    game.pass(2)
    Travel(7, 60, FAR_UPDATE)
    IsAbout(sampler:GetSpeed(member, 20), 7, 0.8)
    Travel(11.2, 60, FAR_UPDATE)
    IsAbout(sampler:GetSpeed(member, 20), 11.2, 1.2)
end)

test("who sets off after a long stop goes at their speed, and not slower because of the stop", function()
    local sampler, member = Start()
    game.pass(300)
    Travel(7, 10, FAR_UPDATE)
    IsAbout(sampler:GetSpeed(member, 4), 7, 2)
end)

test("a hearthstone, in the same continent or to another one, is a jump and not a speed", function()
    local sampler, member = Start()
    game.pass(20)
    game.positions.party1 = { 5000, 1000, 0, KINGDOMS }
    game.pass(2)
    equal(sampler:GetJumpTime(member), game.now)
    equal(sampler:GetSpeed(member, 4), nil)
    game.pass(20)
    game.positions.party1 = { 5000, 1000, 0, KALIMDOR }
    game.pass(2)
    equal(sampler:GetJumpTime(member), game.now)
    equal({ sampler:GetPosition(member) }, { 5000, 1000, KALIMDOR })
end)

test("a jump is seen also after a long stop", function()
    local sampler, member = Start()
    game.pass(600)
    game.positions.party1 = { 3000, 1000, 0, KINGDOMS }
    game.pass(2)
    equal(sampler:GetJumpTime(member), game.now)
end)

test("who the game loses is lost since then, and is measured anew when they appear", function()
    local sampler, member = Start()
    game.pass(20)
    equal(sampler:GetLostTime(member), nil)
    game.positions.party1 = nil
    game.pass(2)
    local lostAt = game.now
    game.pass(30)
    equal(sampler:GetLostTime(member), lostAt)
    equal(sampler:GetSpeed(member, 4), nil)
    game.positions.party1 = { 1100, 1000, 0, KINGDOMS }
    game.pass(2)
    equal(sampler:GetLostTime(member), nil)
    equal(sampler:GetSpeed(member, 4), nil)
    equal(sampler:GetJumpTime(member), nil)
end)

test("while the player cannot be placed, nothing is concluded about the others", function()
    local sampler, member = Start()
    game.pass(20)
    game.positions.player, game.positions.party1 = { nil, nil, nil, 34 }, nil
    game.pass(30)
    equal(sampler.isBlind, true)
    equal(sampler:GetLostTime(member), nil)
    equal(sampler:GetSpeed(member, 4), nil)
    game.positions.player, game.positions.party1 = { 0, 0, 0, KINGDOMS }, { 1200, 1000, 0, KINGDOMS }
    game.pass(2)
    equal(sampler.isBlind, false)
    equal({ sampler:GetPosition(member) }, { 1200, 1000, KINGDOMS })
    equal(sampler:GetSpeed(member, 4), nil)
end)

test("it stops with the group, and starts with the next one", function()
    local sampler, member, ns = Start()
    game.pass(2)
    game.party = 0
    game.fire("GROUP_ROSTER_UPDATE")
    equal(sampler:GetPosition(member), nil)
    equal(sampler:GetSpeed(member, 4), nil)
    local looks = 0
    ns:RegisterMessage(ns.MESSAGES.SAMPLED, function()
        looks = looks + 1
    end)
    game.pass(60)
    equal(looks, 0)
    game.party = 1
    game.fire("GROUP_ROSTER_UPDATE")
    game.pass(2)
    equal({ sampler:GetPosition(ns.Roster.members[2]) }, { 1000, 1000, KINGDOMS })
end)

test("the debug log tells when somebody jumps, is lost and is found", function()
    Start({ schema = 1, debug = { isOn = true, entries = {} } })
    game.pass(2)
    game.positions.party1 = { 9000, 0, 0, KALIMDOR }
    game.pass(2)
    game.positions.party1 = nil
    game.pass(6)
    game.positions.party1 = { 9000, 0, 0, KALIMDOR }
    game.pass(2)
    local entries = {}
    for _, entry in ipairs(_G.OMWDB.debug.entries) do
        if entry:find("P1") and not entry:find("JOINED") then
            entries[#entries + 1] = entry
        end
    end
    equal(entries, {
        "1800000004 JUMPED P1 1",
        "1800000006 LOST P1",
        "1800000012 FOUND P1 6",
    })
end)

test("looking makes no garbage, however long the group lasts", function()
    local sampler = Start()
    local position = game.positions.party1
    local function Look(times)
        for i = 1, times do
            position[1] = 1000 + i % 50
            sampler:Sample()
        end
    end
    Look(500) -- fills the list of points
    collectgarbage("collect")
    collectgarbage("stop")
    local before = collectgarbage("count")
    Look(1000)
    local grown = collectgarbage("count") - before
    collectgarbage("restart")
    equal(grown < 1, true, grown .. " KB")
end)

local IRONFORGE, DUN_MOROGH, EASTERN_KINGDOMS, STORMWIND = 1455, 1426, 1415, 1453

--- Somebody stands in Ironforge, and the game tells that they are in a map. Returns what gives their zone after it
--- tells another one, and after they move there.
local function StartInIronforge(map)
    game.names.player, game.names.party1 = { "Tarn", "Hollow" }, { "Aldric", "Vey" }
    game.positions.player, game.zones.player = { -4830, -1000, 0, KINGDOMS }, IRONFORGE
    game.positions.party1, game.zones.party1, game.party = { -4830, -1000, 0, KINGDOMS }, map, 1
    local ns = suite.login()
    game.pass(4)
    return function(told, north, west)
        game.zones.party1 = told
        if north then
            game.positions.party1 = { north, west, 0, KINGDOMS }
        end
        game.pass(4)
        return ns.Sampler:GetZone(ns.Roster.members[2])
    end,
        ns
end

test("who stands still has not changed of zone, although the game says a wider one", function()
    local tell = StartInIronforge(IRONFORGE)
    equal(tell(DUN_MOROGH), IRONFORGE, "it happens when the player leaves the city where both were")
    equal(tell(EASTERN_KINGDOMS), IRONFORGE, "and then in the next zone")
    equal(tell(nil), IRONFORGE)
    equal(tell(IRONFORGE), IRONFORGE)
end)

test("the smallest zone that is told of who stands still is the good one, whichever comes first", function()
    local tell = StartInIronforge(DUN_MOROGH)
    equal(tell(DUN_MOROGH), DUN_MOROGH)
    equal(tell(IRONFORGE), IRONFORGE)
    equal(tell(DUN_MOROGH), IRONFORGE)
end)

test("who moves is where the game says, unless it only says the continent", function()
    local tell = StartInIronforge(IRONFORGE)
    equal(tell(DUN_MOROGH, -5300, -700), DUN_MOROGH, "out of the gate")
    equal(tell(IRONFORGE, -4900, -1040), IRONFORGE)
    equal(tell(EASTERN_KINGDOMS, -4850, -1080), IRONFORGE, "they are still in the map of the city")
    equal(tell(EASTERN_KINGDOMS, -5300, -700), EASTERN_KINGDOMS, "and now nobody knows")
end)

test("of the player, and of who has no place, the zone is the one that the game says", function()
    local tell, ns = StartInIronforge(IRONFORGE)
    game.zones.player = DUN_MOROGH
    game.pass(4)
    equal(ns.Sampler:GetZone(ns.Roster.members[1]), DUN_MOROGH)
    game.positions.party1 = nil
    equal(tell(STORMWIND), STORMWIND)
    equal(tell(nil), nil, "as in a dungeon")
end)

test("the time of who stands still does not change when the player leaves the city", function()
    local tell, ns = StartInIronforge(IRONFORGE)
    local DEADMINES_DOOR = { north = -11208, west = 1681, continent = KINGDOMS, land = 1436 }
    ns.Estimate:SetDoors({ DEADMINES_DOOR })
    game.pass(10)
    local member = ns.Roster.members[2]
    local before = { ns.Estimate:Get(member) }
    equal(before[1] ~= nil, true)
    for _, map in ipairs({ DUN_MOROGH, EASTERN_KINGDOMS }) do
        tell(map)
        game.pass(20)
        equal({ ns.Estimate:Get(member) }, before, map)
    end
end)

test("who moves inside of a city is still in it, unless they were at its gate", function()
    local tell = StartInIronforge(IRONFORGE)
    equal(tell(DUN_MOROGH, -4822, -1150), IRONFORGE, "to the flight master, 400 yards from the gate")
    equal(tell(IRONFORGE, -4900, -1040), IRONFORGE)
    equal(tell(DUN_MOROGH, -5000, -830), DUN_MOROGH, "beside the gate")
    equal(tell(IRONFORGE, -5000, -830), IRONFORGE)
    equal(tell(DUN_MOROGH, -5095, -716), DUN_MOROGH, "in the map of the city, but the last time they were at the gate")
end)

test("who moves for minutes where the game says that they are not in the city is not", function()
    local tell = StartInIronforge(IRONFORGE)
    local function Wander(seconds)
        local zone
        for second = 4, seconds, 4 do
            zone = tell(DUN_MOROGH, -4840 - second % 40, -1000)
        end
        return zone
    end
    equal(Wander(120), IRONFORGE)
    equal(Wander(80), DUN_MOROGH, "a city can have a way out that is not in the data")
end)

test("a zone that is not a city has no walls: who moves is where the game says", function()
    local ELWYNN = 1429
    local tell = StartInIronforge(IRONFORGE)
    equal(tell(ELWYNN, -9465, 65), ELWYNN)
    equal(tell(DUN_MOROGH, -9500, 65), DUN_MOROGH)
end)

test("the player who swims by a coast is still in their zone, although the game only says the continent", function()
    local ASHENVALE, KALIMDOR_MAP = 1440, 1414
    local BLACKFATHOM_DOOR = { north = 4249, west = 748, continent = KALIMDOR, land = ASHENVALE }
    game.names.player, game.names.party1, game.party = { "Tarn", "Hollow" }, { "Aldric", "Vey" }, 1
    game.positions.player, game.zones.player = { 4135, 959, 0, KALIMDOR }, ASHENVALE
    local ns = suite.login()
    ns.Estimate:SetDoors({ BLACKFATHOM_DOOR })
    game.pass(10)
    local player = ns.Roster.members[1]
    equal({ ns.Estimate:Get(player) }, { 0, 2 }, "236 yards: from 24 to 61 seconds")
    game.positions.player, game.zones.player = { 4165, 878, 0, KALIMDOR }, KALIMDOR_MAP
    game.pass(20)
    equal(ns.Sampler:GetZone(player), ASHENVALE)
    equal(select(2, ns.Estimate:Get(player)) ~= nil, true, "there is still a latest")
    equal(ns.Estimate:GetPlayerGoal().doors[1].land, ASHENVALE, "and the others can still come to them")

    game.positions.player, game.zones.player = { 4165, 878, 0, KINGDOMS }, EASTERN_KINGDOMS
    game.pass(10)
    equal(ns.Sampler:GetZone(player), EASTERN_KINGDOMS, "the same numbers in the other continent are another place")
end)

test("the debug log keeps the way of the player while they move, and never the one of somebody else", function()
    local PLAYER_NORTH, OTHER_NORTH, ELWYNN = 1000, 5000, 1429
    game.names.player, game.names.party1 = { "Tarn", "Hollow" }, { "Aldric", "Vey" }
    game.zones.player, game.zones.party1, game.party = ELWYNN, ELWYNN, 1
    game.positions.player, game.positions.party1 = { PLAYER_NORTH, 65.5, 0, 0 }, { OTHER_NORTH, 65, 0, 0 }
    suite.login({ schema = 1, debug = { isOn = true, entries = {} } })
    for second = 1, 21 do
        game.positions.player = { PLAYER_NORTH + 7 * second, 65.5, 0, 0 }
        game.positions.party1 = { OTHER_NORTH + 7 * second, 65, 0, 0 }
        game.pass(1)
    end
    game.pass(60)
    local ways, log = {}, table.concat(_G.OMWDB.debug.entries, "\n")
    for way in log:gmatch("WAY[^\n]*") do
        ways[#ways + 1] = way
    end
    equal(#ways, 3, "at the first look, and 10 and 20 seconds later")
    for _, way in ipairs(ways) do
        equal(way:match("^WAY ME 1%d%d%d 65 0 1429$") ~= nil, true, way)
    end
    equal(log:find(" 5%d%d%d ") == nil, true, "nothing says where the other one is")
end)
