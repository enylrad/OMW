local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local DEADMINES, STOCKADES, MARAUDON = 799, 802, 809
local ELWYNN, WESTFALL, STORMWIND, THE_BARRENS = 1429, 1436, 1453, 1413
local DUNGEONS = 2
local GOLDSHIRE = { -9465, 65, 0, 0 }

local GREEN, GOLD, ORANGE = { 0.3, 1, 0.42 }, { 1, 0.82, 0 }, { 1, 0.6, 0.28 }
local NOTE = "The zone is the one of your last search: they may have moved. "
    .. "We do not know their mount, their flights or their hearthstone."

--- Makes a listing for the Deadmines, or for others, and gives its number.
local function List(area, ...)
    local result = #game.results + 1
    game.results[result] = {
        info = { activityIDs = ... and { ... } or { DEADMINES }, isDelisted = false, hasSelf = false },
        leader = { name = "Mira Sol", level = 20, classFilename = "ROGUE", areaName = area },
    }
    return result
end

--- The player alone in Goldshire, with the finder open.
local function Start()
    local function Dungeon(name)
        return { fullName = name, categoryID = DUNGEONS, minLevelSuggestion = 1, maxLevelSuggestion = 60 }
    end
    game.activities = {
        [DEADMINES] = Dungeon("Deadmines"),
        [STOCKADES] = Dungeon("Stormwind Stockades"),
        [MARAUDON] = Dungeon("Maraudon"),
    }
    game.zoneNames = {
        [ELWYNN] = "Elwynn Forest",
        [WESTFALL] = "Westfall",
        [STORMWIND] = "Stormwind City",
        [THE_BARRENS] = "The Barrens",
    }
    game.names.player = { "Tarn", "Hollow" }
    game.positions.player, game.zones.player = GOLDSHIRE, ELWYNN
    local interface = suite.useInterface()
    local ns = suite.login()
    interface.openFinder()
    return interface, ns
end

test("a row says how long who leads the listing needs, and where they are", function()
    local interface = Start()
    interface.showListing(List("Stormwind City"))
    equal(interface.read(), { "3-10 min", "Stormwind City" })
    equal(interface.getColor("3-10 min"), GREEN)
end)

test("the color tells near, far and another continent apart", function()
    local interface = Start()
    local row = interface.showListing(List("Westfall"))
    equal(interface.read(), { "dungeon zone", "Westfall" })
    equal(interface.getColor("dungeon zone"), GREEN)
    interface.showListing(List("Elwynn Forest"), row)
    equal(interface.read(), { "3+ min", "Elwynn Forest" })
    equal(interface.getColor("3+ min"), GOLD)
    interface.showListing(List("The Barrens"), row)
    equal(interface.read()[2], "The Barrens")
    equal(interface.getColor(interface.read()[1]), ORANGE)
end)

test("who is in the dungeon of the listing is told apart from who is in another one", function()
    local interface = Start()
    local row = interface.showListing(List("Maraudon"))
    equal(interface.read(), { "in another dungeon", "Maraudon" })
    equal(interface.getColor("in another dungeon"), ORANGE)
    interface.pointAtListing(row)
    equal(interface.readHelp(), {
        "OMW?",
        "Zone | Maraudon",
        "They are in another dungeon, and nobody knows for how long.",
    })
    interface.showListing(List("Maraudon", MARAUDON), row)
    equal(interface.read(), { "in the dungeon", "Maraudon" })
    equal(interface.getColor("in the dungeon"), GREEN)
    interface.pointAtListing(row)
    equal(interface.readHelp()[3], "They are in the dungeon already.")
end)

test("a row that the game uses again says nothing of the listing before", function()
    local interface = Start()
    local row = interface.showListing(List("Stormwind City"))
    local gone = List("Westfall")
    game.results[gone].info.isDelisted = true
    interface.showListing(gone, row)
    equal(interface.read(), {})
    interface.showListing(List("Behind the Moon"), row)
    equal(interface.read(), { "Behind the Moon" }, "a place that nobody knows how far it is")
end)

test("the rows change with the dungeon that the player chooses", function()
    local interface, ns = Start()
    interface.showListing(List("Stormwind City", DEADMINES, STOCKADES))
    interface.showListing(List("Westfall", DEADMINES, STOCKADES)):Hide()
    equal(interface.read(), { "Stormwind City" })
    ns.Destination:Choose(STOCKADES)
    equal(interface.read(), { "dungeon zone", "Stormwind City" })
end)

test("pointing at a row tells the time to the dungeon and to the player, and what is not known", function()
    local interface = Start()
    local leave = interface.pointAtListing(interface.showListing(List("Westfall")))
    equal(interface.readHelp(), {
        "OMW?",
        "Zone | Westfall",
        "To the entrance | 0-10 min",
        "To you | 2+ min",
        NOTE,
    })
    leave()
    equal(interface.readHelp(), {})
end)

test("who is in the zone of the player, and far from the dungeon, is in their zone and not in its one", function()
    local interface = Start()
    interface.pointAtListing(interface.showListing(List("The Barrens")))
    game.positions.player, game.zones.player = { -450, -2650, 0, 1 }, THE_BARRENS
    interface.pointAtListing(interface.showListing(List("The Barrens")))
    equal(interface.readHelp()[4], "To you | your zone")
    equal(interface.readHelp()[3]:find("zone"), nil)
end)

test("the help says that there is no data, and not nothing", function()
    local interface = Start()
    interface.pointAtListing(interface.showListing(List("Behind the Moon")))
    equal(interface.readHelp(), {
        "OMW?",
        "Zone | Behind the Moon",
        "To the entrance | no data",
        "To you | no data",
        NOTE,
    })
end)

test("a listing that says nothing leaves no help of the one before", function()
    local interface = Start()
    interface.pointAtListing(interface.showListing(List("Westfall")))
    interface.pointAtListing(interface.showListing(List(nil)))
    equal(interface.readHelp(), {})
end)

test("the finder closing its help does not take away the one of somebody else", function()
    local interface = Start()
    local leave = interface.pointAtListing(interface.showListing(List("Westfall")))
    _G.GameTooltip:SetOwner(_G.UIParent, "ANCHOR_RIGHT")
    _G.GameTooltip:SetText("another one")
    _G.GameTooltip:Show()
    leave()
    equal(interface.readHelp(), { "another one" })
end)
