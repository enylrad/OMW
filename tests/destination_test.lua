local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local DEADMINES, STOCKADES, DALARAN, ONYXIA = 799, 802, 9978, 1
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
    return suite.login(options.saved, options.character)
end

local function List(...)
    game.listing = select("#", ...) > 0 and { ... } or nil
    game.fire("LFG_LIST_ACTIVE_ENTRY_UPDATE", nil)
end

local function SetGroup(others)
    game.party = others
    game.fire("GROUP_ROSTER_UPDATE")
end

--- Hears what the addon of another one says that they chose.
local function Hear(text, sender)
    game.fire("CHAT_MSG_ADDON", "OMWParty", text, "PARTY", sender or "Aldric Vey", "", 0, 0, "", 0)
end

local function SetLeader(unit)
    game.leader = unit
    game.fire("PARTY_LEADER_CHANGED")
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

test("who waits at the stone of the dungeon has arrived, and at the one of another they have not", function()
    local ns = Start()
    game.positions.party1 = { -11087, 1559, 0, KINGDOMS }
    game.pass(30)
    ns.Destination:Choose(DEADMINES)
    equal(GetState(ns), "AT_STONE", "172 yards from the door")
    ns.Destination:Choose(STOCKADES)
    equal(GetState(ns) ~= "AT_STONE", true)
end)

test("with another dungeon everybody is looked at again at once", function()
    local ns = Start()
    game.pass(30)
    equal(GetState(ns), "STOPPED")
    ns.Destination:Choose(DEADMINES)
    equal(GetState(ns), "AT_DOOR", "they were there already")
    equal({ ns.Estimate:Get(ns.Roster.members[2]) }, { 0, 1 })
    ns.Destination:Choose(STOCKADES)
    equal(GetState(ns), "STOPPED")
    equal((ns.Estimate:Get(ns.Roster.members[2])) > 0, true)
end)

test("who only passes by the door of the new dungeon is not at it", function()
    local ns = Start()
    local function Run(seconds)
        for _ = 1, seconds do
            local place = game.positions.party1
            game.positions.party1 = { place[1] + 7, place[2], place[3], place[4] }
            game.pass(1)
        end
    end
    game.positions.party1 = { AT_DEADMINES[1] - 140, AT_DEADMINES[2], 0, KINGDOMS }
    Run(20)
    ns.Destination:Choose(DEADMINES)
    equal(GetState(ns) ~= "AT_DOOR", true)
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
    equal(
        _G.OMWCharDB.destination,
        { listed = false, chosen = false, town = false, isPlayer = false, isOfGroup = false }
    )
end)

test("who is listed again without a group keeps it", function()
    local ns = Start({ listing = { DEADMINES } })
    SetGroup(0)
    equal(ns.Destination.name, "Deadmines")
end)

test("the one that was saved is forgotten if there is no group after a while", function()
    local ns = Start({ party = 0, character = { destination = { listed = DEADMINES } } })
    equal(ns.Destination.name, "Deadmines", "the group may come later")
    game.pass(10)
    equal(ns.Destination.name, nil)
end)

test("what the player chooses alone stays, also after logging in again", function()
    local ns = Start({ party = 0 })
    ns.Destination:Choose(STOCKADES)
    game.pass(20)
    ns = suite.login(_G.OMWDB)
    game.pass(20)
    equal({ ns.Destination.name, #ns.Roster.members }, { "Stormwind Stockades", 1 })
    ns.Destination:Choose(nil)
    equal({ ns.Destination.name, #ns.Roster.members }, { nil, 0 })
end)

test("another character does not go where this one chose, and this one still does", function()
    local ns = Start({ party = 0 })
    ns.Destination:Choose(STOCKADES)
    local mine = _G.OMWCharDB
    ns = suite.login(_G.OMWDB, {})
    equal({ ns.Destination.name, ns.Destination:GetChosen() }, {})
    ns.Destination:Choose(DEADMINES)
    equal(suite.login(_G.OMWDB, mine).Destination.name, "Stormwind Stockades")
end)

test("what the player chose alone is of the group that comes later, and ends with it", function()
    local ns = Start({ party = 0 })
    ns.Destination:Choose(STOCKADES)
    SetGroup(1)
    equal(ns.Destination.name, "Stormwind Stockades")
    SetGroup(0)
    equal(ns.Destination.name, nil)
end)

test("alone it is also the one that the player looks for in the finder", function()
    local ns = Start({ party = 0 })
    _G.LFGBrowseFrame = { ActivityDropdown = { selectedValues = { DEADMINES } } }
    game.pass(2)
    equal(ns.Destination.name, "Deadmines")
end)

local GOLDSHIRE_AREA, STORMWIND_AREA, BRILL_AREA, BOOTY_BAY_AREA = 87, 1519, 159, 35

--- The game knows the names of these towns, and no other one.
local function NameTowns()
    game.areas = {
        [GOLDSHIRE_AREA] = "Goldshire",
        [STORMWIND_AREA] = "Stormwind City",
        [BRILL_AREA] = "Brill",
        [BOOTY_BAY_AREA] = "Booty Bay",
    }
    game.zoneNames = { [ELWYNN] = "Elwynn Forest", [1434] = "Stranglethorn Vale", [1420] = "Tirisfal Glades" }
end

test("the cities and the towns are the ones of the faction of the player and the neutral ones, by name", function()
    NameTowns()
    local cities, towns = Start().Destination:GetTowns()
    equal(cities, { { area = STORMWIND_AREA, name = "Stormwind City" } })
    equal(towns, {
        { area = BOOTY_BAY_AREA, name = "Booty Bay", zone = "Stranglethorn Vale" },
        { area = GOLDSHIRE_AREA, name = "Goldshire", zone = "Elwynn Forest" },
    })
    game.factions.player = "Horde"
    cities, towns = Start().Destination:GetTowns()
    equal({ #cities, towns[1].name, towns[2].name, #towns }, { 0, "Booty Bay", "Brill", 2 })
end)

test("in a town who gets there has arrived, and the others have their time", function()
    NameTowns()
    local ns = Start()
    ns.Destination:ChooseTown(GOLDSHIRE_AREA)
    game.pass(30)
    equal({ ns.Destination.name, ns.Destination.isTown, ns.Destination.isToPlayer }, { "Goldshire", true, false })
    equal(ns.Status:Get(ns.Roster.members[1]), "AT_DOOR")
    equal({ GetState(ns), ns.Estimate:Get(ns.Roster.members[2]) ~= nil }, { "STOPPED", true })
    equal({ ns.Destination:GetActivity(), ns.Destination:IsReached() }, { nil, false })
end)

test("nobody goes into a town, so who cannot be seen is not inside", function()
    NameTowns()
    local ns = Start()
    game.positions.party1, game.zones.party1 = nil, nil
    ns.Destination:ChooseTown(GOLDSHIRE_AREA)
    game.pass(60)
    equal(GetState(ns), "NO_DATA")
    ns.Destination:Choose(DEADMINES)
    game.pass(60)
    equal(GetState(ns), "MAYBE_INSIDE")
end)

test("a town that is chosen stays after a /reload, and a dungeon or the finder takes its place", function()
    NameTowns()
    local ns = Start({ listing = { DEADMINES } })
    ns.Destination:ChooseTown(GOLDSHIRE_AREA)
    ns = suite.login(_G.OMWDB)
    equal({ ns.Destination.name, select(2, ns.Destination:GetChosen()) }, { "Goldshire", GOLDSHIRE_AREA })
    ns.Destination:Choose(STOCKADES)
    equal({ ns.Destination.name, ns.Destination.isTown }, { "Stormwind Stockades", false })
    ns.Destination:ChooseTown(GOLDSHIRE_AREA)
    ns.Destination:Choose(nil)
    equal({ ns.Destination.name, ns.Destination:GetChosen() }, { "Deadmines" })
end)

test("the player can make the others come to them, also after a /reload, until the group ends", function()
    local ns = Start({ listing = { DEADMINES } })
    equal({ ns.Destination.kind, ns.Destination:GetSource() }, { "DUNGEON", "FINDER" })
    ns.Destination:ChoosePlayer()
    ns = suite.login(_G.OMWDB)
    equal({ ns.Destination.kind, ns.Destination.name, ns.Destination.isToPlayer }, { "PLAYER", nil, true })
    equal(ns.Destination:GetSource(), "FINDER")
    SetGroup(0)
    equal({ ns.Destination.kind, ns.Destination.name }, { "DUNGEON", "Deadmines" })
end)

test("any other choice takes the place of the player", function()
    NameTowns()
    local ns = Start()
    ns.Destination:ChoosePlayer()
    ns.Destination:ChooseTown(STORMWIND_AREA)
    equal(ns.Destination.kind, "CITY")
    ns.Destination:ChoosePlayer()
    ns.Destination:Choose(DEADMINES)
    equal(ns.Destination.kind, "DUNGEON")
    ns.Destination:ChoosePlayer()
    ns.Destination:Choose(nil)
    equal({ ns.Destination.kind, ns.Destination:GetSource() }, { nil, nil })
end)

test("a town where a character of the other faction cannot go is no destination", function()
    NameTowns()
    Start({ party = 0 }).Destination:ChooseTown(GOLDSHIRE_AREA)
    game.factions.player = "Horde"
    equal(suite.login(_G.OMWDB).Destination.name, nil)
end)

test("with several dungeons there is none until the player chooses it", function()
    local ns = Start({ listing = { DEADMINES, ONYXIA, STOCKADES } })
    equal(ns.Destination.name, nil)
    equal(ns.Destination:Choose(STOCKADES), "Stormwind Stockades")
    equal(ns.Destination.name, "Stormwind Stockades")
    List(DEADMINES)
    equal({ ns.Destination.name, ns.Destination:GetChosen() }, { "Stormwind Stockades", STOCKADES })
    ns.Destination:Choose(nil)
    equal({ ns.Destination.name, ns.Destination:GetChosen() }, { "Deadmines", nil })
end)

test("without a listing the player can choose any dungeon, and take it back", function()
    local ns = Start()
    ns.Destination:Choose(STOCKADES)
    equal(suite.login(_G.OMWDB).Destination.name, "Stormwind Stockades", "after a /reload")
    ns = Start()
    ns.Destination:Choose(STOCKADES)
    ns.Destination:Choose(nil)
    equal(ns.Destination.name, nil)
end)

test("back from another one, it is the one of a listing that the game took away", function()
    local ns = Start({ listing = { DEADMINES } })
    ns.Destination:Choose(STOCKADES)
    List()
    ns.Destination:Choose(nil)
    equal(ns.Destination.name, "Deadmines")
end)

test("what the player chose ends with the group, though it is listed again", function()
    local ns = Start({ listing = { DEADMINES } })
    ns.Destination:Choose(STOCKADES)
    SetGroup(0)
    equal({ ns.Destination.name, ns.Destination:GetChosen() }, { "Deadmines", nil })
end)

--- The player marks these activities in the window of the finder, and the addon looks at it.
local function Search(...)
    _G.LFGBrowseFrame = { ActivityDropdown = { selectedValues = { ... } } }
    game.pass(2)
end

test("without a listing it is the one that the player looks for in the finder", function()
    local ns = Start()
    Search(STOCKADES)
    equal(ns.Destination.name, "Stormwind Stockades")
    Search(DEADMINES)
    equal(ns.Destination.name, "Deadmines")
    Search(DEADMINES, STOCKADES)
    equal(ns.Destination.name, nil, "two of them do not say which")
    Search(DEADMINES)
    Search()
    equal(ns.Destination.name, nil, "none")
    Search(DEADMINES)
    Search(ONYXIA)
    equal(ns.Destination.name, nil, "a raid")
    Search(DEADMINES)
    _G.LFGBrowseFrame = nil
    equal(suite.login(_G.OMWDB).Destination.name, nil, "after a /reload the finder has forgotten it too")
end)

test("what the player looked for before the group is there with the group, and with the next one", function()
    local ns = Start({ party = 0 })
    Search(DEADMINES)
    SetGroup(1)
    game.pass(2)
    equal(ns.Destination.name, "Deadmines")
    SetGroup(0)
    game.pass(2)
    SetGroup(1)
    game.pass(2)
    equal(ns.Destination.name, "Deadmines")
end)

test("the listing wins over what the player looks for, also when the group is full and it goes away", function()
    local ns = Start({ listing = { DEADMINES } })
    Search(STOCKADES)
    equal(ns.Destination.name, "Deadmines")
    List()
    game.pass(2)
    equal(ns.Destination.name, "Deadmines")
    Search(DALARAN)
    equal(ns.Destination.name, "Dalaran", "it is another one now")
end)

test("with several dungeons in the listing, what the player looks for says which", function()
    local ns = Start()
    Search(STOCKADES)
    List(DEADMINES, STOCKADES)
    game.pass(2)
    equal(ns.Destination.name, "Stormwind Stockades")
end)

test("what the player chose here wins over what they look for", function()
    local ns = Start()
    ns.Destination:Choose(DEADMINES)
    Search(STOCKADES)
    equal(ns.Destination.name, "Deadmines")
    ns.Destination:Choose(nil)
    equal(ns.Destination.name, "Stormwind Stockades")
end)

test("a dungeon has the name that the finder writes", function()
    local ns = Start()
    game.activities[DEADMINES].shortName, game.activities[STOCKADES].shortName = "Mines", ""
    equal(ns.Destination:Choose(DEADMINES), "Mines")
    equal(ns.Destination:Choose(STOCKADES), "Stormwind Stockades")
end)

test("the dungeons of the finder go from the lowest level to the highest", function()
    local ns = Start()
    local BASIN, KEEP, GROUP = 1983, 1986, 285
    game.activityGroups = { GROUP }
    for activity, levels in pairs({ [DEADMINES] = { 17, 26 }, [STOCKADES] = { 22, 32 }, [DALARAN] = { 17, 24 } }) do
        game.activities[activity].minLevelSuggestion, game.activities[activity].maxLevelSuggestion = unpack(levels)
        game.activities[activity].groupFinderActivityGroupID = GROUP
    end
    for activity, name in pairs({ [KEEP] = "Keep", [BASIN] = "Basin" }) do -- the same levels, and in no group
        local levels = { minLevelSuggestion = 60, maxLevelSuggestion = 60 }
        levels.fullName, levels.categoryID = name, DUNGEONS
        game.activities[activity] = levels
    end
    equal(ns.Destination:GetDungeons(), {
        { activity = DALARAN, name = "Dalaran", minLevel = 17, maxLevel = 24 },
        { activity = DEADMINES, name = "Deadmines", minLevel = 17, maxLevel = 26 },
        { activity = STOCKADES, name = "Stormwind Stockades", minLevel = 22, maxLevel = 32 },
        { activity = BASIN, name = "Basin", minLevel = 60, maxLevel = 60 },
        { activity = KEEP, name = "Keep", minLevel = 60, maxLevel = 60 },
    })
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
    game.pass(18)
    equal(GetState(ns), nil, "nobody is at a door that is not known")
    local soonest = ns.Estimate:Get(member)
    equal(soonest >= 3, true, "from the Deadmines to Goldshire: " .. soonest)
    game.positions.player, game.zones.player = { -11200, 1600, 0, KINGDOMS }, WESTFALL
    game.pass(2)
    equal({ ns.Estimate:Get(member) }, { 0, 1 }, "81 yards from the other one")
    List(DEADMINES)
    equal(ns.Destination.isToPlayer, false)
end)

test("without a dungeon the ranges are to the player from the start, and nobody has to come", function()
    local ns = Start()
    local member = ns.Roster.members[2]
    equal({ ns.Destination.name, ns.Destination.isToPlayer }, { nil, true })
    game.pass(2)
    equal(ns.Estimate:Get(member) >= 3, true)
    local north, west, height, continent = unpack(game.positions.party1)
    for second = 1, 120 do
        game.positions.party1 = { north + 7 * second, west, height, continent }
        game.pass(1)
    end
    equal(GetState(ns), "MOVING", "it says neither that they come nor that they do not")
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

--- What the debug log holds, without the moment of each entry, of the ones that start with one of these words.
local function ReadLog(...)
    local entries = {}
    for _, entry in ipairs(_G.OMWDB.debug.entries) do
        local text = entry:match("^%d+ (.*)")
        for _, word in ipairs({ ... }) do
            if text:match("^%u+") == word then
                entries[#entries + 1] = text
            end
        end
    end
    return entries
end

local LOG_ON = { schema = 1, debug = { isOn = true, entries = {} } }

test("the debug log keeps what is told of each one, once for each change", function()
    Start({ listing = { DEADMINES }, saved = LOG_ON })
    game.pass(20)
    local log = ReadLog("DESTINATION", "RANGE")
    equal(log[1], "DESTINATION ME 799 -")
    equal(#log, 3, "one range of the player, and one of the other")
    table.sort(log)
    equal(log[3], "RANGE P1 0 1 0 0 799 20 1 1436 10", "minutes, seconds, dungeon, level, class, zone and model")
    game.pass(60)
    equal(#ReadLog("RANGE"), 2, "nothing changed")
end)

test("what cannot be told any more is noted too", function()
    Start({ listing = { DEADMINES }, saved = LOG_ON })
    game.pass(20)
    game.positions.party1, game.zones.party1 = nil, nil
    game.pass(20)
    local log = ReadLog("RANGE")
    equal(log[#log], "RANGE P1 - - - - 799 20 1 - 10")
end)

test("the debug log keeps no range to the player, that nobody arrives to", function()
    local ns = Start({ saved = LOG_ON })
    game.pass(20)
    equal(ns.Estimate:Get(ns.Roster.members[2]) ~= nil, true, "it is told on the panel")
    equal(ReadLog("RANGE"), {})
end)

local function GetSaid(ns)
    return { ns.Destination.name, ns.Destination.isFromLeader, ns.Destination:GetSource() }
end

test("what the leader chose by hand wins over the finder, until they take it back", function()
    NameTowns()
    game.leader = "party1"
    local ns = Start({ listing = { DEADMINES } })
    equal(GetSaid(ns), { "Deadmines", false, "FINDER" })
    Hear("1 LEADS 1 802")
    equal(GetSaid(ns), { "Stormwind Stockades", true, "LEADER" })
    Hear("1 LEADS 2 87")
    equal(GetSaid(ns), { "Goldshire", true, "LEADER" })
    equal(ns.Destination.kind, "TOWN")
    Hear("1 LEADS 0 0")
    equal(GetSaid(ns), { "Deadmines", false, "FINDER" })
end)

test("who chose their own keeps it, and Automatic goes to the one of the leader", function()
    game.leader = "party1"
    local ns = Start()
    ns.Destination:Choose(DEADMINES)
    Hear("1 LEADS 1 802")
    equal(GetSaid(ns), { "Deadmines", false, "LEADER" })
    ns.Destination:ChoosePlayer()
    equal(ns.Destination.kind, "PLAYER")
    ns.Destination:Choose(nil)
    equal(GetSaid(ns), { "Stormwind Stockades", true, "LEADER" })
end)

test("only who leads the group now says where it goes", function()
    game.names.party2, game.leader = { "Mira", "Sol" }, "party1"
    local ns = Start({ party = 2 })
    Hear("1 LEADS 1 802", "Mira Sol")
    Hear("1 LEADS 1 802", "Ysel Dorn")
    equal(GetSaid(ns), { nil, false, nil })
    SetLeader("party2")
    equal(GetSaid(ns), { "Stormwind Stockades", true, "LEADER" })
    SetLeader("party1")
    equal(GetSaid(ns), { nil, false, nil })
end)

test("the leader is still who they were while the game hides it or they are offline", function()
    game.leader = "party1"
    local ns = Start()
    Hear("1 LEADS 1 802")
    SetLeader(game.SECRET)
    equal(GetSaid(ns), { "Stormwind Stockades", true, "LEADER" })
    ns:SendMessage(ns.MESSAGES.STATUS_CHANGED, ns.Roster.members[2], "OFFLINE", "STOPPED")
    equal(GetSaid(ns), { "Stormwind Stockades", true, "LEADER" })
end)

test("what the leader chose is over when they leave, or do not want to tell anything any more", function()
    game.leader = "party1"
    local ns = Start({ listing = { DEADMINES } })
    Hear("1 LEADS 1 802")
    Hear("1 BYE")
    equal(GetSaid(ns), { "Deadmines", false, "FINDER" })
    Hear("1 LEADS 1 802")
    SetGroup(0)
    equal(GetSaid(ns), { "Deadmines", false, "FINDER" })
    equal({ ns.Destination:GetChosen() }, {}, "it was never of the player")
end)

test("what the leader says that makes no sense changes nothing", function()
    NameTowns()
    game.leader = "party1"
    local ns = Start()
    Hear("1 LEADS 1 802")
    for _, text in ipairs({
        "1 LEADS",
        "1 LEADS 1",
        "1 LEADS 1 799 5",
        "1 LEADS 3 799",
        "1 LEADS 1 -799",
        "1 LEADS 1 7.5",
        "1 LEADS 1 799\n",
        "1 LEADS 1 100000",
        "1 LEADS 1 " .. ("9"):rep(60),
        "1 LEADS Deadmines",
        "2 LEADS 1 799",
    }) do
        Hear(text)
        equal(GetSaid(ns), { "Stormwind Stockades", true, "LEADER" }, text)
    end
end)

test("a place that the game does not have, or not for the player, is as if the leader had said nothing", function()
    NameTowns()
    game.leader = "party1"
    local ns = Start({ listing = { DEADMINES } })
    for _, text in ipairs({ "1 LEADS 1 1", "1 LEADS 1 77777", "1 LEADS 2 77777", "1 LEADS 2 " .. BRILL_AREA }) do
        Hear(text)
        equal(GetSaid(ns), { "Deadmines", false, "FINDER" }, text)
    end
end)

test("the same dungeon said by the leader does not start the ranges anew", function()
    game.leader = "party1"
    local ns = Start({ listing = { DEADMINES } })
    local changes = 0
    ns:RegisterMessage(ns.MESSAGES.DESTINATION_CHANGED, function()
        changes = changes + 1
    end)
    Hear("1 LEADS 1 799")
    equal({ GetSaid(ns), changes }, { { "Deadmines", true, "LEADER" }, 0 })
end)
