local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local WAITS = "|cff4fc3f7OMW?|r The panel will be here when you are in a group of up to five."
local OPEN = 6 -- texts on the screen with two in the group and no dungeon

--- Logs in with the interface, and with so many others in the group.
local function Start(others, saved)
    game.names.player, game.names.party1 = { "Tarn", "Hollow" }, { "Aldric", "Vey" }
    game.party = others
    local interface = suite.useInterface()
    suite.login(saved)
    return interface
end

local function ChangeGroup(others)
    game.party = others
    game.fire("GROUP_ROSTER_UPDATE")
end

test("the panel is closed until the player opens it", function()
    local interface = Start(1)
    equal(interface.read(), {})
    interface.type("")
    equal(#interface.read(), OPEN)
    equal(game.chat, {})
    interface.type("")
    equal(interface.read(), {})
end)

test("the button closes it, and it opens again", function()
    local interface = Start(1)
    interface.type("")
    interface.click()
    equal(interface.read(), {})
    interface.type("")
    equal(#interface.read(), OPEN)
end)

test("opened out of a group, it says that it waits, and comes and goes with the group", function()
    local interface = Start(0)
    interface.type("")
    equal(interface.read(), {})
    equal(game.chat, { WAITS })
    ChangeGroup(1)
    equal(#interface.read(), OPEN)
    ChangeGroup(0)
    equal(interface.read(), {})
    ChangeGroup(1)
    equal(#interface.read(), OPEN)
end)

test("it is not there in a raid", function()
    local interface = Start(1)
    interface.type("")
    game.isRaid = true
    ChangeGroup(4)
    equal(interface.read(), {})
end)

test("the panel is where the player left it, open or closed as it was", function()
    local interface = Start(1)
    interface.type("")
    interface.drag("TOPLEFT", _G.UIParent, "TOPLEFT", 40, -60)
    interface = Start(1, _G.OMWDB)
    equal(#interface.read(), OPEN)
    local point, _, relativePoint, x, y = unpack(interface.getPlace(), 1, 5)
    equal({ point, relativePoint, x, y }, { "TOPLEFT", "TOPLEFT", 40, -60 })
    interface.click()
    equal(Start(1, _G.OMWDB).read(), {})
end)

test("in Spanish it speaks Spanish", function()
    game.locale = "esES"
    local interface = Start(1)
    interface.type("")
    equal(interface.read(), { "OMW?", "Grupo", "Aldric Vey", "...", "Tú", "..." })
end)

test("a command that does not exist tells how to open the panel", function()
    local interface = Start(1)
    interface.type("something")
    equal(game.chat, { "|cff4fc3f7OMW?|r /omw opens and closes the panel with your group." })
    equal(interface.read(), {})
end)

local WESTFALL = 1436
local HERE, AWAY = { 0, 0, 0, 0 }, { 3000, 0, 0, 0 }
local DEADMINES = 799
local DOOR = { north = 0, west = 0, continent = 0, land = WESTFALL, radius = 30, isMeasured = true }

--- Puts a dungeon in the finder.
local function AddDungeon(activity, name, minLevel, maxLevel)
    local info = { fullName = name, categoryID = 2 }
    info.minLevelSuggestion, info.maxLevelSuggestion = minLevel, maxLevel
    game.activities[activity] = info
end

--- Opens the panel with three more in the group, each one doing something else.
local function StartJourney()
    game.names.party2, game.names.party3 = { "Mira", "Sol" }, { "Borin", "Tak" }
    game.positions.player, game.positions.party1 = HERE, AWAY
    game.positions.party2, game.positions.party3 = AWAY, HERE
    game.zones.party1, game.zoneNames[WESTFALL] = WESTFALL, "Westfall"
    game.dead.party2 = true
    game.classes.party1, game.levels.party1 = "MAGE", 19
    local interface = suite.useInterface()
    game.names.player, game.names.party1 = { "Tarn", "Hollow" }, { "Aldric", "Vey" }
    game.party = 3
    local ns = suite.login()
    AddDungeon(DEADMINES, "The Deadmines", 17, 26)
    ns.World:SetData({ places = {}, links = {}, doors = { [DEADMINES] = { DOOR } } })
    ns.Destination:Choose(DEADMINES)
    interface.type("")
    game.pass(20)
    return interface, ns
end

test("who comes and who goes somewhere else are told apart", function()
    local interface, ns = StartJourney()
    local state = "ON_THE_WAY"
    ns.Status.Get = function(_, member)
        return not member.isPlayer and state or nil
    end
    ns.Status.GetElsewhereMinutes = function()
        return 6
    end
    ns.Panel:Refresh()
    equal(interface.read()[5], "on the way, in Westfall")
    state = "ELSEWHERE"
    ns.Panel:Refresh()
    equal(interface.read()[5], "not coming this way for 6 min")
end)

test("of a flight of the player it says where to, and of the others only that they fly", function()
    local interface = StartJourney()
    game.flights = { { nodeID = 26, name = "Auberdine, Darkshore", slotIndex = 1, state = 1 } }
    game.fire("TAXIMAP_OPENED", 1)
    _G.TakeTaxiNode(1)
    game.taxi.player, game.taxi.party1 = true, true
    game.pass(2)
    local texts = interface.read()
    equal({ texts[4], texts[5] }, { "Aldric Vey", "flying" })
    equal({ texts[#texts - 1], texts[#texts] }, { "You", "flying to Auberdine" })
end)

test("the panel says what each one is doing, the player the last, and how many are at the door", function()
    local interface = StartJourney()
    equal(interface.read(), {
        "OMW?",
        "The Deadmines",
        "2 of 4 at the door",
        "Aldric Vey",
        "in Westfall",
        "5-15 min",
        "Mira Sol",
        "dead",
        "Borin Tak",
        "at the door",
        "You",
        "at the door",
    })
end)

test("a name has the color of the class, and white when it is not known", function()
    local interface = StartJourney()
    equal(interface.getColor("Aldric Vey"), { 0.25, 0.78, 0.92 })
    equal(interface.getColor("Borin Tak"), { 1, 1, 1 })
    game.classes.party1 = game.SECRET
    game.pass(2)
    equal(interface.getColor("Aldric Vey"), { 1, 1, 1 })
end)

test("the panel changes by itself, and counts apart who is inside", function()
    local interface = StartJourney()
    game.positions.party3 = nil
    game.offline.party2 = true
    game.pass(20)
    local texts = interface.read()
    equal({ texts[3], texts[8], texts[10] }, {
        "1 of 4 at the door, 1 inside (not confirmed)",
        "offline",
        "inside (not confirmed)",
    })
end)

test("who joins has a line, and who leaves has none", function()
    local interface = StartJourney()
    game.names.party4 = { "Ysel", "Dorn" }
    ChangeGroup(4)
    local texts = interface.read()
    equal({ #texts, texts[11], texts[13] }, { 14, "Ysel Dorn", "You" })
    ChangeGroup(1)
    equal(interface.read(), {
        "OMW?",
        "The Deadmines",
        "1 of 2 at the door",
        "Aldric Vey",
        "in Westfall",
        "5-15 min",
        "You",
        "at the door",
    })
end)

test("while the player cannot be placed the panel says so, and gives no count", function()
    local interface = StartJourney()
    game.positions.player = nil
    game.pass(2)
    local texts = interface.read()
    equal({ #texts, texts[3], texts[4], texts[5] }, { 12, "From here I see no positions", "Aldric Vey", "in Westfall" })
    equal(texts[6], "5-15 min", "the last one that was known")
    equal(interface.getColor("Aldric Vey"), { 0.63, 0.62, 0.58 })
    equal(interface.getColor("5-15 min"), { 0.63, 0.62, 0.58 })
    game.positions.player = HERE
    game.pass(2)
    equal(interface.read()[3], "2 of 4 at the door")
end)

test("every state has its words and its color in every language", function()
    local ns = select(2, StartJourney())
    for state in pairs(ns.Theme.STATES) do
        for _, locale in pairs(ns.Locales) do
            equal(type(locale["STATE_" .. state]), "string", state)
        end
    end
end)

test("who has stopped says for how long and where, and who moves says where", function()
    local interface = StartJourney()
    game.pass(30)
    equal(interface.read()[5], "stopped, in Westfall")
    game.pass(160)
    equal(interface.read()[5], "stopped for 3 min, in Westfall")
    equal(interface.getColor("stopped for 3 min, in Westfall"), { 1, 0.7, 0.28 })
    game.positions.party1 = { 3100, 0, 0, 0 }
    game.pass(2)
    equal(interface.read()[5], "moving, in Westfall")
    game.zones.party1 = nil
    game.pass(2)
    equal(interface.read()[5], "moving")
end)

test("who waits for a boat is at the dock, with for how long and where", function()
    local interface, ns = StartJourney()
    local dock = { north = 3000, west = 0, lands = { WESTFALL }, stop = "BOAT" }
    local crossing = { from = 1, to = 1, seconds = 60, wait = 300, kind = "RIDE" }
    ns.World:SetData({ places = { dock }, links = { crossing } })
    game.pass(50)
    equal(interface.read()[5], "at the dock for 1 min, in Westfall")
end)

test("when the latest is not known the time is a least, and on a flight there is none", function()
    local interface, ns = StartJourney()
    local flight = { from = 1, to = 2, seconds = 600, kind = "LONG_FLIGHT" }
    local places = {
        { north = 3000, west = 0, lands = { 1 }, stop = "FLIGHT" },
        { north = 0, west = 0, lands = { WESTFALL }, stop = "FLIGHT" },
    }
    ns.World:SetData({ places = places, links = { flight } })
    ns.Estimate:SetDoors({ DOOR })
    game.zones.party1 = 1
    game.pass(6)
    equal(interface.read()[6], "5+ min")
    game.taxi.party1 = true
    game.pass(6)
    local texts = interface.read()
    equal({ texts[5], texts[6] }, { "flying", "Mira Sol" })
end)

test("without a dungeon it is only the group, with no times and no count", function()
    local interface, ns = StartJourney()
    ns.Destination:Choose(nil)
    game.pass(2)
    local texts = interface.read()
    equal({ texts[2], texts[3] }, { "Group", "Aldric Vey" })
    equal({ texts[4], texts[5] }, { "in Westfall", "Mira Sol" })
    for _, text in ipairs(texts) do
        equal(text:find("at the door", 1, true) or text:find(" min$"), nil, text)
    end
end)

test("without a known door the times are to the player, who needs none", function()
    local interface, ns = StartJourney()
    local DALARAN = 1978
    AddDungeon(DALARAN, "Dalaran", 25, 35)
    game.zones.player = WESTFALL
    ns.Destination:Choose(DALARAN)
    game.pass(2)
    local texts = interface.read()
    equal({ texts[2], texts[3] }, { "Dalaran", "I do not know its door: the times are to you" })
    equal(texts[6], "5-15 min")
    equal({ texts[#texts - 1], texts[#texts] }, { "You", "in Westfall" })
end)

local STOCKADES, BLACKROCK, CRYPTS = 802, 811, 1693

--- Opens the panel of a group that is listed for the Deadmines, with four dungeons in the finder.
local function StartListed()
    local interface = Start(1)
    AddDungeon(DEADMINES, "The Deadmines", 17, 26)
    AddDungeon(STOCKADES, "The Stockades", 22, 32)
    AddDungeon(BLACKROCK, "Blackrock Depths", 60, 0)
    AddDungeon(CRYPTS, "Karazhan Crypts", 0, 0)
    game.listing = { DEADMINES }
    game.fire("LFG_LIST_ACTIVE_ENTRY_UPDATE", nil)
    interface.type("")
    return interface
end

test("a click on the dungeon opens the list of all of them, with the one of the finder first", function()
    local interface = StartListed()
    equal(interface.read()[2], "The Deadmines")
    equal(interface.readList(), {
        "* Automatic | as in the finder",
        "Choose by hand",
        "Karazhan Crypts",
        "The Deadmines | 17-26",
        "The Stockades | 22-32",
        "Blackrock Depths | 60",
    })
end)

test("the one that the player chooses is there at once, and Automatic goes back to the finder", function()
    local interface = StartListed()
    interface.choose("The Stockades")
    equal(interface.read()[2], "The Stockades")
    local lines = interface.readList()
    equal({ lines[1], lines[5] }, { "Automatic | as in the finder", "* The Stockades | 22-32" })
    interface.choose("Automatic")
    equal(interface.read()[2], "The Deadmines")
end)
