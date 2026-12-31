local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local DEADMINES = 799
local ELWYNN = 1429
local DUNGEONS = 2
local GOLDSHIRE = { -9465, 65, 0, 0 }
local HELLO, BYE = "1 HELLO", "1 BYE"

local LANGUAGE = "Language of the addon"

local UNTOUCHED = {
    "Language",
    "Language of the addon | The one of the game",
    "The panel",
    "Open it by itself when going to a dungeon | yes",
    "Open it with the finder | yes",
    "Close it when the five of you are there | yes",
    "Size | 100%",
    "Directions",
    "Show the way to the destination, with its arrow | yes",
    "Size out of the panel | 100%",
    "Before inviting",
    "Time and zone in each row of the finder | yes",
    "List of who whispers to you | yes",
    'Ask where who whispers is | Only with "Where?"',
    "Your group",
    "Tell the group where I go, my flight paths, my hearthstone and my gear | yes",
    "Warn of worn gear | From 50%",
    "Help",
    "Log to find faults | no",
}

--- Logs in with the interface in Goldshire, with a listing for the Deadmines, and with so many others in the group.
local function Start(others, saved)
    game.activities = {
        [DEADMINES] = {
            fullName = "Deadmines",
            categoryID = DUNGEONS,
            minLevelSuggestion = 1,
            maxLevelSuggestion = 60,
        },
    }
    game.zoneNames[ELWYNN] = "Elwynn Forest"
    game.names.player, game.names.party1 = { "Tarn", "Hollow" }, { "Aldric", "Vey" }
    game.positions.player, game.zones.player = GOLDSHIRE, ELWYNN
    game.listing, game.party = { DEADMINES }, others
    game.writers = { ["Player-1"] = { class = "MAGE", level = 20 }, ["Player-2"] = { class = "ROGUE", level = 22 } }
    local interface = suite.useInterface()
    return interface, suite.login(saved)
end

local function Write(name, guid)
    game.fire("CHAT_MSG_WHISPER", "inv", name, "", "", "", "", 0, 0, "", 0, 1, guid)
end

local function Hear(text)
    game.fire("CHAT_MSG_ADDON", "OMWParty", text, "PARTY", "Aldric Vey", "", 0, 0, "", 0)
end

--- What was sent since the last time.
local function Read()
    local texts = {}
    for i, message in ipairs(game.sent) do
        texts[i] = message[2]
    end
    game.sent = {}
    return texts
end

test("the page says what the addon does by itself", function()
    equal(Start(0).readOptions(), UNTOUCHED)
end)

test("what the player chooses is there after a /reload", function()
    local interface = Start(0)
    interface.setOption("Size", 120)
    interface.setOption("Warn of worn gear", "Only if broken")
    interface.setOption("Open it with the finder", false)
    local options = Start(0, _G.OMWDB).readOptions()
    equal({ options[5], options[7], options[17] }, {
        "Open it with the finder | no",
        "Size | 120%",
        "Warn of worn gear | Only if broken",
    })
end)

test("a damaged option is as if nobody had touched it", function()
    local options = { scale = 900, arrowSize = 900, gearWarning = 33, opensWithFinder = "no", showsWhispers = 1 }
    equal(Start(0, { schema = 1, options = options }).readOptions(), UNTOUCHED)
end)

test("the panel does not open by itself, and by hand it does", function()
    local interface = Start(0)
    interface.setOption("Open it by itself when going to a dungeon", false)
    game.party = 1
    game.fire("GROUP_ROSTER_UPDATE")
    equal(interface.read(), {})
    interface.type("")
    equal(#interface.read() > 0, true)
end)

test("the panel does not come with the finder, and its tab opens it", function()
    local interface = Start(1, { schema = 1, options = { opensForDungeon = false, opensWithFinder = false } })
    interface.openFinder()
    equal(interface.read(), {})
    interface.clickTab()
    equal(#interface.read() > 0, true)
end)

test("the panel changes its size where it is", function()
    local interface = Start(1)
    interface.drag("TOPLEFT", _G.UIParent, "TOPLEFT", 50, -100)
    interface.setOption("Size", 125)
    equal(interface.getScale(), 1.25)
    equal({ select(4, unpack(interface.getPlace(), 1, 5)) }, { 40, -80 })
    interface = Start(1, _G.OMWDB)
    equal(interface.getScale(), 1.25)
    equal({ select(4, unpack(interface.getPlace(), 1, 5)) }, { 40, -80 }, "it was measured with that size")
end)

test("the rows of the finder say nothing, and say it again", function()
    local interface = Start(0)
    interface.openFinder()
    game.results[1] = {
        info = { activityIDs = { DEADMINES }, isDelisted = false, hasSelf = false },
        leader = { name = "Mira Sol", level = 20, classFilename = "ROGUE", areaName = "Elwynn Forest" },
    }
    local row = interface.showListing(1)
    equal(#interface.read(), 2)
    interface.setOption("Time and zone in each row of the finder", false)
    equal(interface.read(), {})
    interface.pointAtListing(row)
    equal(interface.readHelp(), {})
    interface.setOption("Time and zone in each row of the finder", true)
    equal(#interface.read(), 2)
end)

test("without the list of whispers nobody who writes is noted", function()
    local interface = Start(0)
    interface.setOption("List of who whispers to you", false)
    Write("Mira Sol", "Player-1")
    equal(interface.read(), {})
    interface.setOption("List of who whispers to you", true)
    equal(interface.read(), {})
end)

test("a click on the panel asks where the next one is, only if the player wants it so", function()
    local interface, questions = Start(1), {}
    function _G.C_FriendList.SendWho(filter)
        questions[#questions + 1] = filter
    end
    Write("Borin Tak", "Player-2")
    Write("Mira Sol", "Player-1")
    interface.clickPanel()
    equal(questions, {})
    interface.setOption("Ask where who whispers is", "With any click on the panel")
    equal(questions, {}, "choosing it asks nothing")
    interface.clickPanel()
    interface.clickPanel()
    equal(#questions, 1, "one at a time")
    game.fire(
        "CHAT_MSG_SYSTEM",
        _G.WHO_LIST_FORMAT:format("Mira Sol", "Mira Sol", 20, "Human", "Mage", "Elwynn Forest")
    )
    interface.clickPanel("Aldric Vey")
    equal(#questions, 2)
    equal(questions[2]:find("Borin", 1, true) ~= nil, true)
    game.pass(60)
    equal(#questions, 2)
end)

test("the group stops hearing the player, who still hears them", function()
    local interface, ns = Start(1)
    game.pass(10)
    Read()
    interface.setOption("Tell the group where I go, my flight paths, my hearthstone and my gear", false)
    equal(Read(), { BYE })
    Hear(HELLO)
    Hear("1 GEAR 40 0")
    game.pass(10)
    equal(Read(), {})
    equal({ ns.Gear:Get(ns.Roster.members[2]) }, { 40, 0 })
    interface.setOption("Tell the group where I go, my flight paths, my hearthstone and my gear", true)
    game.pass(10)
    equal(Read()[1], HELLO)
end)

test("who says goodbye is as who never had the addon", function()
    local _, ns = Start(1)
    local member = ns.Roster.members[2]
    Hear("1 GEAR 40 0")
    equal(ns.Share:HasAddon(member), true)
    Hear(BYE)
    equal({ ns.Share:HasAddon(member), ns.Gear:Get(member) }, { false })
end)

test("the warning of the gear starts where the player says", function()
    local interface, ns = Start(1)
    local member = ns.Roster.members[2]
    Hear("1 GEAR 60 0")
    equal(ns.Gear:GetWarning(member), nil)
    interface.setOption("Warn of worn gear", "From 70%")
    equal(ns.Gear:GetWarning(member), "WORN")
    interface.setOption("Warn of worn gear", "Only if broken")
    Hear("1 GEAR 5 0")
    equal(ns.Gear:GetWarning(member), nil)
    Hear("1 GEAR 5 1")
    equal(ns.Gear:GetWarning(member), "BROKEN")
end)

test("the log is the same one as the one of the command", function()
    local interface = Start(0)
    interface.setOption("Log to find faults", true)
    equal(_G.OMWDB.debug.isOn, true)
    interface.type("debug")
    local options = interface.readOptions()
    equal(options[#options], "Log to find faults | no")
end)

test("another language is on the panel at once, and is still there after a /reload", function()
    local interface, ns = Start(1)
    Write("Mira Sol", "Player-1")
    interface.setOption(LANGUAGE, "Italiano")
    local texts = table.concat(interface.read(), "|")
    for _, key in ipairs({ "PANEL_YOU", "WHISPER_TITLE", "WHISPER_WHERE" }) do
        equal(texts:find(ns.Locales.itIT[key], 1, true) ~= nil, true, key)
    end
    interface = Start(1, _G.OMWDB)
    equal(interface.readOptions()[2], "Lingua dell'addon | Italiano")
    interface.setOption("Lingua dell'addon", "Quella del gioco")
    equal(select(2, Start(1, _G.OMWDB)).L["PANEL_YOU"], "You")
end)

test("a language that the addon does not speak any more is the one of the game", function()
    game.locale = "esES"
    local _, ns = Start(1, { schema = 1, options = { language = "xxXX" } })
    equal({ ns.Options:Get("language"), ns.L["PANEL_YOU"] }, { ns.Options.GAME_LANGUAGE, "Tú" })
end)

test("another language offers, in that one, to load the interface again, and the player decides", function()
    local interface = Start(1)
    interface.setOption(LANGUAGE, "Español")
    equal(interface.readWindow(), {
        "OMW? ya habla en este idioma. Para leer también esta página en él, hay que recargar la interfaz.",
        "Recargar ahora",
        "Luego",
    })
    interface.clickWindow("Luego")
    equal({ interface.reloads or 0, interface.readWindow() or "none" }, { 0, "none" })
    interface.setOption(LANGUAGE, "Italiano")
    interface.clickWindow("Ricarica ora")
    equal(interface.reloads, 1)
end)

test("the window is only for the language, and goes away with the one that the page has", function()
    local interface = Start(1)
    interface.setOption("Size", 120)
    equal(interface.readWindow(), nil)
    interface.setOption(LANGUAGE, "Italiano")
    interface.setOption(LANGUAGE, "Quella del gioco")
    equal(interface.readWindow(), nil)
end)
