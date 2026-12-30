local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local NOW_AFTER_FIVE_MINUTES = "1800000300 "

--- The game takes 10 milliseconds for a frame. Of them 2 are of the addons, and half a one is of this addon.
local function Measure()
    game.cost = {
        application = { [0] = 10 },
        addons = { [0] = 2 },
        addon = { [0] = 0.5, [4] = 6.25, [6] = 3, [8] = 1 },
        kilobytes = 983.4,
    }
end

local function StartOn()
    return suite.login({ schema = 1, debug = { isOn = true, entries = {} } })
end

test("the share is of what the game would take without the other addons", function()
    Measure()
    local share, peak, slow, frozen = StartOn().Cost:GetProcessor()
    equal(math.floor(share * 100), 588, "0.5 of 8.5 milliseconds")
    equal({ peak, slow, frozen }, { 6.25, 3, 1 })
end)

test("it is written every five minutes, only while the log is on", function()
    Measure()
    local ns = StartOn()
    game.pass(299)
    equal(#_G.OMWDB.debug.entries, 1, "the one of the login")
    game.pass(1)
    equal(_G.OMWDB.debug.entries[2], NOW_AFTER_FIVE_MINUTES .. "COST - 5.88 6.25 3 1")
    ns.Trace:SetOn(false)
    local count = #_G.OMWDB.debug.entries
    game.pass(600)
    equal(#_G.OMWDB.debug.entries, count)
end)

test("before the first frame nothing was taken yet", function()
    game.cost = { application = { [0] = 0 }, addons = { [0] = 0 }, addon = {}, kilobytes = 0 }
    equal({ StartOn().Cost:GetProcessor() }, { 0, 0, 0, 0 })
end)

test("the log command tells it, and says nothing of it while the game does not measure", function()
    Measure()
    local ns = StartOn()
    ns.commands.log("")
    equal(game.chat[1]:find("5.88%", 1, true) ~= nil, true, game.chat[1])
    equal(game.chat[1]:find("6.25 ms", 1, true) ~= nil, true, game.chat[1])
    equal(game.chat[1]:find("983 KB", 1, true) ~= nil, true, game.chat[1])
    game.cost = nil
    equal(ns.Cost:GetProcessor(), nil)
    local before = #game.chat
    ns.commands.log("")
    equal(game.chat[before + 1]:find("Entries", 1, true) ~= nil, true, game.chat[before + 1])
end)
