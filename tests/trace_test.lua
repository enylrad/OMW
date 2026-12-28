local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

-- The clock of the made-up game stands still, so every entry starts with this unless the test lets time pass.
local NOW = "1800000000 "

--- Logs in with the log on and nothing in it. Returns the module.
local function StartOn()
    return suite.login({ schema = 1, debug = { isOn = true, entries = {} } }).Trace
end

local function Entries()
    return _G.OMWDB.debug.entries
end

test("it is off until the player turns it on, and saves nothing meanwhile", function()
    local ns = suite.login()
    ns.Trace:Write("LOGIN", "Aldric Vey", 12)
    equal(_G.OMWDB.debug, { isOn = false, entries = {} })
end)

test("writing before the saved data is there does nothing", function()
    suite.load().Trace:Write("LOGIN", "player")
end)

test("the command turns it on and off, says so, and keeps what was written", function()
    local ns = suite.login()
    ns.commands.debug("")
    equal(game.chat[#game.chat]:find("The debug log is on", 1, true) ~= nil, true)
    ns.commands.debug("")
    equal(game.chat[#game.chat]:find("The debug log is off", 1, true) ~= nil, true)
    ns.Trace:Write("LOGIN", "player")
    equal(_G.OMWDB.debug, { isOn = false, entries = { NOW .. "ON ME" } })
end)

test("it stays on after a /reload, and each login is an entry", function()
    StartOn()
    game.pass(5)
    suite.login(_G.OMWDB)
    equal(Entries(), { NOW .. "LOGIN ME", "1800000005 LOGIN ME" })
end)

test("a player is a number, the same one until the next login", function()
    local trace = StartOn()
    trace:Write("ON", "Aldric Vey")
    trace:Write("ON", "Mira Sol")
    trace:Write("ON", "Aldric Vey")
    trace:Write("ON")
    suite.login(_G.OMWDB).Trace:Write("ON", "Mira Sol")
    equal(Entries(), {
        NOW .. "LOGIN ME",
        NOW .. "ON P1",
        NOW .. "ON P2",
        NOW .. "ON P1",
        NOW .. "ON -",
        NOW .. "LOGIN ME",
        NOW .. "ON P1",
    })
end)

test("numbers, true and false and what is missing are kept, also at the end", function()
    StartOn():Write("ON", "player", 1453, -8867.4873, 0, true, false, nil)
    equal(Entries()[2], NOW .. "ON ME 1453 -8867.49 0 true false -")
end)

test("no name, GUID or typed text is written, wherever it is given", function()
    local guid, typed = "Player-1234-0ABCDEF0", "omw 5 min"
    local trace = StartOn()
    trace:Write("ON", "Aldric Vey", "Aldric Vey", guid, typed, { "Aldric Vey" })
    trace:Write("Aldric Vey", guid, "Aldric", "Vey")
    trace:Write(typed, typed)
    equal(Entries()[2], NOW .. "ON P1 <text:10> <text:20> <text:9> <table>")
    for _, entry in ipairs(Entries()) do
        for _, private in ipairs({ "Aldric", "Vey", "1234", "omw", "5 min" }) do
            equal(entry:find(private, 1, true), nil, entry)
        end
    end
    equal(trace.saved, { isOn = true, entries = Entries() }, "nothing else is saved")
end)

test("a secret value is never looked into", function()
    StartOn():Write(game.SECRET, game.SECRET, game.SECRET)
    equal(Entries()[2], NOW .. "<secret> <secret> <secret>")
end)

test("the oldest entries leave when there are too many", function()
    local trace = StartOn()
    for i = 1, 2001 do
        trace:Write("ON", nil, i)
    end
    equal(#Entries(), 2000)
    equal(Entries()[1], NOW .. "ON - 2")
    equal(Entries()[2000], NOW .. "ON - 2001")
end)

test("the last entries are shown in the chat, and cleared when asked", function()
    local ns = suite.login()
    ns.commands.log("")
    equal(#game.chat, 1)
    ns.commands.debug("")
    for i = 1, 12 do
        ns.Trace:Write("ON", nil, i)
    end
    local before = #game.chat
    ns.commands.log("")
    equal(#game.chat - before, 11)
    equal(game.chat[before + 1]:find("13", 1, true) ~= nil, true)
    equal(game.chat[before + 2]:find("ON - 3", 1, true) ~= nil, true)
    equal(game.chat[#game.chat]:find("ON - 12", 1, true) ~= nil, true)
    ns.commands.log("clear")
    equal(Entries(), {})
    ns.Trace:Write("ON")
    equal(Entries(), { NOW .. "ON -" })
end)
