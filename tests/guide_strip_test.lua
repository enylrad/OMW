local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

--[[
    A made-up world on a line, in yards: a flight from the city, where the player is 700 yards to the east of the
    flight master, to the plain, and a dock there. The door is on an isle, 700 yards beyond the other dock.
]]
local CITY, PLAIN, ISLE = 1453, 1, 2
local KINGDOMS, KALIMDOR = 0, 1
local DUNGEON = 9001
local CITY_NODE, PLAIN_NODE = 10, 30

local WORLD = {
    places = {
        { north = 0, west = 0, lands = { CITY }, stop = "FLIGHT", taxiNode = CITY_NODE },
        { north = 7000, west = 0, lands = { PLAIN }, stop = "FLIGHT", taxiNode = PLAIN_NODE },
        { north = 7900, west = 0, lands = { PLAIN }, stop = "BOAT" },
        { north = 30000, west = 0, lands = { ISLE }, stop = "BOAT" },
    },
    links = {
        { from = 1, to = 2, seconds = 240, kind = "FLIGHT" },
        { from = 3, to = 4, seconds = 100, wait = 300, kind = "RIDE" },
    },
    zones = {
        [CITY] = { north = 1000, south = -9500, west = 1000, east = -1000, continent = KINGDOMS },
        [PLAIN] = { north = 8000, south = 6000, west = 2000, east = -2000, continent = KINGDOMS, level = 14 },
        [ISLE] = { north = 31000, south = 29500, west = 2000, east = -2000, continent = KALIMDOR },
    },
}
local FLIGHT_MASTERS = {
    [CITY] = { { nodeID = CITY_NODE, name = "Highgate, The City" } },
    [PLAIN] = { { nodeID = PLAIN_NODE, name = "Fairfield, The Plain" } },
}

local function Place(zone, north, west)
    game.zones.player = zone
    game.positions.player = { north, west or 0, 0, zone == ISLE and KALIMDOR or KINGDOMS }
    game.pass(2)
end

--- Logs in with one more in the group and the panel open, and chooses the dungeon of the isle. The player looks north.
--- @param radius number|nil how roughly the door is known
--- @param saved table|nil what was saved before
local function Start(radius, saved)
    game.activities[DUNGEON] = {
        fullName = "The Sunken Halls",
        categoryID = 2,
        minLevelSuggestion = 15,
        maxLevelSuggestion = 25,
    }
    game.names.player, game.names.party1 = { "Tarn", "Hollow" }, { "Aldric", "Vey" }
    game.levels.player, game.classes.player = 20, "WARRIOR"
    game.zoneNames = { [CITY] = "The City", [PLAIN] = "The Plain", [ISLE] = "The Isle" }
    game.flightMasters, game.party, game.facing = FLIGHT_MASTERS, 1, 0
    local interface = suite.useInterface()
    local ns = suite.login(saved)
    local door = { north = 30700, west = 0, continent = KALIMDOR, land = ISLE, radius = radius or 40 }
    ns.World:SetData({
        places = WORLD.places,
        links = WORLD.links,
        zones = WORLD.zones,
        doors = { [DUNGEON] = { door } },
    })
    ns.Destination:Choose(DUNGEON)
    Place(CITY, 0, -700)
    return interface
end

local function Says(interface, text)
    for _, line in ipairs(interface.read()) do
        if line == text then
            return true
        end
    end
    return false
end

--- Checks both lines of the strip, and that nothing of the arrow is there.
local function CheckIcon(interface, title, place)
    equal({ Says(interface, title), Says(interface, place) }, { true, true }, table.concat(interface.read(), " / "))
    equal(interface.getArrow(), nil)
end

test("the panel tells the next step, how far it is and to which side", function()
    local interface = Start()
    equal({ Says(interface, "Flight master"), Says(interface, "700 yd · Highgate") }, { true, true })
    equal({ interface.getArrow() }, { "left", false }, "it is to the west, and the player looks north")
end)

test("the arrow turns with the player, and is green when they look the right way", function()
    local interface = Start()
    game.facing = math.pi / 2
    interface.draw(1)
    equal({ interface.getArrow() }, { "up", true })
    game.facing = math.pi
    interface.draw(1)
    equal({ interface.getArrow() }, { "right", false })
    game.facing = 3 * math.pi / 2
    interface.draw(1)
    equal({ interface.getArrow() }, { "down", false })
end)

test("the arrow takes the short side to turn, and does not jump", function()
    local interface = Start()
    game.facing = math.pi / 2 - 3
    interface.draw(2)
    equal(interface.getArrow(), "down", "the way is behind, a little to the left")
    game.facing = math.pi / 2 + 3
    interface.draw(0.1)
    equal(interface.getArrow(), "down", "a little to the right: through behind, and not through the front")
    game.facing = math.pi / 2
    interface.draw(0.05)
    equal(interface.getArrow(), "right", "it is still on its way, by the right")
    interface.draw(1)
    equal(interface.getArrow(), "up")
end)

test("the distance follows the player without waiting for the next look", function()
    local interface = Start()
    game.positions.player = { 0, -123, 0, KINGDOMS }
    interface.draw(0.05)
    equal(Says(interface, "120 yd · Highgate"), true)
    game.positions.player = { 0, -43, 0, KINGDOMS }
    interface.draw(0.05)
    equal(Says(interface, "45 yd · Highgate"), true, "from near, in steps of five")
end)

test("beside what carries them there is an icon, and what to do", function()
    local interface = Start()
    Place(CITY, 0, 0)
    CheckIcon(interface, "Flight to Fairfield", "Take it here")
    Place(PLAIN, 7010)
    equal(Says(interface, "The dock"), true)
    equal(Says(interface, "890 yd · The Plain"), true)
    Place(PLAIN, 7900)
    CheckIcon(interface, "Boat to The Isle", "Wait here")
    Place(ISLE, 30000)
    equal({ Says(interface, "The entrance"), Says(interface, "700 yd · The Sunken Halls") }, { true, true })
    Place(ISLE, 30690)
    CheckIcon(interface, "You have arrived", "At the door")
end)

test("in the air it tells what comes next", function()
    local interface = Start()
    Place(CITY, 0, 0)
    game.flights = { { nodeID = CITY_NODE, name = "Highgate", slotIndex = 1, state = 0 } }
    game.flights[2] = { nodeID = PLAIN_NODE, name = "Fairfield", slotIndex = 2, state = 1 }
    game.fire("TAXIMAP_OPENED")
    _G.TakeTaxiNode(2)
    game.taxi.player = true
    game.pass(1)
    Place(CITY, 900)
    CheckIcon(interface, "Flight to Fairfield", "Then: The dock")
end)

test("near a door that is only known roughly it only says that it is close", function()
    local interface = Start(0)
    Place(ISLE, 30600)
    CheckIcon(interface, "The entrance is close", "The Sunken Halls")
    Place(ISLE, 30400)
    equal({ Says(interface, "The entrance"), Says(interface, "300 yd · The Sunken Halls") }, { true, true })
end)

test("a click tells the whole way, with what is done, and another one hides it", function()
    local interface = Start()
    Place(CITY, 0, 0)
    interface.clickOn("Take it here")
    local done = "|A:common-dropdown-icon-checkmark-yellow:12:12|a "
    equal(interface.readHelp(), {
        "The way",
        done .. "Flight master | ",
        "2. Flight to Fairfield | ~4 min",
        "3. The dock | ~2 min",
        "4. Boat to The Isle | ~4 min",
        "5. The entrance | ~2 min",
    })
    Place(PLAIN, 7010)
    equal(interface.readHelp()[3], done .. "Flight to Fairfield | ", "it goes on while it is there")
    interface.clickOn("The dock")
    equal(interface.readHelp(), {})
end)

test("without a way to tell there is no strip", function()
    local interface = Start()
    game.positions.player = nil
    game.pass(6)
    equal({ Says(interface, "Flight master"), interface.getArrow() }, { false })
end)

test("where the game does not say where the player looks there is no arrow, and the distance stays", function()
    local interface = Start()
    game.facing = nil
    interface.draw(0.05)
    CheckIcon(interface, "Flight master", "700 yd · Highgate")
end)

test("the panel can be dragged from the strip", function()
    local interface = Start()
    interface.dragFrom("Flight master", "TOPLEFT", _G.UIParent, "TOPLEFT", 40, -60)
    local point, _, relativePoint, x, y = unpack(interface.getPlace(), 1, 5)
    equal({ point, relativePoint, x, y }, { "TOPLEFT", "TOPLEFT", 40, -60 })
end)

test("its button lets the arrow loose, bigger, and it stays without the panel", function()
    local interface = Start()
    interface.clickArrowButton()
    interface.draw(1)
    equal({ Says(interface, "Flight master"), Says(interface, "700 yd · Highgate") }, { true, true })
    equal({ interface.measureArrow() }, { 64, "Arrow", 0 })
    equal(interface.getArrow(), "left")
    interface.type("") -- closes the panel
    equal(interface.read(), { "Flight master", "700 yd · Highgate", "12-20 min to go" })
    game.positions.player = { 0, -123, 0, KINGDOMS }
    interface.draw(0.05)
    equal(Says(interface, "120 yd · Highgate"), true)
end)

--- Brings the loose arrow back, with its menu.
local function PutBack(interface)
    interface.rightClickArrow()
    interface.clickMenu("Put the arrow back in the panel")
end

test("it flies from the panel to its place, and back", function()
    local interface = Start()
    local function CheckFlight(first, last)
        local size, _, distance = interface.measureArrow()
        equal({ size, distance > 50 }, { first, true }, "it begins where it was, and as big")
        interface.draw(0.1)
        size, _, distance = interface.measureArrow()
        equal({ size > 42 and size < 64, distance > 0 }, { true, true }, "it is on its way")
        interface.draw(0.2)
        size, _, distance = interface.measureArrow()
        equal({ size, distance }, { last, 0 })
    end
    interface.clickArrowButton()
    CheckFlight(42, 64)
    PutBack(interface)
    CheckFlight(64, 42)
end)

test("putting it back opens the panel", function()
    local interface = Start()
    interface.clickArrowButton()
    interface.type("")
    PutBack(interface)
    equal({ Says(interface, "The Sunken Halls"), Says(interface, "Flight master") }, { true, true })
end)

test("loose, it tells how long the player needs, and at the door it does not", function()
    local interface = Start()
    interface.clickArrowButton()
    equal(Says(interface, "12-20 min to go"), true)
    interface.type("")
    Place(ISLE, 30690)
    equal(interface.read(), { "You have arrived", "At the door" })
end)

test("only in the panel, which is under it, the arrow has a shadow", function()
    local interface = Start()
    equal(interface.hasArrowShadow(), true)
    interface.clickArrowButton()
    equal(interface.hasArrowShadow(), false)
    PutBack(interface)
    equal(interface.hasArrowShadow(), true)
end)

test("the button that lets it loose says how to bring it back", function()
    local interface = Start()
    interface.pointAtArrowButton()
    equal(interface.readHelp(), {
        "Let the arrow loose",
        "Loose, right-click it to change its size or put it back.",
    })
end)

test("the right button leaves it still, or puts it back", function()
    local interface = Start()
    interface.clickArrowButton()
    interface.dragFrom("Flight master", "TOP", _G.UIParent, "TOP", 40, -60)
    interface.rightClickArrow()
    equal(interface.readMenu(), { "Size: 100%", "Keep it still here", "Put the arrow back in the panel" })
    interface.clickMenu("Keep it still here")
    equal(interface.readMenu()[2], "* Keep it still here")
    interface.dragFrom("Flight master", "TOP", _G.UIParent, "TOP", 900, -900)
    equal({ _G.OMWDB.arrow.centerX, _G.OMWDB.arrow.centerY, _G.OMWDB.arrow.isLocked }, { 40, -60, true })
    interface.clickMenu("Keep it still here")
    interface.dragFrom("Flight master", "TOP", _G.UIParent, "TOP", 50, -70)
    equal({ _G.OMWDB.arrow.centerX, _G.OMWDB.arrow.centerY }, { 50, -70 })
    interface.clickMenu("Put the arrow back in the panel")
    interface.draw(1)
    equal({ interface.measureArrow() }, { 42, "Arrow", 0 })
end)

test("a click on it tells the whole way", function()
    local interface = Start()
    interface.clickArrowButton()
    interface.clickOn("Flight master")
    equal(interface.readHelp()[1], "The way")
end)

test("after a /reload it is loose where it was", function()
    local place = { isLoose = true, isLocked = true, centerX = 40, centerY = -60 }
    local interface = Start(nil, { schema = 1, arrow = place })
    interface.type("")
    equal(interface.read(), { "Flight master", "700 yd · Highgate", "12-20 min to go" })
    interface.rightClickArrow()
    equal(interface.readMenu()[2], "* Keep it still here")
end)

test("the slider of its menu changes its size at once, and it stays where it was", function()
    local interface = Start()
    interface.clickArrowButton()
    interface.draw(1)
    interface.rightClickArrow()
    interface.dragMenuSlider(50)
    equal(interface.readMenu()[1], "Size: 50%")
    equal({ interface.measureArrow() }, { 32, "Arrow", 0 })
    interface.dragMenuSlider(200)
    equal({ interface.measureArrow() }, { 128, "ArrowBig", 0 })
    equal({ _G.OMWDB.options.arrowSize, _G.OMWDB.arrow.centerX, _G.OMWDB.arrow.centerY }, { 200, 0, 180 })
end)

test("the options change its size, and take it away also from the panel", function()
    local interface = Start()
    interface.clickArrowButton()
    interface.setOption("Size out of the panel", 150)
    interface.draw(1)
    equal({ interface.measureArrow() }, { 96, "ArrowBig", 0 })
    interface.setOption("Show the way to the destination, with its arrow", false)
    equal(Says(interface, "Flight master"), false)
    interface.setOption("Show the way to the destination, with its arrow", true)
    PutBack(interface)
    interface.setOption("Show the way to the destination, with its arrow", false)
    equal(Says(interface, "Flight master"), false)
end)

test("loose, it goes away without a way to tell", function()
    local interface = Start()
    interface.clickArrowButton()
    game.positions.player = nil
    game.pass(6)
    equal(Says(interface, "Flight master"), false)
end)

test("loose, it goes away when the group ends", function()
    local interface = Start()
    interface.clickArrowButton()
    game.party = 0
    game.fire("GROUP_ROSTER_UPDATE")
    equal(Says(interface, "Flight master"), false)
end)
