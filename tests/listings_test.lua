local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

--[[
    A made-up world, in yards. The door of the mine is in the plain, 300 from the pass to the hills. The keep is in
    the hills, just past the pass, and nobody knows the door of the crypt.

      PLAIN 7000 to 8000   pass 8000   HILLS 8000 to 9000        ISLE, in another continent, with a boat to the hills
]]
local PLAIN, HILLS, ISLE, LOST_ISLE = 1, 2, 3, 4
local MINE, KEEP, CRYPT, TOWN_GATE, SEWER_GATE = 11, 12, 13, 14, 15
local MINE_MAP, KEEP_MAP, CRYPT_MAP, CITY_MAP = 91, 92, 93, 94
local DUNGEONS = 2

local LISTING = 501 -- the number that the finder gives it

local function Door(land, north)
    return { { north = north, west = 0, continent = 0, land = land, radius = 40 } }
end

local WORLD = {
    places = {
        { north = 8000, west = 0, lands = { PLAIN, HILLS } },
        { north = 9000, west = 0, lands = { HILLS }, stop = "BOAT" },
        { north = 30000, west = 0, lands = { ISLE }, stop = "BOAT" },
    },
    links = { { from = 3, to = 2, seconds = 600, wait = 600, kind = "RIDE" } },
    zones = {
        [PLAIN] = { north = 8000, south = 7000, west = 500, east = -500, continent = 0 },
        [HILLS] = { north = 9000, south = 8000, west = 500, east = -500, continent = 0 },
        [ISLE] = { north = 30500, south = 29500, west = 500, east = -500, continent = 1 },
        [LOST_ISLE] = { north = 40500, south = 39500, west = 500, east = -500, continent = 1 },
    },
    doors = {
        [MINE] = Door(PLAIN, 7700),
        [KEEP] = Door(HILLS, 8100),
        [TOWN_GATE] = Door(HILLS, 8100),
        [SEWER_GATE] = Door(HILLS, 8100),
    },
}

local function Dungeon(name, map)
    return { fullName = name, categoryID = DUNGEONS, mapID = map, minLevelSuggestion = 1, maxLevelSuggestion = 60 }
end

--- The addon with the player in the plain, and one listing in the finder.
--- @param area any where its leader is, as the finder says it
--- @param activities number[]|nil what it is for: the mine if there are none
local function Start(area, activities)
    game.activities = {
        [MINE] = Dungeon("The Old Mine", MINE_MAP),
        [KEEP] = Dungeon("Grey Keep", KEEP_MAP),
        [CRYPT] = Dungeon("The Crypt", CRYPT_MAP),
        [TOWN_GATE] = Dungeon("City (Town Gate)", CITY_MAP),
        [SEWER_GATE] = Dungeon("City (Sewer Gate)", CITY_MAP),
    }
    game.dungeonNames = { [MINE_MAP] = "Old Mine", [CITY_MAP] = "The Buried City" }
    game.zoneNames = { [PLAIN] = "Golden Plain", [HILLS] = "Low Hills", [ISLE] = "Far Isle", [LOST_ISLE] = "Lost Isle" }
    game.names.player = { "Tarn", "Hollow" }
    game.positions.player, game.zones.player = { 8100, 0, 0, 0 }, HILLS
    game.results[LISTING] = {
        info = { activityIDs = activities or { MINE }, isDelisted = false, hasSelf = false, leaderName = "Mira Sol" },
        leader = { name = "Mira Sol", level = 20, classFilename = "WARRIOR", areaName = area },
    }
    local ns = suite.login()
    ns.World:SetData(WORLD)
    return ns
end

local function GetRange(ns)
    local place = ns.Listings:GetPlace(LISTING)
    return place and place.range
end

local AT_MINE_FROM_HILLS = { soonest = 0, latest = 5, nearness = "NEAR" } -- from 300 yards to 1300 on foot

test("the name of the zone of a leader says how far they are", function()
    local ns = Start("Low Hills")
    equal(ns.Listings:GetPlace(LISTING), { area = "Low Hills", range = AT_MINE_FROM_HILLS })
    equal(GetRange(Start("Golden Plain")), { soonest = 0, latest = 3, nearness = "SAME_ZONE" })
    equal(GetRange(Start("Far Isle")), { soonest = 10, latest = 30, nearness = "OTHER_CONTINENT" })
end)

test("of a place that has no map, or no way from it, there is only the name", function()
    equal(Start("Behind the Moon").Listings:GetPlace(LISTING), { area = "Behind the Moon" })
    equal(Start("Lost Isle").Listings:GetPlace(LISTING), { area = "Lost Isle" })
end)

test("who is in a dungeon is told apart, by the name of the finder or the one of the game", function()
    equal(Start("Old Mine").Listings:GetPlace(LISTING), { area = "Old Mine", inside = "ITS_DUNGEON" })
    equal(Start("Grey Keep").Listings:GetPlace(LISTING), { area = "Grey Keep", inside = "OTHER_DUNGEON" })
    equal(Start("Grey Keep", { MINE, KEEP }).Listings:GetPlace(LISTING).inside, "ITS_DUNGEON")
end)

test("a wing of a dungeon has the name of all of it", function()
    equal(Start("The Buried City", { SEWER_GATE }).Listings:GetPlace(LISTING).inside, "ITS_DUNGEON")
    equal(Start("The Buried City", { MINE }).Listings:GetPlace(LISTING).inside, "OTHER_DUNGEON")
end)

test("who is in one of the dungeons of their listing, and not in the one of the player, is in another one", function()
    local ns = Start("Grey Keep", { MINE, KEEP })
    ns.Destination:Choose(MINE)
    equal(ns.Listings:GetPlace(LISTING).inside, "OTHER_DUNGEON")
end)

test("the range goes to the dungeon of the listing, also when the player goes to another one", function()
    local ns = Start("Low Hills")
    ns.Destination:Choose(KEEP)
    equal(GetRange(ns), AT_MINE_FROM_HILLS)
end)

test("of a listing for several dungeons, it goes to the one of the player", function()
    local ns = Start("Low Hills", { MINE, KEEP })
    equal(GetRange(ns), nil)
    ns.Destination:Choose(KEEP)
    equal(GetRange(ns), { soonest = 0, latest = 5, nearness = "SAME_ZONE" })
    ns.Destination:Choose(CRYPT)
    equal(GetRange(ns), nil, "it is not for that one")
end)

test("a listing for several dungeons has a range only if they are parts of the same one", function()
    equal(GetRange(Start("Low Hills", { MINE, KEEP })), nil)
    equal(GetRange(Start("Low Hills", { TOWN_GATE, SEWER_GATE })).nearness, "SAME_ZONE")
    equal(GetRange(Start("Low Hills", { TOWN_GATE, SEWER_GATE, MINE })), nil)
    equal(GetRange(Start("Low Hills", {})), nil)
end)

test("without a known door there is no range, until the player learns it", function()
    local ns = Start("Low Hills", { CRYPT })
    equal(GetRange(ns), nil)
    game.zones.player, game.positions.player = HILLS, { 8100, 0, 0, 0 }
    game.pass(1)
    game.positions.player = { 8105, 0, 0, 0 }
    game.pass(1)
    game.fire("PLAYER_LEAVING_WORLD")
    game.dungeon, game.positions.player = CRYPT_MAP, nil
    game.fire("PLAYER_ENTERING_WORLD")
    equal(GetRange(ns).nearness, "SAME_ZONE")
end)

test("the range to the player follows them", function()
    local ns = Start("Golden Plain")
    equal(ns.Listings:GetRangeToPlayer(LISTING).nearness, "NEAR")
    game.positions.player, game.zones.player = { 7500, 0, 0, 0 }, PLAIN
    equal(ns.Listings:GetRangeToPlayer(LISTING).nearness, "SAME_ZONE")
    game.positions.player = nil
    equal(ns.Listings:GetRangeToPlayer(LISTING), nil, "in a dungeon the game does not say where the player is")
end)

test("a listing that was taken away, or is the one of the player, says nothing", function()
    for _, field in ipairs({ "isDelisted", "hasSelf" }) do
        local ns = Start("Low Hills")
        game.results[LISTING].info[field] = true
        equal(ns.Listings:GetPlace(LISTING), nil, field)
        equal(ns.Listings:GetRangeToPlayer(LISTING), nil, field)
    end
    equal(Start("Low Hills").Listings:GetPlace(LISTING + 1), nil, "one that is not there")
end)

test("what the game keeps secret is not known", function()
    local SECRET = game.SECRET
    equal(Start(SECRET).Listings:GetPlace(LISTING), nil)
    equal(Start(nil).Listings:GetPlace(LISTING), nil)
    local ns = Start("Low Hills")
    local result = game.results[LISTING]
    result.leader.level, result.leader.classFilename = SECRET, SECRET
    equal(GetRange(ns), AT_MINE_FROM_HILLS, "the latest is on foot, and the soonest was less than a minute already")
    for _, field in ipairs({ "isDelisted", "hasSelf", "activityIDs" }) do
        ns = Start("Low Hills")
        game.results[LISTING].info[field] = SECRET
        equal(GetRange(ns), nil, field)
    end
    ns = Start("Low Hills")
    game.results[LISTING] = { info = SECRET, leader = SECRET }
    equal(ns.Listings:GetPlace(LISTING), nil, "everything")
end)

test("nothing about who leads a listing is saved", function()
    local ns = Start("Low Hills")
    ns.commands.debug()
    ns.Listings:GetPlace(LISTING)
    ns.Listings:GetRangeToPlayer(LISTING)
    local function Look(value)
        if type(value) == "table" then
            for key, item in pairs(value) do
                Look(key)
                Look(item)
            end
        end
        equal(type(value) == "string" and value:find("Mira") ~= nil, false)
    end
    Look(_G.OMWDB)
end)
