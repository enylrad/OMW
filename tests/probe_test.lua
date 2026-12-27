local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local NAME = "Tester Stone" -- of a player: nothing of it may reach the disk

--- Logs in and gives the function that runs a command of the probe.
local function Start()
    suite.login()
    return function(words)
        _G.SlashCmdList.OMW("probe " .. words)
    end
end

--- What the last question got.
local function Answers()
    local reports = _G.OMWDB.dev.probe
    return reports[#reports].answers
end

--- True when a text is anywhere in the saved data.
local function IsSaved(text, value)
    if type(value) ~= "table" then
        return type(value) == "string" and value:find(text, 1, true) ~= nil
    end
    for key, item in pairs(value) do
        if IsSaved(text, key) or IsSaved(text, item) then
            return true
        end
    end
    return false
end

test("an answer is kept as what it is", function()
    local answers = {
        [0] = function()
            return 2
        end,
        function() end,
        function()
            return game.SECRET
        end,
        function()
            error("on purpose")
        end,
        function()
            return {}
        end,
        function()
            return true, nil, "three"
        end,
    }
    _G.C_RestrictedActions = {
        GetAddOnRestrictionState = function(restriction)
            return answers[restriction]()
        end,
    }
    Start()("env")
    local function Kept(restriction)
        return Answers()[("C_RestrictedActions.GetAddOnRestrictionState(%d)"):format(restriction)]
    end
    equal(Kept(0), 2)
    equal(Kept(1), "<nil>")
    equal(Kept(2), "<secret>")
    equal(Kept(3), "<error>")
    equal(Kept(4), "<table>")
    equal(Kept(5), { true, "<nil>", "<text:5>" })
end)

test("a client without any of it is asked everything, and nothing fails", function()
    local ask = Start()
    ask("all")
    equal(#_G.OMWDB.dev.probe, 2)
    equal(Answers().stopped, nil)
    equal(_G.OMWDB.dev.probe[1].answers["C_Secrets.HasSecretRestrictions()"], "<missing>")
end)

test("no name of a player is saved, wherever the game gives one", function()
    local function GiveName()
        return NAME
    end
    for _, name in ipairs({ "UnitLevel", "GetUnitSpeed", "IsMounted", "UnitOnTaxi", "UnitName" }) do
        _G[name] = GiveName
    end
    _G.C_ChatInfo = { InChatMessagingLockdown = GiveName, AreOutgoingAddonChatMessagesRestricted = GiveName }
    _G.UnitFactionGroup = function()
        return "Alliance"
    end
    Start()("all")
    equal(IsSaved(NAME, _G.OMWDB), false)
    equal(IsSaved("Alliance", _G.OMWDB), true)
end)

test("only the last reports are kept, each with its label", function()
    local ask = Start()
    for i = 1, 25 do
        ask("env try" .. i)
    end
    local reports = _G.OMWDB.dev.probe
    equal(#reports, 20)
    equal({ reports[1].label, reports[20].label }, { "try6", "try25" })
end)

test("a command that does not exist says which there are, and saves nothing", function()
    local ask = Start()
    for _, words in ipairs({ "", "something", "env " .. NAME .. " and more" }) do
        game.chat = {}
        ask(words)
        equal(#game.chat, 1, words)
    end
    equal(_G.OMWDB.dev, nil)
end)
