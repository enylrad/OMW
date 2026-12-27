local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local NAME = "Tester Stone" -- of a player: nothing of it may reach the disk
local WAILING_CAVERNS = 796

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
    _G.C_Map.GetMapChildrenInfo = function() end
    ask("all")
    equal(#_G.OMWDB.dev.probe, 4)
    equal(Answers().stopped, nil)
    equal(_G.OMWDB.dev.probe[1].answers["C_Secrets.HasSecretRestrictions()"], "<missing>")
end)

test("a question that fails is told, and what it got is kept", function()
    Start()("entrances") -- this client lacks C_Map.GetMapChildrenInfo
    equal(Answers(), { stopped = "<error>" })
    equal(#game.takeErrors(), 1)
end)

test("no name of a player is saved, wherever the game gives one", function()
    local function GiveName()
        return NAME
    end
    for _, name in ipairs({ "UnitLevel", "GetUnitSpeed", "IsMounted", "UnitOnTaxi", "GetTaxiMapID", "UnitName" }) do
        _G[name] = GiveName
    end
    _G.C_ChatInfo = { InChatMessagingLockdown = GiveName, AreOutgoingAddonChatMessagesRestricted = GiveName }
    _G.C_TaxiMap = {
        GetTaxiNodesForMap = function()
            return {
                { nodeID = NAME, name = "Crossroads, The Barrens", faction = 1, isUndiscovered = true, extra = NAME },
            }
        end,
    }
    _G.C_Map.GetMapChildrenInfo = function() end
    Start()("all")
    equal(IsSaved(NAME, _G.OMWDB), false)
    equal(IsSaved("Crossroads", _G.OMWDB), true)
end)

test("the flight masters keep their place on the map", function()
    _G.C_TaxiMap = {
        GetTaxiNodesForMap = function(map)
            return map == 1414
                    and {
                        {
                            nodeID = 25,
                            name = "Crossroads",
                            faction = 1,
                            isUndiscovered = false,
                            position = { x = 0.5, y = 0.6 },
                        },
                    }
                or {}
        end,
    }
    Start()("taxi")
    equal(Answers()["C_TaxiMap.GetTaxiNodesForMap(1414)"], {
        { nodeID = 25, name = "Crossroads", faction = 1, isUndiscovered = false, x = 0.5, y = 0.6 },
    })
    equal(Answers()["C_TaxiMap.GetTaxiNodesForMap(1415)"], {})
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

test("a mark saves where the player stands, once for each door", function()
    _G.C_LFGList = {
        GetActivityInfoTable = function(activity)
            return activity == WAILING_CAVERNS and { fullName = "Wailing Caverns" } or nil
        end,
    }
    local mark = Start()
    mark("mark 796")
    equal(_G.OMWDB.dev, nil, "without a position")
    game.positions.player, game.zones.player = { -740, -2214, 20, 1 }, 1413
    mark("mark 1")
    equal(_G.OMWDB.dev, nil, "without a dungeon")
    mark("mark 796")
    mark("mark 796 back")
    game.positions.player = { -742, -2215, 20, 1 }
    mark("mark 796")
    local marks = _G.OMWDB.dev.marks
    equal(#marks, 2)
    equal(marks[1].door, "back")
    equal(marks[2], {
        activity = WAILING_CAVERNS,
        door = "main",
        north = -742,
        west = -2215,
        continent = 1,
        zone = 1413,
        at = game.now,
    })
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
