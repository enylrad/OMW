local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local DEADMINES, DALARAN, SCARLET = 799, 9978, 827
local DEADMINES_MAP, DALARAN_MAP, SCARLET_MAP = 36, 2959, 189
local WESTFALL, ALTERAC, TIRISFAL = 1436, 1416, 1420
local KINGDOMS = 0
local DUNGEONS = 2

local function Start(saved)
    game.activities = {
        [DEADMINES] = { fullName = "Deadmines", categoryID = DUNGEONS, mapID = DEADMINES_MAP },
        [DALARAN] = { fullName = "Dalaran", categoryID = DUNGEONS, mapID = DALARAN_MAP },
        [SCARLET] = { fullName = "Scarlet Monastery", categoryID = DUNGEONS, mapID = SCARLET_MAP },
    }
    return suite.login(saved)
end

--- The player walks north for a while, up to a place.
local function WalkTo(north, west, zone)
    game.zones.player = zone
    for yards = 21, 0, -7 do
        game.positions.player = { north - yards, west, 0, KINGDOMS }
        game.pass(1)
    end
end

--- A loading screen, to a dungeon or, without one, to a place outside.
local function Load(dungeon, position)
    game.fire("PLAYER_LEAVING_WORLD")
    game.positions.player, game.dungeon = position, dungeon
    game.pass(8)
    game.fire("PLAYER_ENTERING_WORLD", false, false)
end

local function GetPlaces(doors)
    local places = {}
    for i, door in ipairs(doors or {}) do
        places[i] = { door.north, door.west }
    end
    return places
end

test("walking into a dungeon teaches its door, also after a /reload", function()
    local ns = Start()
    equal(ns.Entrances:GetDoors(DALARAN, DALARAN_MAP), nil)
    WalkTo(300, 400, ALTERAC)
    Load(DALARAN_MAP)
    local door = { north = 300, west = 400, continent = KINGDOMS, land = ALTERAC, radius = 40, isMeasured = true }
    equal(ns.Entrances:GetDoors(DALARAN, DALARAN_MAP), { door })
    equal(suite.login(_G.OMWDB).Entrances:GetDoors(DALARAN, DALARAN_MAP), { door })
end)

test("the learned door takes the place of the one of the client", function()
    local ns = Start()
    WalkTo(-11210, 1670, WESTFALL)
    Load(DEADMINES_MAP)
    local doors = ns.Entrances:GetDoors(DEADMINES, DEADMINES_MAP)
    equal(GetPlaces(doors), { { -11210, 1670 } })
    equal(doors[1].isMeasured, true)
end)

test("a door far from the one of the client is another one", function()
    local ns = Start()
    WalkTo(-10800, 1670, WESTFALL)
    Load(DEADMINES_MAP)
    equal(GetPlaces(ns.Entrances:GetDoors(DEADMINES, DEADMINES_MAP)), { { -10800, 1670 }, { -11208, 1681 } })
end)

test("the learned door takes the place of a rough one, however far it is", function()
    local BLACKMAW, BLACKMAW_MAP, AZSHARA, KALIMDOR = 1979, 2974, 1447, 1
    local ns = Start()
    equal(#ns.Entrances:GetDoors(BLACKMAW, BLACKMAW_MAP), 1)
    game.zones.player = AZSHARA
    for yards = 21, 0, -7 do
        game.positions.player = { 4550 - yards, -5050, 0, KALIMDOR }
        game.pass(1)
    end
    Load(BLACKMAW_MAP)
    equal(GetPlaces(ns.Entrances:GetDoors(BLACKMAW, BLACKMAW_MAP)), { { 4550, -5050 } })
end)

test("where several wings share a courtyard, it is still all of it", function()
    local ns = Start()
    WalkTo(2870, -820, TIRISFAL)
    Load(SCARLET_MAP)
    local doors = ns.Entrances:GetDoors(SCARLET, SCARLET_MAP)
    equal({ #doors, doors[1].radius }, { 1, 80 })
end)

test("the same door again is not another one, and there is a limit", function()
    local ns = Start()
    for _, north in ipairs({ 0, 1000, 1010, 2000, 3000, 4000 }) do
        WalkTo(north, 0, ALTERAC)
        Load(DALARAN_MAP)
        Load(nil, { north, 0, 0, KINGDOMS })
    end
    equal(
        GetPlaces(ns.Entrances:GetDoors(DALARAN, DALARAN_MAP)),
        { { 1010, 0 }, { 2000, 0 }, { 3000, 0 }, { 4000, 0 } }
    )
end)

test("an old place of the player, which the game can tell as they go in, is not the door", function()
    local TELDRASSIL, LANDING = 1438, { 8643, 841, 0, 1 }
    local ns = Start()
    WalkTo(300, 400, ALTERAC)
    game.positions.player, game.zones.player = LANDING, TELDRASSIL
    Load(DALARAN_MAP)
    local door = { north = 300, west = 400, continent = KINGDOMS, land = ALTERAC, radius = 40, isMeasured = true }
    equal(ns.Entrances:GetDoors(DALARAN, DALARAN_MAP), { door })
end)

test("who appears somewhere else and goes in at once did not walk there, and teaches nothing", function()
    local ns = Start()
    WalkTo(300, 400, ALTERAC)
    game.positions.player = { 900, 400, 0, KINGDOMS }
    game.pass(1)
    Load(DALARAN_MAP)
    equal(ns.Entrances:GetDoors(DALARAN, DALARAN_MAP), nil)
end)

test("who stands still is summoned, and teaches nothing", function()
    local ns = Start()
    WalkTo(300, 400, ALTERAC)
    game.pass(10)
    Load(DALARAN_MAP)
    equal(ns.Entrances:GetDoors(DALARAN, DALARAN_MAP), nil)
end)

test("a loading screen to anywhere else teaches nothing, nor does the one after it", function()
    local ns = Start()
    WalkTo(300, 400, ALTERAC)
    Load(nil, { 5000, 0, 0, 1 })
    Load(DALARAN_MAP)
    equal(_G.OMWDB.entrances, {})
    equal(ns.Entrances:GetDoors(DALARAN, DALARAN_MAP), nil)
end)

test("who logs in inside of a dungeon teaches nothing", function()
    game.dungeon = DALARAN_MAP
    local ns = Start()
    game.fire("PLAYER_ENTERING_WORLD", true, false)
    equal(ns.Entrances:GetDoors(DALARAN, DALARAN_MAP), nil)
end)

test("the group that goes there has the door at once", function()
    game.names.player, game.names.party1 = { "Tarn", "Hollow" }, { "Aldric", "Vey" }
    game.party, game.listing = 1, { DALARAN }
    game.positions.party1, game.zones.party1 = { 310, 400, 0, KINGDOMS }, ALTERAC
    local ns = Start()
    WalkTo(300, 400, ALTERAC)
    equal(ns.Destination.isToPlayer, true)
    Load(DALARAN_MAP)
    equal(ns.Destination.isToPlayer, false)
    Load(nil, { 300, 400, 0, KINGDOMS })
    game.pass(20)
    equal(ns.Status:Get(ns.Roster.members[2]), "AT_DOOR")
end)

test("looking at the player makes no garbage", function()
    Start()
    game.positions.player, game.zones.player = { 0, 0, 0, KINGDOMS }, ALTERAC
    game.pass(5)
    collectgarbage("collect")
    collectgarbage("stop")
    game.pass(5)
    local before = collectgarbage("count")
    game.pass(1000)
    local grown = collectgarbage("count") - before
    collectgarbage("restart")
    equal(grown < 1, true, grown .. " KB")
end)

test("a door where the game only says the continent is of the zone that the player came by", function()
    local EASTERN_KINGDOMS = 1415
    local ns = Start()
    WalkTo(300, 400, ALTERAC)
    WalkTo(330, 400, EASTERN_KINGDOMS)
    Load(DALARAN_MAP)
    equal(ns.Entrances:GetDoors(DALARAN, DALARAN_MAP)[1].land, ALTERAC)
end)

test("the debug log keeps that the player went into a dungeon, and if it was the one of the group", function()
    game.names.player, game.names.party1, game.party = { "Tarn", "Hollow" }, { "Aldric", "Vey" }, 1
    local ns = Start({ schema = 1, debug = { isOn = true, entries = {} } })
    ns.Destination:Choose(DEADMINES)
    WalkTo(-11210, 1670, WESTFALL)
    Load(DEADMINES_MAP)
    local entries = _G.OMWDB.debug.entries
    equal(entries[#entries]:match(" (.*)"), "ENTERED ME 36 true")
    Load(nil, { -11210, 1670, 0, KINGDOMS })
    WalkTo(300, 400, ALTERAC)
    Load(DALARAN_MAP)
    equal(entries[#entries]:match(" (.*)"), "ENTERED ME 2959 false")
end)
