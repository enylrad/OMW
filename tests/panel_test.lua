local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local OPEN = 8 -- texts on the screen with two in the group and no dungeon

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

test("without a dungeon the panel is closed until the player opens it", function()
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

test("opened out of a group, it says what to do, and goes away with the group", function()
    local interface = Start(0)
    interface.type("")
    equal(interface.read(), {
        "OMW?",
        "Choose a destination",
        "Destination",
        "Choose where to go. Your group and who whispers to you will be here too.",
    })
    ChangeGroup(1)
    equal(#interface.read(), OPEN)
    ChangeGroup(0)
    equal(interface.read(), {})
    ChangeGroup(1)
    equal(interface.read(), {}, "it is another group")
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

test("it can also be dragged from the line of a player", function()
    local interface = Start(1)
    interface.type("")
    interface.dragFrom("Aldric Vey", "TOPLEFT", _G.UIParent, "TOPLEFT", 40, -60)
    interface = Start(1, _G.OMWDB)
    equal({ unpack(interface.getPlace(), 3, 5) }, { "TOPLEFT", 40, -60 })
end)

test("in Spanish it speaks Spanish", function()
    game.locale = "esES"
    local interface = Start(1)
    interface.type("")
    equal(
        interface.read(),
        { "OMW?", "Elige un destino", "Destino", "Tiempos hasta ti", "Aldric Vey", "...", "Tú", "..." }
    )
end)

test("a command that does not exist tells how to open the panel", function()
    local interface = Start(1)
    interface.type("something")
    equal(game.chat, { "|cff4fc3f7OMW?|r /omwparty opens and closes the panel with your group." })
    equal(interface.read(), {})
end)

local WESTFALL = 1436
local MUTED_WESTFALL = "|cffa19e94Westfall|r"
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
    game.pass(14)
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
    equal(interface.read()[6], "On the way, " .. MUTED_WESTFALL)
    state = "ELSEWHERE"
    ns.Panel:Refresh()
    equal(interface.read()[6], "Not coming this way 6 min")
end)

test("the time of who is not coming is gray, and the help says what it is", function()
    local interface, ns = StartJourney()
    local state
    ns.Status.Get = function(_, member)
        return member.key == "Aldric Vey" and state or nil
    end
    ns.Status.GetElsewhereMinutes = function()
        return 6
    end
    interface.pointAt("Aldric Vey")
    local seen = {}
    for i, told in ipairs({ "STOPPED", "ELSEWHERE", "DEAD", "ON_THE_WAY" }) do
        state = told
        ns.Panel:Refresh()
        local help = interface.readHelp()
        seen[i] = { interface.getColor("6-12 min"), help[#help] }
    end
    local isNotComing = { { 0.63, 0.62, 0.58 }, "If they come now | 6-12 min" }
    equal(seen, { isNotComing, isNotComing, isNotComing, { { 1, 1, 1 }, "To the entrance | 6-12 min" } })
end)

test("of a flight of the player it says where to, and of the others only that they fly", function()
    local interface = StartJourney()
    game.flights = { { nodeID = 26, name = "Auberdine, Darkshore", slotIndex = 1, state = 1 } }
    game.fire("TAXIMAP_OPENED", 1)
    _G.TakeTaxiNode(1)
    game.taxi.player, game.taxi.party1 = true, true
    game.pass(2)
    local texts = interface.read()
    equal({ texts[5], texts[6] }, { "Aldric Vey", "Flying" })
    equal({ texts[#texts - 1], texts[#texts] }, { "You", "Flying to |cffa19e94Auberdine|r" })
end)

test("the panel says what each one is doing, the player the last, and how many are at the door", function()
    local interface = StartJourney()
    equal(interface.read(), {
        "OMW?",
        "The Deadmines",
        "Destination · dungeon",
        "2 of 4 arrived",
        "Aldric Vey",
        "In Westfall",
        "6-12 min",
        "Mira Sol",
        "Dead",
        "Borin Tak",
        "At the door",
        "You",
        "At the door",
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
    equal({ texts[4], texts[9], texts[11] }, {
        "1 of 4 arrived, 1 maybe inside",
        "Offline",
        "Inside (not confirmed)",
    })
end)

test("who joins has a line, and who leaves has none", function()
    local interface = StartJourney()
    game.names.party4 = { "Ysel", "Dorn" }
    ChangeGroup(4)
    local texts = interface.read()
    equal({ #texts, texts[12], texts[14] }, { 15, "Ysel Dorn", "You" })
    ChangeGroup(1)
    equal(interface.read(), {
        "OMW?",
        "The Deadmines",
        "Destination · dungeon",
        "1 of 2 arrived",
        "Aldric Vey",
        "In Westfall",
        "6-12 min",
        "You",
        "At the door",
    })
end)

test("while the player cannot be placed the panel says so, and gives no count", function()
    local interface = StartJourney()
    game.positions.player = nil
    game.pass(2)
    local texts = interface.read()
    equal({ #texts, texts[4], texts[5], texts[6] }, { 13, "From here I see no positions", "Aldric Vey", "In Westfall" })
    equal(texts[7], "6-12 min", "the last one that was known")
    equal(interface.getColor("Aldric Vey"), { 0.63, 0.62, 0.58 })
    equal(interface.getColor("6-12 min"), { 0.63, 0.62, 0.58 })
    game.positions.player = HERE
    game.pass(2)
    equal(interface.read()[4], "2 of 4 arrived")
end)

test("every state has its words and its color in every language", function()
    local ns = select(2, StartJourney())
    for state in pairs(ns.Theme.STATES) do
        for _, locale in pairs(ns.Locales) do
            equal(type(locale["STATE_" .. state]), "string", state)
        end
    end
end)

test("every state has an icon of its own, and before knowing it, the one of no data", function()
    local interface, ns = StartJourney()
    local state
    ns.Status.Get = function()
        return state
    end
    ns.Status.GetElsewhereMinutes = function()
        return 6
    end
    ns.Panel:Refresh()
    equal(interface.getIcon("Aldric Vey"), { 0.5, 0.75, 0.75, 1 }, "the third one of the last row")
    local owners = {}
    local sharing = { MAYBE_INSIDE = "INSIDE", AT_STONE = "AT_DOOR" } -- the same place, or as good as it
    for each in pairs(ns.Theme.STATES) do
        state = each
        ns.Panel:Refresh()
        local piece = table.concat(interface.getIcon("Aldric Vey") or {}, " ")
        equal(piece ~= "", true, state)
        local owner = sharing[state] or state
        equal(owners[piece] or owner, owner)
        owners[piece] = owner
    end
    equal(interface.getIcon("You"), interface.getIcon("Aldric Vey"))
    state = "FLYING"
    ns.Panel:Refresh()
    equal(interface.getIcon("You"), { 0, 0.25, 0.25, 0.5 }, "the first one of the second row")
end)

test("who has stopped says for how long and where, and who moves says where", function()
    local interface = StartJourney()
    game.pass(30)
    equal(interface.read()[6], "Stopped, " .. MUTED_WESTFALL)
    game.pass(160)
    equal(interface.read()[6], "Stopped 3 min, " .. MUTED_WESTFALL)
    equal(interface.getColor("Stopped 3 min, " .. MUTED_WESTFALL), { 1, 0.7, 0.28 })
    game.positions.party1 = { 3100, 0, 0, 0 }
    game.pass(2)
    equal(interface.read()[6], "Moving, " .. MUTED_WESTFALL)
    game.zones.party1 = nil
    game.pass(2)
    equal(interface.read()[6], "Moving")
end)

test("who uses their hearthstone says where to, without a time, and once there how long they need", function()
    local interface = StartJourney()
    equal(interface.read()[7], "6-12 min")
    game.areas[87] = "Goldshire"
    local function Hear(text)
        game.fire("CHAT_MSG_ADDON", "OMWParty", text, "PARTY", "Aldric Vey", "", 0, 0, "", 0)
    end
    Hear("1 TELEPORT 1 87")
    equal(interface.read()[6], "Hearthstone to " .. MUTED_WESTFALL:gsub("Westfall", "Goldshire"))
    Hear("1 TELEPORT 2 0")
    equal(interface.read()[6], "Teleporting")
    equal(interface.read()[7], "Mira Sol", "nobody knows how long they need from there")
    game.pass(6)
    Hear("1 TELEPORT 0 0")
    game.pass(2)
    equal(interface.read()[7], "6-12 min")
end)

test("who has a hearthstone that saves a lot has the time with it too, and where it goes in the help", function()
    local GOLDSHIRE, BLUE = 87, { 0.49, 0.79, 1 }
    local interface, ns = StartJourney()
    local homes = { [GOLDSHIRE] = { land = WESTFALL, north = 1000, west = 0 } } -- a third of the way
    ns.World:SetData({ places = {}, links = {}, homes = homes, doors = { [DEADMINES] = { DOOR } } })
    game.areas[GOLDSHIRE] = "Goldshire"
    local function Hear(text)
        game.fire("CHAT_MSG_ADDON", "OMWParty", text, "PARTY", "Aldric Vey", "", 0, 0, "", 0)
        game.pass(6)
    end
    local function ReadHelp()
        interface.pointAt("Aldric Vey")
        local help = {}
        for _, text in ipairs(interface.readHelp()) do
            help[#help + 1] = text:find("earthstone") and text or nil
        end
        return help
    end
    equal(ReadHelp(), {})
    equal(interface.hasStone("Aldric Vey"), false)
    Hear("1 STONE 87 0")
    equal(ReadHelp(), {
        "With the hearthstone to Goldshire | 2-5 min",
        "Hearthstone | Ready",
    })
    equal({ interface.getColor("2-5 min"), interface.hasStone("Aldric Vey") }, { BLUE, true })
    equal(interface.read()[7], "6-12 min", "the usual one is where it was")
    Hear("1 STONE 87 60")
    equal(ReadHelp()[2], "Hearthstone | In 1 min")
    Hear("1 TELEPORT 1 87")
    equal(interface.read()[7], "2-5 min", "the only time of who is using it is the one from there")
    equal(interface.hasStone("Aldric Vey"), false)
end)

test("who waits for a boat is at the dock, with for how long and where", function()
    local interface, ns = StartJourney()
    local dock = { north = 3000, west = 0, lands = { WESTFALL }, stop = "BOAT" }
    local crossing = { from = 1, to = 1, seconds = 60, wait = 300, kind = "RIDE" }
    ns.World:SetData({ places = { dock }, links = { crossing } })
    game.pass(50)
    equal(interface.read()[6], "At the dock 1 min, " .. MUTED_WESTFALL)
    equal(interface.getColor("At the dock 1 min, " .. MUTED_WESTFALL), { 0.49, 0.79, 1 })
    game.pass(360)
    equal(interface.read()[6], "At the dock 7 min, " .. MUTED_WESTFALL)
    equal(interface.getColor("At the dock 7 min, " .. MUTED_WESTFALL), { 1, 0.7, 0.28 }, "the boat has gone")
end)

test("when the latest is not known the time is a least, and on a flight there is one too", function()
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
    equal(interface.read()[7], "10+ min")
    game.taxi.party1 = true
    game.pass(6)
    local texts = interface.read()
    equal({ texts[6], texts[7] }, { "Flying", "8-12 min" })
end)

test("pointing at somebody tells what is known of them, while the mouse is there", function()
    local interface = StartJourney()
    equal(interface.readHelp(), {})
    local leave = interface.pointAt("Aldric Vey")
    equal(interface.readHelp(), { "Aldric Vey", "Zone | Westfall", "To the entrance | 6-12 min" })
    game.pass(80)
    equal(interface.readHelp()[2], "Status | Stopped 1 min", "it changes with the panel")
    leave()
    equal(interface.readHelp(), {})
    game.pass(2)
    equal(interface.readHelp(), {})
end)

test("of who has arrived, or is dead, there is no time to tell", function()
    local interface = StartJourney()
    interface.pointAt("Borin Tak")
    equal(interface.readHelp(), { "Borin Tak", "Status | At the door" })
    interface.pointAt("Mira Sol")
    equal(interface.readHelp(), { "Mira Sol", "Status | Dead" })
    game.positions.player, game.zones.player = AWAY, WESTFALL
    game.pass(12)
    interface.pointAt("You")
    local texts = interface.readHelp()
    equal({ texts[1], texts[#texts] }, { "Tarn Hollow", "To the entrance | 3-12 min" })
end)

test("what is only a guess says so", function()
    local interface = StartJourney()
    interface.pointAt("Borin Tak")
    game.positions.party3 = nil
    game.pass(20)
    equal(interface.readHelp(), {
        "Borin Tak",
        "Status | Inside (not confirmed)",
    })
end)

test("the help goes away with the line, and with the panel", function()
    local interface = StartJourney()
    interface.pointAt("Borin Tak")
    ChangeGroup(1)
    equal(interface.readHelp(), {})
    interface.pointAt("Aldric Vey")
    interface.type("")
    equal(interface.readHelp(), {})
end)

test("two arrows beside the name tell who has the addon", function()
    local GREEN, GREY = { 0.44, 0.88, 0.54 }, { 0.42, 0.39, 0.34 }
    for _, isMute in ipairs({ false, true }) do
        game.isMute = isMute
        local interface = StartJourney()
        game.pass(4)
        equal(interface.getLink("Aldric Vey"), nil)
        game.fire("CHAT_MSG_ADDON", "OMWParty", "1 HELLO", "PARTY", "Aldric Vey")
        game.pass(4)
        equal(interface.getLink("Aldric Vey"), { GREEN, isMute and GREY or GREEN })
        equal(interface.getLink("Mira Sol"), nil)
    end
end)

test("the arrows of the player tell if they send and if somebody sends them", function()
    local GREEN, GREY = { 0.44, 0.88, 0.54 }, { 0.42, 0.39, 0.34 }
    for _, isMute in ipairs({ false, true }) do
        game.isMute = isMute
        local interface = StartJourney()
        game.pass(4)
        equal(interface.getLink("You"), { GREY, isMute and GREY or GREEN })
        game.fire("CHAT_MSG_ADDON", "OMWParty", "1 HELLO", "PARTY", "Aldric Vey")
        game.pass(4)
        equal(interface.getLink("You"), { GREEN, isMute and GREY or GREEN })
    end
end)

test("the sign of the gear is there only when it is worn or broken, and the help always tells how much", function()
    local AMBER, RED = { 1, 0.7, 0.28 }, { 1, 0.42, 0.37 }
    local interface = StartJourney()
    local function Tell(text)
        game.fire("CHAT_MSG_ADDON", "OMWParty", text, "PARTY", "Aldric Vey")
        game.pass(2)
        interface.pointAt("Aldric Vey")
        return interface.getGear("Aldric Vey"), table.concat(interface.readHelp(), " / ")
    end
    local sign, help = Tell("1 HELLO")
    equal({ sign, help:find("Gear", 1, true) }, {})
    for _, case in ipairs({
        { "1 GEAR 80 0", nil, "Gear | 80%" },
        { "1 GEAR 50 0", { 0, AMBER }, "Gear | 50%" },
        { "1 GEAR 60 1", { 0.5, RED }, "Gear | 60%, 1 broken piece" },
        { "1 GEAR 60 3", { 0.5, RED }, "Gear | 60%, 3 broken pieces" },
    }) do
        sign, help = Tell(case[1])
        equal(sign, case[2], case[1])
        equal(help:find(case[3], 1, true) ~= nil, true, case[1])
    end
    game.gear = { { 20, 100 } }
    game.fire("UPDATE_INVENTORY_DURABILITY")
    game.pass(2)
    equal(interface.getGear("You"), { 0, AMBER })
    equal(interface.getGear("Mira Sol"), nil)
end)

test("without a dungeon it is only the group, with the times to the player and no count", function()
    local interface, ns = StartJourney()
    game.zones.player = WESTFALL
    ns.Destination:Choose(nil)
    game.pass(2)
    local texts = interface.read()
    equal({ texts[2], texts[4], texts[5] }, { "Choose a destination", "Times are to you", "Aldric Vey" })
    equal({ texts[6], texts[7], texts[8] }, { "In Westfall", "6-12 min", "Mira Sol" })
    equal(
        { texts[#texts - 1], texts[#texts] },
        { "You", "In Westfall" },
        "the player needs none, and there is no count"
    )
    interface.pointAt("Aldric Vey")
    equal(interface.readHelp()[3], "To you | 6-12 min")
end)

test("without a known door the times are to the player, who needs none", function()
    local interface, ns = StartJourney()
    local DALARAN = 9978
    AddDungeon(DALARAN, "Dalaran", 25, 35)
    game.zones.player = WESTFALL
    ns.Destination:Choose(DALARAN)
    game.pass(2)
    local texts = interface.read()
    equal({ texts[2], texts[4] }, { "Dalaran", "Door not known: times are to you" })
    equal(texts[7], "6-12 min")
    interface.pointAt("Aldric Vey")
    equal(interface.readHelp()[3], "To you | 6-12 min")
    equal({ texts[#texts - 1], texts[#texts] }, { "You", "In Westfall" })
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
    return interface
end

test("a long name is written smaller, so that it is whole in its plaque, and the next one is not", function()
    local interface = StartListed()
    AddDungeon(STOCKADES, "Cumbre de Roca Negra Superior", 55, 60)
    interface.choose("Cumbre de Roca Negra Superior", "Dungeons")
    equal(interface.getTextWidth("Cumbre de Roca Negra Superior"), 172)
    interface.choose("The Deadmines", "Dungeons")
    equal(interface.getTextWidth("The Deadmines"), 104)
end)

test("a click on the destination opens a menu, with the one of the finder first", function()
    local interface = StartListed()
    equal({ interface.read()[2], interface.read()[3] }, { "The Deadmines", "Destination · dungeon" })
    equal(interface.readList(), {
        "* Automatic | from the finder",
        "Choose by hand",
        "Dungeons >",
        "With you | wherever you are",
    })
    equal(interface.readList("Dungeons"), {
        "Karazhan Crypts",
        "The Deadmines | 17-26",
        "The Stockades | 22-32",
        "Blackrock Depths | 60",
    })
end)

test("the list has the cities and the towns too, and the panel speaks of no door there", function()
    local GOLDSHIRE_AREA, STORMWIND_AREA, ELWYNN = 87, 1519, 1429
    game.areas = { [GOLDSHIRE_AREA] = "Goldshire", [STORMWIND_AREA] = "Stormwind City" }
    game.zoneNames = { [ELWYNN] = "Elwynn Forest" }
    game.positions.player, game.zones.player = { -9480, 64, 0, 0 }, ELWYNN
    local interface = StartListed()
    interface.choose("Stormwind City", "Cities")
    equal({ interface.read()[2], interface.read()[3] }, { "Stormwind City", "Destination · city" })
    interface.choose("Goldshire", "Towns")
    game.pass(30)
    equal(interface.readList(), {
        "Automatic | from the finder",
        "Choose by hand",
        "Dungeons >",
        "Cities >",
        "* Towns >",
        "With you | wherever you are",
    })
    equal(interface.readList("Cities"), { "Stormwind City" })
    equal(interface.readList("Towns"), { "* Goldshire | Elwynn Forest" })
    equal({ interface.read()[2], interface.read()[3] }, { "Goldshire", "Destination · town" })
    local texts = table.concat(interface.read(), " / ")
    equal(texts:find("You / Has arrived", 1, true) ~= nil, true)
    equal(texts:find("You have arrived / Goldshire", 1, true) ~= nil, true)
    interface.pointAt("Aldric Vey")
    equal(table.concat(interface.readHelp(), " / "):find("entrance", 1, true), nil)
end)

test("the one that the player chooses is there at once, and Automatic goes back to the finder", function()
    local interface = StartListed()
    interface.choose("The Stockades", "Dungeons")
    equal(interface.read()[2], "The Stockades")
    local lines = interface.readList()
    equal({ lines[1], lines[3] }, { "Automatic | from the finder", "* Dungeons >" })
    equal(interface.readList("Dungeons")[3], "* The Stockades | 22-32")
    interface.choose("Automatic")
    equal(interface.read()[2], "The Deadmines")
end)

local FRAME = 1 / 60

test("the first menu opens down and the second one to its side, both in 0.16 seconds", function()
    local interface = StartListed()
    local first, second = interface.openMenu(), interface.openMenu(true)
    equal({ first.measure()[3], second.measure()[3] }, { 0, 0 }, "nothing is seen before they have their size")
    interface.draw(4 * FRAME)
    local down, aside = first.measure(), second.measure()
    equal({ down[1], down[2] > 55 and down[2] < 100, down[4] }, { 200, true, true })
    equal({ aside[1] > 110 and aside[1] < 200, aside[2], aside[4] }, { true, 100, true })
    interface.draw(0.16)
    equal({ first.measure(), second.measure() }, { { 200, 100, 1, false }, { 200, 100, 1, false } })
end)

test("a menu that closes while it opens leaves its frame as the game gave it", function()
    local interface = StartListed()
    local menu = interface.openMenu()
    interface.draw(4 * FRAME)
    menu.close()
    equal({ menu.measure()[3], menu.measure()[4] }, { 1, false })
end)

test("the arrow of the destination turns while the menu is open, and goes back", function()
    local interface = StartListed()
    local menu = interface.openMenu()
    interface.draw(0.2)
    equal(interface.getMenuArrow(), math.pi)
    menu.close()
    interface.draw(4 * FRAME)
    equal(interface.getMenuArrow() > 0 and interface.getMenuArrow() < math.pi, true)
    interface.draw(0.2)
    equal(interface.getMenuArrow(), 0)
end)

test("what is chosen comes into its place from below, and what was there already does not move", function()
    local interface = StartListed()
    equal(interface.measureText("The Deadmines"), { 0, 1 })
    interface.choose("The Stockades", "Dungeons")
    equal(interface.measureText("The Stockades"), { -7, 0 })
    interface.draw(0.25)
    equal(interface.measureText("The Stockades"), { 0, 1 })
end)

test("the player can be the destination, and the panel tells that the times are to them", function()
    local interface = StartListed()
    game.positions.player, game.zones.player = { -9480, 64, 0, 0 }, 1429
    interface.choose("With you")
    game.pass(1)
    local texts = interface.read()
    equal({ texts[2], texts[3], texts[4] }, { "With you", "Destination", "Times are to you" })
    equal(interface.readList()[4], "* With you | wherever you are")
end)

test("what the leader chose is told as theirs, in the panel and in Automatic", function()
    game.leader = "party1"
    local interface = StartListed()
    game.fire("CHAT_MSG_ADDON", "OMWParty", "1 LEADS 1 802", "PARTY", "Aldric Vey", "", 0, 0, "", 0)
    game.pass(2)
    equal({ interface.read()[2], interface.read()[3] }, { "The Stockades", "Destination · from the leader" })
    equal(interface.readList()[1], "* Automatic | from the leader")
end)

test("Automatic says that there is nothing yet when the finder says no dungeon", function()
    local interface = Start(1)
    interface.type("")
    equal({ interface.read()[2], interface.read()[3] }, { "Choose a destination", "Destination" })
    equal(interface.readList(), {
        "* Automatic | nothing yet",
        "Choose by hand",
        "With you | wherever you are",
    })
end)

local DEADMINES_MAP, STOCKADES_MAP = 36, 34

--- Logs in with so many others, and with the Deadmines in the listing of the group unless told otherwise.
local function StartGroup(others, saved, isUnlisted)
    AddDungeon(DEADMINES, "The Deadmines", 17, 26)
    AddDungeon(STOCKADES, "The Stockades", 22, 32)
    game.activities[DEADMINES].mapID, game.activities[STOCKADES].mapID = DEADMINES_MAP, STOCKADES_MAP
    game.names.party2 = { "Mira", "Sol" }
    game.listing = not isUnlisted and { DEADMINES } or nil
    return Start(others, saved)
end

--- Goes through a loading screen to a dungeon, or out of it.
local function Load(map)
    game.fire("PLAYER_LEAVING_WORLD")
    game.dungeon = map
    game.fire("PLAYER_ENTERING_WORLD", false, false)
end

local function IsOpen(interface)
    return #interface.read() > 0
end

test("the panel opens by itself when somebody joins a group with a dungeon, and closes when it ends", function()
    local interface = StartGroup(0)
    equal(IsOpen(interface), false, "nobody has come yet")
    ChangeGroup(1)
    equal(interface.read()[2], "The Deadmines")
    ChangeGroup(0)
    equal(IsOpen(interface), false)
end)

test("a group that gets a dungeon later opens it then", function()
    local interface = StartGroup(1, nil, true)
    equal(IsOpen(interface), false)
    game.listing = { DEADMINES }
    game.fire("LFG_LIST_ACTIVE_ENTRY_UPDATE", nil)
    equal(IsOpen(interface), true)
end)

test("closed by hand it stays so, until somebody joins or the group goes somewhere else", function()
    local interface = StartGroup(2)
    interface.click()
    game.pass(20)
    ChangeGroup(1)
    equal(IsOpen(interface), false, "somebody left")
    ChangeGroup(2)
    equal(IsOpen(interface), true, "somebody joined")
    interface.click()
    game.listing = { STOCKADES }
    game.fire("LFG_LIST_ACTIVE_ENTRY_UPDATE", nil)
    equal(IsOpen(interface), true, "another dungeon")
end)

test("somebody who takes the place of another one is new", function()
    local interface = StartGroup(2)
    interface.click()
    game.names.party2 = { "Borin", "Tak" }
    ChangeGroup(2)
    equal(IsOpen(interface), true)
end)

test("a /reload leaves it as it was, also when the names come late", function()
    local interface = StartGroup(1)
    interface.click()
    interface = StartGroup(1, _G.OMWDB)
    game.pass(20)
    equal(IsOpen(interface), false)
    game.names.party1 = nil
    interface = suite.useInterface()
    suite.login(_G.OMWDB)
    game.pass(4)
    game.names.party1 = { "Aldric", "Vey" }
    game.fire("UNIT_NAME_UPDATE", "party1")
    equal(IsOpen(interface), false)
end)

test("the group that ended while the player was out does not count for the next one", function()
    StartGroup(2)
    local interface = StartGroup(0, _G.OMWDB)
    game.pass(20)
    equal(IsOpen(interface), false)
    ChangeGroup(1)
    equal(IsOpen(interface), true)
end)

test("opened by hand for a group that ended while the player was out, it does not wait for the next one", function()
    local interface = StartGroup(1, nil, true)
    interface.type("")
    interface = StartGroup(0, _G.OMWDB, true)
    game.pass(20)
    ChangeGroup(1)
    equal(IsOpen(interface), false)
end)

test("it closes when the player goes into the dungeon, and coming out does not open it", function()
    local interface = StartGroup(1)
    Load(DEADMINES_MAP)
    equal(IsOpen(interface), false)
    interface.type("")
    equal(IsOpen(interface), true, "by hand it opens there too")
    game.fire("PLAYER_ENTERING_WORLD", false, true)
    equal(IsOpen(interface), true, "after a /reload")
    interface.type("")
    ChangeGroup(2)
    equal(IsOpen(interface), false, "who joins now does not open it inside")
    Load(nil)
    equal(IsOpen(interface), false)
end)

test("another dungeon than the one of the group does not close it", function()
    local interface = StartGroup(1)
    Load(STOCKADES_MAP)
    equal(IsOpen(interface), true)
end)

test("learning the door on the way in does not open it again", function()
    local interface = StartGroup(1)
    game.zones.player = WESTFALL
    for step = 1, 5 do
        game.positions.player = { step, 0, 0, 0 }
        game.pass(1)
    end
    Load(DEADMINES_MAP)
    equal(#_G.OMWDB.entrances[DEADMINES_MAP], 1)
    equal(IsOpen(interface), false)
    Load(nil)
    equal(IsOpen(interface), false)
end)

--- Fills the group, and takes everybody to the door, out of whatever kept them. Returns a function that lets
--- the time pass, and tells if the panel is still open.
local function Gather()
    local interface = StartJourney()
    game.dead.party2 = nil
    game.party, game.names.party4 = 4, { "Ysel", "Dorn" }
    game.fire("GROUP_ROSTER_UPDATE")
    for _, unit in ipairs({ "party1", "party2", "party3", "party4" }) do
        game.positions[unit] = HERE
    end
    return interface, function(seconds)
        game.pass(seconds)
        return IsOpen(interface)
    end
end

test("it closes when everybody has been at the door for a while, and by hand it opens again", function()
    local interface, WaitAndLook = Gather()
    equal(WaitAndLook(30), true, "time to read that they are all there")
    equal(WaitAndLook(16), false)
    interface.type("")
    equal(WaitAndLook(60), true, "it closes only once")
end)

test("it does not close when everybody arrives if the player does not want it", function()
    local interface, WaitAndLook = Gather()
    interface.setOption("Close it when the five of you are there", false)
    equal(WaitAndLook(90), true)
end)

test("with the finder open it does not close when everybody arrives, and goes away with the finder", function()
    local interface, WaitAndLook = Gather()
    interface.openFinder()
    equal(WaitAndLook(60), true)
    _G.LFGParentFrame:Hide()
    equal(WaitAndLook(1), false)
end)

test("it does not close while there is a place left in the group", function()
    local _, WaitAndLook = Gather()
    game.party, game.names.party4 = 3, nil
    game.fire("GROUP_ROSTER_UPDATE")
    equal(WaitAndLook(90), true)
end)

test("pinned it does not close when everybody arrives, and without the pin it does", function()
    local interface, WaitAndLook = Gather()
    interface.clickPin()
    equal(WaitAndLook(90), true)
    interface.clickPin()
    equal(WaitAndLook(20), true, "time to read it")
    equal(WaitAndLook(16), false)
end)

test("pinned it stays when the player goes in, when the group ends and after logging in again", function()
    local interface = StartGroup(1)
    interface.clickPin()
    Load(DEADMINES_MAP)
    equal({ #interface.read() > 0, interface.isPinned() }, { true, true })
    ChangeGroup(0)
    equal({ #interface.read() > 0, interface.isPinned() }, { true, true })
    interface = suite.useInterface()
    suite.login(_G.OMWDB)
    equal({ #interface.read() > 0, interface.isPinned() }, { true, true }, "alone")
end)

test("without the pin again and alone, it stays until it is closed", function()
    local interface = StartGroup(1)
    interface.clickPin()
    ChangeGroup(0)
    interface.clickPin()
    equal({ #interface.read() > 0, interface.isPinned() }, { true, false })
    interface.click()
    equal(interface.read(), {})
end)

test("it closes too when some of them are inside already", function()
    local _, WaitAndLook = Gather()
    game.pass(12)
    game.positions.party3 = nil
    equal(WaitAndLook(50), false)
end)

test("it does not close while somebody is missing, and waits again for who goes away", function()
    local _, WaitAndLook = Gather()
    game.positions.party1 = AWAY
    equal(WaitAndLook(60), true)
    game.positions.party1 = HERE
    game.pass(20)
    game.positions.party1 = AWAY
    game.pass(20)
    game.positions.party1 = HERE
    equal(WaitAndLook(30), true)
    equal(WaitAndLook(16), false)
end)

test("while the player sees nobody it does not close", function()
    local _, WaitAndLook = Gather()
    game.pass(12)
    game.positions.player = nil
    equal(WaitAndLook(60), true)
end)

local NARROW, WIDE = 264, 392

--- What is on the screen of the gear at the right of the lines.
local function ReadGear(interface)
    local found = {}
    for _, text in ipairs(interface.read()) do
        found[#found + 1] = text:match("^Gear .*")
    end
    return found
end

test("the panel gets wide little by little, with the gear of each one, and narrow again", function()
    local interface = Start(1)
    interface.type("")
    game.fire("CHAT_MSG_ADDON", "OMWParty", "1 GEAR 45 0", "PARTY", "Aldric Vey", "", 0, 0, "", 0)
    game.pass(2)
    equal({ interface.getWidth(), ReadGear(interface) }, { NARROW, {} })
    interface.clickSize()
    interface.draw(0.1)
    local width = interface.getWidth()
    equal({ width > NARROW, width < WIDE, ReadGear(interface) }, { true, true, {} })
    interface.draw(0.3)
    equal({ interface.getWidth(), ReadGear(interface) }, { WIDE, { "Gear 45%" } })
    equal(interface.getColor("Gear 45%"), { 1, 0.7, 0.28 }, "it is worn")
    interface.clickSize()
    interface.draw(0.4)
    equal({ interface.getWidth(), ReadGear(interface) }, { NARROW, {} })
end)

test("turned back halfway, the panel does not jump", function()
    local interface = Start(1)
    interface.type("")
    interface.clickSize()
    interface.draw(0.15)
    local width = interface.getWidth()
    interface.clickSize()
    interface.draw(1 / 60)
    local change = width - interface.getWidth()
    equal({ change > 0, change < 20 }, { true, true })
    interface.draw(0.4)
    equal(interface.getWidth(), NARROW)
end)

test("it grows to the right from where it is, and is as wide after a /reload", function()
    local interface = Start(1)
    interface.type("")
    interface.clickSize()
    interface.draw(0.4)
    local point, _, relativePoint, x, y = unpack(interface.getPlace(), 1, 5)
    equal({ point, relativePoint, x, y }, { "TOPLEFT", "BOTTOMLEFT", 555, 310 })
    interface = Start(1, _G.OMWDB)
    equal(interface.getWidth(), WIDE)
    interface.clickSize()
    interface.draw(0.4)
    equal(interface.getWidth(), NARROW, "the button is the one of a wide panel")
end)

test("under the tab of the finder it gets wide and stays there", function()
    local interface = Start(1)
    interface.openFinder()
    interface.clickSize()
    interface.draw(0.4)
    local point, tab = unpack(interface.getPlace(), 1, 2)
    equal({ point, tab == interface.finderTab, interface.getWidth() }, { "TOPLEFT", true, WIDE })
end)

test("the buttons of the title are as big as the game draws its own", function()
    local interface = Start(1)
    interface.type("")
    local function Measure(unitsPerPixel)
        interface.unitsPerPixel = unitsPerPixel
        game.fire("UI_SCALE_CHANGED")
        local sizes, rise = interface.measureTitleButtons()
        for i, size in ipairs(sizes) do
            sizes[i] = math.floor(size + 0.5)
        end
        return { sizes, math.floor(rise + 0.5) }
    end
    equal(Measure(1), { { 28, 28, 28 }, 3 })
    equal(Measure(1 / 1.2), { { 33, 33, 33 }, 3 }, "33.6 pixels, and 3.6 over the window")
    equal(Measure(1 / 1.8), { { 50, 50, 50 }, 5 }, "50.4 and 5.4")
end)

test("alone it shows the player and how long they need, without a count", function()
    game.positions.player, game.zones.player = HERE, WESTFALL
    local interface = StartGroup(0)
    equal(IsOpen(interface), false, "it does not open by itself for the player alone")
    interface.type("")
    local texts = table.concat(interface.read(), " / ")
    equal({ texts:find("You / ", 1, true) ~= nil, texts:find("of 1 arrived", 1, true) }, { true })
end)
