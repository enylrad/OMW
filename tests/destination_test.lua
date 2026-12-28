local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local DEADMINES, STOCKADES, DALARAN, ONYXIA = 799, 802, 1978, 1
local WESTFALL, ELWYNN = 1436, 1429
local KINGDOMS = 0
local DUNGEONS, RAIDS = 2, 114

local AT_DEADMINES = { -11208, 1681, 0, KINGDOMS }
local GOLDSHIRE = { -9465, 65, 0, KINGDOMS }

--- The addon in a group of two: the player is in Goldshire, and the other one at the door of the Deadmines.
local function Start(options)
    options = options or {}
    game.activities = {
        [DEADMINES] = { fullName = "Deadmines", categoryID = DUNGEONS },
        [STOCKADES] = { fullName = "Stormwind Stockades", categoryID = DUNGEONS },
        [DALARAN] = { fullName = "Dalaran", categoryID = DUNGEONS },
        [ONYXIA] = { fullName = "Onyxia's Lair", categoryID = RAIDS },
    }
    game.names.player, game.names.party1 = { "Tarn", "Hollow" }, { "Aldric", "Vey" }
    game.positions.player, game.zones.player = GOLDSHIRE, ELWYNN
    game.positions.party1, game.zones.party1 = AT_DEADMINES, WESTFALL
    game.levels.party1, game.classes.party1 = 20, "WARRIOR"
    game.party = options.party or 1
    game.listing = options.listing
    return suite.login(options.saved)
end

local function List(...)
    game.listing = select("#", ...) > 0 and { ... } or nil
    game.fire("LFG_LIST_ACTIVE_ENTRY_UPDATE", nil)
end

local function SetGroup(others)
    game.party = others
    game.fire("GROUP_ROSTER_UPDATE")
end

local function GetState(ns)
    return ns.Status:Get(ns.Roster.members[2])
end

test("a listing with one dungeon says where the group goes", function()
    local ns = Start()
    equal(ns.Destination.name, nil)
    List(DEADMINES)
    game.pass(20)
    equal(ns.Destination.name, "Deadmines")
    equal(GetState(ns), "AT_DOOR")
    equal({ ns.Estimate:Get(ns.Roster.members[2]) }, { 0, 1 })
end)

test("it is read too when the addon starts with the listing made", function()
    equal(Start({ listing = { DEADMINES } }).Destination.name, "Deadmines")
end)

test("the destination stays when the group is full and the listing goes away", function()
    local ns = Start({ listing = { DEADMINES } })
    List()
    equal(ns.Destination.name, "Deadmines")
    equal(suite.login(_G.OMWDB).Destination.name, "Deadmines", "after a /reload")
end)

test("it ends with the group, and not before", function()
    local ns = Start({ listing = { DEADMINES }, party = 2 })
    List()
    SetGroup(1)
    equal(ns.Destination.name, "Deadmines")
    SetGroup(0)
    equal(ns.Destination.name, nil)
    equal(_G.OMWDB.destination, { activity = false })
end)

test("who is listed again without a group keeps it", function()
    local ns = Start({ listing = { DEADMINES } })
    SetGroup(0)
    equal(ns.Destination.name, "Deadmines")
end)

test("the one that was saved is forgotten if there is no group after a while", function()
    local ns = Start({ party = 0, saved = { schema = 1, destination = { activity = DEADMINES } } })
    equal(ns.Destination.name, "Deadmines", "the group may come later")
    game.pass(10)
    equal(ns.Destination.name, nil)
end)

test("with several dungeons one has to be chosen", function()
    local ns = Start({ listing = { DEADMINES, ONYXIA, STOCKADES } })
    equal(ns.Destination.name, nil)
    equal(ns.Destination.choices, {
        { activity = DEADMINES, name = "Deadmines" },
        { activity = STOCKADES, name = "Stormwind Stockades" },
    })
    equal(ns.Destination:Choose(STOCKADES), "Stormwind Stockades")
    List(DEADMINES, STOCKADES)
    equal(ns.Destination.name, "Stormwind Stockades", "it is still in the listing")
    List(DEADMINES, DALARAN)
    equal(ns.Destination.name, nil, "it is not any more")
    List(DEADMINES)
    equal({ ns.Destination.name, #ns.Destination.choices }, { "Deadmines", 0 })
end)

test("a listing for something else is no destination", function()
    local ns = Start({ listing = { DEADMINES } })
    List(ONYXIA)
    equal(ns.Destination.name, nil)
    List(12345)
    equal(ns.Destination.name, nil, "an activity that the game does not know")
    equal(ns.Destination:Choose(ONYXIA), nil)
end)

test("the same listing again does not start the ranges anew", function()
    local ns = Start({ listing = { DEADMINES } })
    game.pass(2)
    List(DEADMINES)
    equal({ ns.Estimate:Get(ns.Roster.members[2]) }, { 0, 1 })
end)

test("without a known door the ranges are to the player, wherever they go", function()
    local ns = Start({ listing = { DALARAN } })
    local member = ns.Roster.members[2]
    equal({ ns.Destination.name, ns.Destination.isToPlayer }, { "Dalaran", true })
    game.pass(20)
    equal(GetState(ns), nil, "nobody is at a door that is not known")
    local soonest = ns.Estimate:Get(member)
    equal(soonest >= 3, true, "from the Deadmines to Goldshire: " .. soonest)
    game.positions.player, game.zones.player = { -11200, 1600, 0, KINGDOMS }, WESTFALL
    game.pass(2)
    equal({ ns.Estimate:Get(member) }, { 0, 1 }, "81 yards from the other one")
    List(DEADMINES)
    equal(ns.Destination.isToPlayer, false)
end)

test("while the player cannot be placed nothing changes, and afterwards it follows them again", function()
    local ns = Start({ listing = { DALARAN } })
    local member = ns.Roster.members[2]
    game.pass(20)
    local before = { ns.Estimate:Get(member) }
    game.positions.player = nil
    game.pass(20)
    equal({ ns.Estimate:Get(member) }, before)
    game.positions.player, game.zones.player = AT_DEADMINES, WESTFALL
    game.pass(2)
    equal({ ns.Estimate:Get(member) }, { 0, 1 })
end)
