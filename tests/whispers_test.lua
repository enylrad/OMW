local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local DEADMINES, STOCKADES, NOBODY_KNOWS = 799, 802, 9999
local ELWYNN, WESTFALL, STORMWIND = 1429, 1436, 1453
local DUNGEONS = 2
local GOLDSHIRE = { -9465, 65, 0, 0 }

local MIRA = { guid = "Player-1", name = "Mira Sol", class = "MAGE", level = 20 }
local BORIN = { guid = "Player-2", name = "Borin Tak", class = "ROGUE", level = 22 }

local function Dungeon(name)
    return { fullName = name, categoryID = DUNGEONS, minLevelSuggestion = 1, maxLevelSuggestion = 60 }
end

--- The player alone in Goldshire, with a listing for the Deadmines.
local function Start()
    game.activities = {
        [DEADMINES] = Dungeon("Deadmines"),
        [STOCKADES] = Dungeon("Stormwind Stockades"),
        [NOBODY_KNOWS] = Dungeon("The Lost Crypt"),
    }
    game.zoneNames = { [ELWYNN] = "Elwynn Forest", [WESTFALL] = "Westfall", [STORMWIND] = "Stormwind City" }
    game.names.player = { "Tarn", "Hollow" }
    game.positions.player, game.zones.player = GOLDSHIRE, ELWYNN
    game.listing = { DEADMINES }
    return suite.login()
end

--- Somebody writes to the player.
local function Write(writer, name)
    game.writers[writer.guid] = writer
    local none = ""
    game.fire("CHAT_MSG_WHISPER", "inv", name or writer.name, none, none, none, none, 0, 0, none, 0, 1, writer.guid)
end

--- The finder answers, with somebody in it.
local function Find(writer, area)
    game.results[1] = {
        info = { activityIDs = { DEADMINES }, isDelisted = false, hasSelf = false, leaderName = writer.name },
        leader = { level = writer.level, classFilename = writer.class, areaName = area },
    }
    game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
end

--- Whoever is in the group, and tells the addon.
local function Group(...)
    game.party = select("#", ...)
    for i, name in ipairs({ ... }) do
        game.names["party" .. i] = { name:match("^(%S+) (%S+)$") }
    end
    game.fire("GROUP_ROSTER_UPDATE")
end

local function GetKeys(ns)
    local keys = {}
    for i, whisper in ipairs(ns.Whispers:GetAll()) do
        keys[i] = whisper.key
    end
    return keys
end

test("who writes to a player that looks for people is known, the last one first", function()
    local ns = Start()
    Write(MIRA)
    Write(BORIN)
    equal(GetKeys(ns), { "Borin Tak", "Mira Sol" })
    local mira = ns.Whispers:GetAll()[2]
    equal({ mira.class, mira.level }, { "MAGE", 20 })
    equal(ns.Whispers:GetPlace(mira), nil, "a whisper does not say where they are")
end)

test("who writes again goes first, and only once", function()
    local ns = Start()
    Write(MIRA)
    Write(BORIN)
    Write(MIRA, "Mira-Sol")
    equal(GetKeys(ns), { "Mira Sol", "Borin Tak" })
end)

test("nobody is in the list while the player does not look for people", function()
    local ns = Start()
    game.listing = nil
    Write(MIRA)
    equal(GetKeys(ns), {})
    game.listing = { DEADMINES }
    equal(GetKeys(ns), {}, "they wrote before")
    Write(BORIN)
    equal(GetKeys(ns), { "Borin Tak" })
    game.listing = nil
    equal(GetKeys(ns), {})
end)

test("without a listing, it is enough to lead a group that is not full", function()
    local ns = Start()
    game.listing = nil
    Group("Aldric Vey")
    Write(MIRA)
    equal(GetKeys(ns), {}, "somebody else leads it")
    game.isLeader = true
    Write(MIRA)
    equal(GetKeys(ns), { "Mira Sol" })
    Group("Aldric Vey", "Ysel Dorn", "Oren Pike", "Lida Marsh")
    equal(GetKeys(ns), {}, "it is full")
end)

test("who joins the group leaves the list, and does not come back when they write", function()
    local ns = Start()
    Write(MIRA)
    Write(BORIN)
    Group("Mira Sol")
    equal(GetKeys(ns), { "Borin Tak" })
    Write(MIRA)
    equal(GetKeys(ns), { "Borin Tak" })
end)

test("who wrote ten minutes ago is not waited for", function()
    local ns = Start()
    Write(MIRA)
    game.pass(300)
    Write(BORIN)
    game.pass(299)
    equal(GetKeys(ns), { "Borin Tak", "Mira Sol" })
    game.pass(2)
    equal(GetKeys(ns), { "Borin Tak" })
    game.pass(300)
    equal(GetKeys(ns), {})
end)

test("the list has room for eight", function()
    local ns = Start()
    for i = 1, 9 do
        Write({ guid = "Player-" .. i, name = "Mira " .. ("s"):rep(i), class = "MAGE", level = 20 })
    end
    local keys = GetKeys(ns)
    equal(#keys, 8)
    equal({ keys[1], keys[8] }, { "Mira sssssssss", "Mira ss" })
end)

test("the finder says where who wrote is, before or after they write", function()
    local ns = Start()
    Find(MIRA, "Stormwind City")
    Write(MIRA)
    local mira = ns.Whispers:GetAll()[1]
    equal(
        ns.Whispers:GetPlace(mira),
        { area = "Stormwind City", range = { soonest = 3, latest = 12, nearness = "NEAR" } }
    )
    game.pass(60)
    Find(MIRA, "Westfall")
    equal(ns.Whispers:GetPlace(mira).range.nearness, "SAME_ZONE")
    equal(mira.areaTime, _G.GetTime())
    Find(BORIN, "Westfall")
    equal(ns.Whispers:GetPlace(mira).area, "Westfall", "the last that was known stays")
end)

--- Notes what the addon asks the game, which a test has to expect.
local function HearQuestions()
    local questions = {}
    function _G.C_FriendList.SendWho(filter, origin)
        questions[#questions + 1] = filter
        equal(origin, _G.Enum.SocialWhoOrigin.Item)
    end
    return questions
end

local function AnswerInChat(name, area)
    game.fire("CHAT_MSG_SYSTEM", _G.WHO_LIST_FORMAT:format(name, name, 20, "Human", "Mage", area))
end

test("nobody is asked for until the player does it, and the answer in the chat says where they are", function()
    local ns = Start()
    local questions = HearQuestions()
    Write(MIRA)
    Write(BORIN)
    game.pass(60)
    equal(questions, {})
    local mira = ns.Whispers:GetAll()[2]
    ns.Whispers:Ask(mira)
    equal(questions, { "x-Mira-Sol" })
    equal(ns.Whispers:GetAsked() == mira, true)
    game.fire("CHAT_MSG_SYSTEM", "Borin Tak has come online.")
    game.fire("CHAT_MSG_SYSTEM", game.SECRET)
    AnswerInChat("Mira-Sol", "Westfall")
    equal({ mira.area, mira.areaTime, ns.Whispers:GetAsked() }, { "Westfall", _G.GetTime() })
    equal(ns.Whispers:GetPlace(mira).range.nearness, "SAME_ZONE")
end)

test("the answer is read in Russian too, where the game gives the level after the race and the class", function()
    game.locale = "ruRU"
    _G.WHO_LIST_FORMAT = "|Hplayer:%1$s|h[%2$s]|h:  |3-6(%4$s), |3-6(%5$s) %3$d-го уровня – %6$s"
    _G.WHO_LIST_GUILD_FORMAT = "|Hplayer:%1$s|h[%2$s]|h: |3-6(%4$s), |3-6(%5$s) %3$d-го уровня <%6$s> - %7$s"
    local ns = Start()
    Write(MIRA)
    local mira = ns.Whispers:GetAll()[1]
    local start = "|Hplayer:Mira-Sol|h[Mira-Sol]|h: "
    local answers = {
        ["Западный Край"] = start
            .. " |3-6(Человек), |3-6(Маг) 20-го уровня – Западный Край",
        ["Элвиннский лес"] = start
            .. " Человеком, Магом 20-го уровня – Элвиннский лес",
        ["Сумеречный лес"] = start
            .. "|3-6(Человек), |3-6(Маг) 20-го уровня <Late - Again> - Сумеречный лес",
    }
    for area, answer in pairs(answers) do
        game.fire("CHAT_MSG_SYSTEM", answer)
        equal(mira.area, area)
    end
end)

test("the answer can come in the window of the game, and also to a /who that the player types", function()
    local ns = Start()
    Write(MIRA)
    game.found = {
        { fullName = game.SECRET, area = "Westfall" },
        { fullName = "Borin Tak", area = "Westfall" },
        { fullName = "Mira Sol", area = "Elwynn Forest" },
    }
    game.fire("WHO_LIST_UPDATE")
    equal(ns.Whispers:GetAll()[1].area, "Elwynn Forest")
end)

test("only one is asked for at a time, and without an answer the player can ask again", function()
    local ns = Start()
    local questions = HearQuestions()
    Write(MIRA)
    Write(BORIN)
    local borin, mira = unpack(ns.Whispers:GetAll())
    ns.Whispers:Ask(mira)
    ns.Whispers:Ask(borin)
    equal(#questions, 1)
    game.pass(5)
    equal(ns.Whispers:GetAsked(), nil)
    ns.Whispers:Ask(borin)
    game.pass(4)
    AnswerInChat("Mira Sol", "Westfall")
    equal(ns.Whispers:GetAsked() == borin, true, "it is the late answer of the other")
    equal(mira.area, "Westfall")
    AnswerInChat("Borin Tak", "Westfall")
    ns.Whispers:Ask(mira)
    game.pass(3)
    equal(ns.Whispers:GetAsked() == mira, true, "the wait of the one before does not end this one")
end)

test("the range follows the dungeon of the player", function()
    local ns = Start()
    Find(MIRA, "Stormwind City")
    Write(MIRA)
    local mira = ns.Whispers:GetAll()[1]
    equal(ns.Whispers:GetPlace(mira).range.nearness, "NEAR")
    ns.Destination:Choose(STOCKADES)
    equal(ns.Whispers:GetPlace(mira).range.nearness, "SAME_ZONE")
end)

test("when nobody knows the door, the range is to the player", function()
    local ns = Start()
    ns.Destination:Choose(NOBODY_KNOWS)
    Find(MIRA, "Elwynn Forest")
    Write(MIRA)
    equal(ns.Whispers:GetPlace(ns.Whispers:GetAll()[1]).range.nearness, "SAME_ZONE")
end)

test("a whisper that the game keeps secret says nothing", function()
    local ns = Start()
    Write(MIRA, game.SECRET)
    equal(GetKeys(ns), {})
    Write({ guid = game.SECRET, name = "Mira Sol" })
    equal(GetKeys(ns), { "Mira Sol" })
    equal(ns.Whispers:GetAll()[1].level, nil)
end)

test("who wrote is not saved", function()
    Start()
    Find(MIRA, "Westfall")
    Write(MIRA)
    local function HasName(value)
        if type(value) == "table" then
            for key, inner in pairs(value) do
                if HasName(key) or HasName(inner) then
                    return true
                end
            end
            return false
        end
        return type(value) == "string" and (value:find("Mira") or value:find("Player%-")) ~= nil
    end
    equal(HasName(_G.OMWDB), false)
end)
