local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local DEADMINES = 799
local ELWYNN = 1429
local DUNGEONS = 2
local GOLDSHIRE = { -9465, 65, 0, 0 }

local UNTOUCHED = {
    "The panel",
    "Open it by itself when going to a dungeon | yes",
    "Open it with the finder | yes",
    "Close it when the five of you are there | yes",
    "Size | 100%",
    "Before inviting",
    "Time and zone in each row of the finder | yes",
    "List of who whispers to you | yes",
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
    game.writers = { ["Player-1"] = { class = "MAGE", level = 20 } }
    local interface = suite.useInterface()
    return interface, suite.login(saved)
end

local function Write(name, guid)
    game.fire("CHAT_MSG_WHISPER", "inv", name, "", "", "", "", 0, 0, "", 0, 1, guid)
end

test("the page says what the addon does by itself", function()
    equal(Start(0).readOptions(), UNTOUCHED)
end)

test("what the player chooses is there after a /reload", function()
    local interface = Start(0)
    interface.setOption("Size", 120)
    interface.setOption("Open it with the finder", false)
    local options = Start(0, _G.OMWDB).readOptions()
    equal({ options[3], options[5] }, { "Open it with the finder | no", "Size | 120%" })
end)

test("a damaged option is as if nobody had touched it", function()
    local options = { scale = 900, opensWithFinder = "no", showsWhispers = 1 }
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

test("the log is the same one as the one of the command", function()
    local interface = Start(0)
    interface.setOption("Log to find faults", true)
    equal(_G.OMWDB.debug.isOn, true)
    interface.type("debug")
    local options = interface.readOptions()
    equal(options[#options], "Log to find faults | no")
end)
