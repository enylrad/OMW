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
    _G.C_ChatInfo.InChatMessagingLockdown = GiveName
    _G.C_ChatInfo.AreOutgoingAddonChatMessagesRestricted = GiveName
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
    for i = 1, 45 do
        ask("env try" .. i)
    end
    local reports = _G.OMWDB.dev.probe
    equal(#reports, 40)
    equal({ reports[1].label, reports[40].label }, { "try6", "try45" })
end)

test("a mark saves where the player stands, once for each door", function()
    game.activities[WAILING_CAVERNS] = { fullName = "Wailing Caverns" }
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

--- A group with somebody else, whose messages come back to who sends them, as the game does.
local function StartTalk()
    local sent = {}
    game.names.player, game.names.party1 = { "Tarn", "Hollow" }, { "Tester", "Stone" }
    game.party = 1
    _G.C_ChatInfo = {
        RegisterAddonMessagePrefix = function()
            return 0
        end,
        SendAddonMessage = function(prefix, text, channel, target)
            if prefix ~= "OMWProbe" then -- the addon talks to the others too
                return 0
            end
            sent[#sent + 1] = { text, channel, target }
            if channel == "PARTY" then
                game.fire("CHAT_MSG_ADDON", prefix, text, channel, "Tarn-Hollow")
            end
            return channel == "RAID" and 5 or 0
        end,
    }
    return Start(), sent
end

test("the addons talk in every way for a minute, and it is counted what is heard and from whom", function()
    local ask, sent = StartTalk()
    ask("comms")
    equal({ sent[1], sent[2], sent[3], sent[4] }, {
        { "typed group", "PARTY" },
        { "typed raid", "RAID" },
        { "typed whisper space", "WHISPER", "Tester Stone" },
        { "typed whisper hyphen", "WHISPER", "Tester-Stone" },
    })
    game.fire("CHAT_MSG_ADDON", "OMWProbe", "timer group", "PARTY", "Tester-Stone")
    game.fire("CHAT_MSG_ADDON", "OMWProbe", "timer group", game.SECRET, game.SECRET)
    game.fire("CHAT_MSG_ADDON", "OMWProbe", game.SECRET, "WHISPER", "Tester Stone")
    game.fire("CHAT_MSG_ADDON", "OMWProbe", "Hi, I am " .. NAME, "WHISPER", "Somebody")
    game.fire("CHAT_MSG_ADDON", "ANOTHER", "timer group", "PARTY", "Tester-Stone")
    game.pass(70)
    equal(#sent, 4 + 59)
    local answers = Answers()
    equal(answers.sent["typed raid"], { [5] = 1 })
    equal(answers.sent["timer whisper hyphen"], { [0] = 15 })
    equal(answers.heard, {
        ["typed group by PARTY from me as x-x"] = 1,
        ["timer group by PARTY from me as x-x"] = 14,
        ["timer group by PARTY from others as x-x"] = 1,
        ["timer group by <secret> from unknown as <secret>"] = 1,
        ["<secret> by WHISPER from others as x x"] = 1,
        ["<text:21> by WHISPER from others as x"] = 1,
    })
    equal(IsSaved(NAME, _G.OMWDB), false)
    game.fire("CHAT_MSG_ADDON", "OMWProbe", "timer group", "PARTY", "Tester-Stone")
    equal(answers.heard["timer group by PARTY from others as x-x"], 1, "it is over")
end)

test("nothing is sent until somebody types it, and once at a time", function()
    local ask, sent = StartTalk()
    game.fire("CHAT_MSG_ADDON", "OMWProbe", "timer group", "PARTY", "Tester-Stone")
    game.pass(20)
    equal(#sent, 0)
    ask("comms")
    ask("comms")
    equal(#sent, 4)
end)

test("a client where addons cannot talk says so, and nothing fails", function()
    _G.C_ChatInfo.SendAddonMessage = nil
    Start()("comms")
    game.pass(70)
    equal(Answers().sent["typed group"], { ["<missing>"] = 1 })
    equal(game.chat[#game.chat], "|cff4fc3f7OMW?|r comms: heard nothing, not even yourself.")
end)

test("the group is asked one by one, and no name of anybody is saved", function()
    local function GiveName()
        return NAME, "Warrior", 1
    end
    for _, name in ipairs({ "UnitClass", "UnitRace", "UnitPhaseReason", "UnitLevel" }) do
        _G[name] = GiveName
    end
    _G.GetRaidRosterInfo = function()
        return NAME, 0, 1, 40, "Warrior", "WARRIOR", "Westfall", true, false
    end
    game.party = 2
    game.positions.party1 = { -600, -2100, 90, 1 }
    game.positions.party2 = { nil, nil, nil, 34 } -- inside of a dungeon
    Start()("party far")
    local answers = Answers()
    equal(answers["UnitPosition(party1)"], { -600, -2100, 90, 1 })
    equal(answers["UnitPosition(party2)"], { "<nil>", "<nil>", "<nil>", 34 })
    equal(answers["UnitPosition(party3)"], nil)
    equal(answers["GetRaidRosterInfo(3)"][7], "<text:8>")
    equal(IsSaved(NAME, _G.OMWDB), false)
end)

test("out of a group, the player is told so", function()
    local ask = Start()
    game.chat = {}
    ask("party")
    equal(#game.chat, 2)
    equal(Answers()["UnitPosition(party1)"], nil)
end)

test("a raid is asked with one command, also the ones who are in another party of it", function()
    local ask, sent = StartTalk()
    game.isRaid = true
    game.names.raid1, game.names.raid2 = { "Tarn", "Hollow" }, { "Tester", "Stone" }
    game.positions.raid2 = { -600, -2100, 90, 1 }
    local exists = _G.UnitExists
    _G.UnitExists = function(unit)
        return unit ~= "party1" and exists(unit)
    end
    ask("raid far")
    game.pass(5)
    game.positions.raid2 = { -607, -2100, 90, 1 }
    game.pass(70)
    local reports = _G.OMWDB.dev.probe
    equal({ reports[1].question, reports[2].question, reports[3].question }, { "party", "watch", "comms" })
    equal({ reports[1].label, reports[2].label, reports[3].label }, { "far", "far", "far" })
    equal(reports[1].answers["UnitPosition(raid2)"], { -600, -2100, 90, 1 })
    equal(reports[1].answers["UnitPosition(raid3)"], nil)
    equal(#reports[2].answers.lines.raid2, 2)
    equal({ sent[1], sent[2] }, { { "typed group", "PARTY" }, { "typed raid", "RAID" } })
    equal(IsSaved("Tester", _G.OMWDB), false)
end)

test("out of a raid, its command saves nothing", function()
    local ask, sent = StartTalk()
    game.chat = {}
    ask("raid")
    equal(game.chat, { "|cff4fc3f7OMW?|r raid: this is for a raid, and you are in none." })
    equal({ _G.OMWDB.dev, #sent }, { nil, 0 })
end)

test("a watch saves a line only when something changes, with its second", function()
    game.party = 1
    game.positions.party1 = { -600, -2100, 90, 1 }
    Start()("watch 10 walk")
    game.pass(3)
    game.positions.party1 = { -607, -2100, 90, 1 }
    game.pass(4)
    game.positions.party1 = { game.SECRET, -2100, 90, 1 }
    game.pass(10)
    game.positions.party1 = { -700, -2100, 90, 1 } -- the watch is over
    game.pass(10)
    local report = _G.OMWDB.dev.probe[1]
    equal(report.label, "walk")
    equal(report.answers.lines.party1, {
        "0 -600,-2100,90,1 <nil> <missing> false true",
        "4 -607,-2100,90,1 <nil> <missing> false true",
        "8 <secret>,-2100,90,1 <nil> <missing> false true",
    })
    equal(#report.answers.lines.player, 1)
end)

test("a watch saves no name, and a new one ends the one before", function()
    game.party = 1
    _G.GetUnitSpeed = function()
        return NAME
    end
    local ask = Start()
    ask("watch first")
    game.pass(5)
    ask("watch 5")
    game.positions.party1 = { -600, -2100, 90, 1 }
    game.pass(5)
    local reports = _G.OMWDB.dev.probe
    equal({ reports[1].label, reports[2].label }, { "first", "" })
    equal(#reports[1].answers.lines.party1, 1)
    equal(#reports[2].answers.lines.party1, 2)
    equal(IsSaved(NAME, _G.OMWDB), false)
end)

test("a command that does not exist says which there are, and saves nothing", function()
    local ask = Start()
    for _, words in ipairs({ "", "something", "env " .. NAME .. " and more" }) do
        game.chat = {}
        ask(words)
        equal(#game.chat, 2, words)
    end
    equal(_G.OMWDB.dev, nil)
end)

test("the status shows everybody, and tells the changes until it is told not to", function()
    game.names.player, game.names.party1 = { "Tarn", "Hollow" }, { "Aldric", "Vey" }
    game.party = 1
    game.positions.player, game.positions.party1 = { 500, 0, 0, 0 }, { 600, 0, 0, 0 }
    local ask = Start()
    game.pass(12)
    ask("status")
    equal({ game.chat[2], game.chat[3], game.chat[4] }, {
        "|cff4fc3f7OMW?|r you: none, 0.0 yd/s, no estimate",
        "|cff4fc3f7OMW?|r Aldric Vey: none, 0.0 yd/s, no estimate",
    })
    game.chat, game.dead.party1 = {}, true
    game.pass(6)
    equal(game.chat, { "|cff4fc3f7OMW?|r Aldric Vey: DEAD, 0.0 yd/s, no estimate" })
    ask("status off")
    game.chat, game.dead.party1 = {}, nil
    game.pass(10)
    equal(game.chat, {})
    equal(_G.OMWDB.dev, nil)
end)

test("the status can choose the dungeon, and says how long each one needs", function()
    local WESTFALL, DUNGEONS = 1436, 2
    game.activities[799] = { fullName = "Deadmines", categoryID = DUNGEONS }
    game.activities[9978] = { fullName = "Dalaran", categoryID = DUNGEONS }
    game.names.player, game.names.party1 = { "Tarn", "Hollow" }, { "Aldric", "Vey" }
    game.party = 1
    game.zones.player, game.zones.party1 = WESTFALL, WESTFALL
    game.positions.player, game.positions.party1 = { -11208, 791, 0, 0 }, { -11208, 1681, 0, 0 }
    local ask = Start()
    ask("status 799")
    game.pass(18)
    game.chat = {}
    ask("status")
    equal(game.chat, {
        "|cff4fc3f7OMW?|r status: Deadmines. Telling every change until probe status off.",
        "|cff4fc3f7OMW?|r you: none, 0.0 yd/s, 1-4 min",
        "|cff4fc3f7OMW?|r Aldric Vey: AT_DOOR, 0.0 yd/s, 0-1 min",
    })
    ask("status 9978")
    equal(game.chat[4], "|cff4fc3f7OMW?|r Aldric Vey: none, 0.0 yd/s, no estimate", "at no door any more")
    equal(game.chat[5]:find("Dalaran, which has no known door", 1, true) ~= nil, true)
end)

--- The finder of the game, with one listing of two players.
local function ShowListing(leader)
    local GROUP = "Party-0-123456"
    _G.C_LFGList.GetSearchResults = function()
        return 1, { 41 }
    end
    _G.C_LFGList.GetSearchResultInfo = function()
        return { partyGUID = GROUP, activityIDs = { 799, 802 }, numMembers = 2, age = 90, leaderName = NAME }
    end
    _G.C_LFGList.GetSearchResultLeaderInfo = function()
        return leader
    end
    _G.C_LFGList.GetSearchResultPlayerInfo = function(_, i)
        return i == 1 and leader or { name = NAME, level = 21, classFilename = "MAGE", isLeader = false }
    end
    return GROUP
end

test("the listings of the finder are kept with where they are and never with who", function()
    local group = ShowListing({ name = NAME, level = 22, areaName = "Westfall", classFilename = "ROGUE" })
    local ask = Start()
    ask("lfg")
    local listing = Answers().listings[1]
    equal(listing.leader, { level = 22, class = "ROGUE", area = "Westfall", isLeader = "<nil>" })
    equal({ listing.listing, listing.age, listing.activities }, { 1, 90, { 799, 802 } })
    equal({ listing[2].level, listing[2].area, listing[2].class }, { 21, "<nil>", "MAGE" })
    ask("lfg moved")
    equal(Answers().listings[1].listing, 1, "the same listing has the same number")
    equal({ IsSaved(NAME, _G.OMWDB), IsSaved(group, _G.OMWDB) }, { false, false })
end)

test("a finder that shows nothing, or that answers in secret, stops nothing", function()
    ShowListing(game.SECRET)
    _G.C_LFGList.GetSearchResultInfo = function()
        return game.SECRET
    end
    local ask = Start()
    ask("lfg")
    equal({ Answers().listings[1], Answers().stopped }, { "<secret>" })
    _G.C_LFGList.GetSearchResults = function()
        return 0, {}
    end
    ask("lfg")
    equal(Answers().total, 0)
end)

test("writing in the finder needs it open, and tells what the game refuses", function()
    local interface = suite.useInterface()
    ShowListing({ name = NAME, areaName = "Westfall" })
    local ask = Start()
    ask("finder")
    equal(_G.OMWDB.dev, nil)
    local row = _G.CreateFrame("Frame", nil, _G.UIParent)
    _G.LFGBrowseSearchEntryTooltip = _G.CreateFrame("Frame", nil, _G.UIParent)
    _G.LFGBrowseSearchEntryTooltip_UpdateAndShow = function() end
    _G.LFGBrowseSearchEntry_Update = function() end
    ask("finder")
    _G.LFGBrowseSearchEntry_Update(row)
    _G.LFGBrowseSearchEntry_Update(row)
    _G.LFGBrowseSearchEntryTooltip_UpdateAndShow(_G.LFGBrowseSearchEntryTooltip, 41)
    equal(interface.read(), { "OMW? probe: Westfall", "OMW? probe" })
    game.fire("ADDON_ACTION_BLOCKED", "OMW", "Something()")
    equal(Answers(), { shown = 1, rows = 2, blocked = { ["ADDON_ACTION_BLOCKED Something() by OMW"] = 1 } })
end)

test("a whisper and its /who are told as one, without any name", function()
    local GUID, SECRET_TEXT = "Player-1-ABCDEF", "can I come?"
    _G.C_FriendList = {
        GetNumWhoResults = function()
            return 1, 1
        end,
        GetWhoInfo = function()
            return { fullName = "Tester-Stone", level = 30, filename = "MAGE", area = "Westfall" }
        end,
    }
    local ask = Start()
    ask("whisper")
    game.fire("CHAT_MSG_WHISPER", SECRET_TEXT, NAME, "", "", NAME, "", 0, 0, "", 0, 7, GUID)
    game.fire("WHO_LIST_UPDATE")
    local answers = Answers()
    equal({ answers.whispers[1].text, answers.whispers[1].sender }, { "<text:11>", "x x" })
    equal(
        answers.answers[1],
        { count = 1, isInWindow = false, { name = "x-x", wrote = true, level = 30, class = "MAGE", area = "Westfall" } }
    )
    for _, text in ipairs({ NAME, "Tester-Stone", GUID, SECRET_TEXT }) do
        equal(IsSaved(text, _G.OMWDB), false, text)
    end
    game.pass(600)
    game.fire("WHO_LIST_UPDATE")
    equal(#answers.answers, 1, "it has stopped listening")
end)

test("a /who that answers in the chat tells the zone, and no name or guild", function()
    local ask = Start()
    ask("whisper")
    game.fire("CHAT_MSG_WHISPER", "inv", NAME, "", "", NAME, "", 0, 0, "", 0, 7, "Player-1-ABCDEF")
    game.fire("CHAT_MSG_SYSTEM", _G.WHO_LIST_FORMAT:format(NAME, NAME, 30, "Night Elf", "Mage", "Westfall"))
    game.fire(
        "CHAT_MSG_SYSTEM",
        _G.WHO_LIST_GUILD_FORMAT:format("Mira Sol", "Mira Sol", 9, "Human", "Mage", "Late - Again", "Duskwood")
    )
    game.fire("CHAT_MSG_SYSTEM", "Tester Stone has come online.")
    game.fire("CHAT_MSG_SYSTEM", game.SECRET)
    equal(Answers().lines, {
        { name = "x x", wrote = true, area = "Westfall" },
        { name = "x x", wrote = false, area = "Duskwood" },
        { text = "<secret>" },
    })
    for _, text in ipairs({ NAME, "Mira Sol", "Late" }) do
        equal(IsSaved(text, _G.OMWDB), false, text)
    end
end)

test("a whisper that the game keeps secret is told so", function()
    local ask = Start()
    ask("whisper")
    local SECRET = game.SECRET
    game.fire("CHAT_MSG_WHISPER", SECRET, SECRET, "", "", SECRET, "", 0, 0, "", 0, 7, SECRET)
    equal(Answers().whispers[1], { text = "<secret>", sender = "<secret>", guid = "<secret>", byGuid = "<nil>" })
end)
