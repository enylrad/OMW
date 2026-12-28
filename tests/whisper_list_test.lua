local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local DEADMINES = 799
local ELWYNN, WESTFALL, STORMWIND = 1429, 1436, 1453
local DUNGEONS = 2
local GOLDSHIRE = { -9465, 65, 0, 0 }

local MIRA, BORIN = "Mira Sol |cffa19e9420|r", "Borin Tak |cffa19e9422|r"
local GREEN, MUTED = { 0.3, 1, 0.42 }, { 0.63, 0.62, 0.58 }

--- The player alone in Goldshire with a listing for the Deadmines, or without one, and what the addon asks the game.
local function Start(isListed)
    game.activities = {
        [DEADMINES] = {
            fullName = "Deadmines",
            categoryID = DUNGEONS,
            minLevelSuggestion = 1,
            maxLevelSuggestion = 60,
        },
    }
    game.zoneNames = { [ELWYNN] = "Elwynn Forest", [WESTFALL] = "Westfall", [STORMWIND] = "Stormwind City" }
    game.names.player = { "Tarn", "Hollow" }
    game.positions.player, game.zones.player = GOLDSHIRE, ELWYNN
    game.listing = isListed ~= false and { DEADMINES } or nil
    game.writers = {
        ["Player-1"] = { class = "MAGE", level = 20 },
        ["Player-2"] = { class = "ROGUE", level = 22 },
    }
    local interface, questions = suite.useInterface(), {}
    function _G.C_FriendList.SendWho(filter)
        questions[#questions + 1] = filter
    end
    local ns = suite.login()
    return interface, questions, ns
end

local function Write(name, guid)
    game.fire("CHAT_MSG_WHISPER", "inv", name, "", "", "", "", 0, 0, "", 0, 1, guid)
end

local function Answer(name, area)
    game.fire("CHAT_MSG_SYSTEM", _G.WHO_LIST_FORMAT:format(name, name, 20, "Human", "Mage", area))
end

test("the panel opens with the first whisper, also without a group", function()
    local interface, questions = Start()
    equal(interface.read(), {})
    Write("Mira Sol", "Player-1")
    equal(interface.read(), { "OMW?", "Deadmines", "Whispered you", MIRA, "no data", "Where?" })
    game.pass(60)
    equal(questions, {}, "nobody asks but the player")
end)

test("without a listing or a group to lead there is no list", function()
    local interface = Start(false)
    Write("Mira Sol", "Player-1")
    equal(interface.read(), {})
end)

test("the button asks where they are, and the answer takes its place", function()
    local interface, questions = Start()
    Write("Mira Sol", "Player-1")
    interface.clickOn("Where?")
    equal(questions, { "x-Mira-Sol" })
    equal(interface.read(), { "OMW?", "Deadmines", "Whispered you", MIRA, "asking..." })
    equal(interface.getColor("asking..."), MUTED)
    Answer("Mira Sol", "Stormwind City")
    equal(interface.read(), { "OMW?", "Deadmines", "Whispered you", MIRA, "Stormwind City", "3-10 min" })
    equal({ interface.getColor("Stormwind City"), interface.getColor("3-10 min") }, { MUTED, GREEN })
    equal(interface.getIcon(MIRA), { 0.5, 0.75, 0.75, 1 }, "nobody knows what they are doing")
end)

test("of who is in the zone of the dungeon it says so, and gives no time", function()
    local interface = Start()
    Write("Mira Sol", "Player-1")
    interface.clickOn("Where?")
    Answer("Mira Sol", "Westfall")
    local area = "dungeon zone, |cffa19e94Westfall|r"
    equal(interface.read(), { "OMW?", "Deadmines", "Whispered you", MIRA, area })
    equal(interface.getColor(area), GREEN)
end)

test("while one is asked for, the button of the others does nothing", function()
    local interface, questions = Start()
    Write("Mira Sol", "Player-1")
    Write("Borin Tak", "Player-2")
    interface.clickOn("Where?")
    interface.clickOn("Where?")
    equal(questions, { "x-Borin-Tak" })
    game.pass(5)
    interface.clickOn(MIRA)
    equal(questions, { "x-Borin-Tak", "x-Mira-Sol" }, "a line can be clicked too")
end)

test("the help says how to know where they are, and then how old that is", function()
    local interface = Start()
    Write("Mira Sol", "Player-1")
    local leave = interface.pointAt(MIRA)
    equal(interface.readHelp(), {
        "Mira Sol",
        "Zone | no data",
        "A whisper does not say where they are. The button asks the game, as a /who does.",
    })
    Answer("Mira Sol", "Westfall")
    local help = interface.readHelp()
    equal({ help[2], help[3], help[5] }, { "Zone | Westfall", "To the entrance | 0-10 min", "Seen | just now" })
    equal(help[6], "Click to ask the game again where they are.")
    leave()
    game.pass(180)
    interface.pointAt(MIRA)
    equal(interface.readHelp()[5], "Seen | 3 min ago")
end)

test("who joins the group goes from one list to the other", function()
    local interface = Start()
    Write("Mira Sol", "Player-1")
    game.party, game.names.party1, game.classes.party1 = 1, { "Mira", "Sol" }, "MAGE"
    game.fire("GROUP_ROSTER_UPDATE")
    local texts = table.concat(interface.read(), " / ")
    equal({ texts:find("Mira Sol", 1, true) ~= nil, texts:find("Whispered", 1, true) }, { true })
    Write("Borin Tak", "Player-2")
    texts = table.concat(interface.read(), " / ")
    equal(texts:find("Whispered you / ", 1, true) ~= nil, true)
    equal(texts:find("0 of 2 at the door", 1, true) ~= nil, true, "the count is still there")
end)

test("closed by hand it stays closed while there is somebody in the list", function()
    local interface = Start()
    Write("Mira Sol", "Player-1")
    interface.click()
    equal(interface.read(), {})
    Write("Borin Tak", "Player-2")
    equal(interface.read(), {})
    interface.type("")
    equal(interface.read()[4], BORIN)
    game.pass(601)
    equal(interface.read(), {}, "all of them wrote too long ago")
    Write("Mira Sol", "Player-1")
    equal(interface.read()[4], MIRA)
end)

test("the list goes away with the listing", function()
    local interface = Start()
    Write("Mira Sol", "Player-1")
    game.listing = nil
    game.fire("LFG_LIST_ACTIVE_ENTRY_UPDATE", nil)
    equal(interface.read(), {})
end)
