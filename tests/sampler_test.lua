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
