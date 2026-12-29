local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local KINGDOMS, KALIMDOR = 0, 1
local WESTFALL = 1436
local FAR_UPDATE = 5 -- seconds between two positions of somebody far, as the probe saw
local DOOR = { north = 0, west = 0, continent = KINGDOMS, radius = 30, isMeasured = true }

--- Puts the other member somewhere, or nowhere.
local function Place(north, west, continent)
    game.positions.party1 = north and { north, west or 0, 0, continent or KINGDOMS }
end

--- Logs in with one more in the group, who starts far from the door. Returns a function that gives their state, and the
--- list with every change of it.
local function Start(options)
    options = options or {}
    game.names.player, game.names.party1 = { "Tarn", "Hollow" }, { "Aldric", "Vey" }
    game.positions.player = { 3000, 0, 0, KINGDOMS }
    if not options.isNowhere then
        Place(3000)
    end
    game.party = 1
    local ns = suite.login(options.saved)
    ns.Status:SetDoors(options.doors or { DOOR })
    local member, changes = ns.Roster.members[2], {}
    ns:RegisterMessage(ns.MESSAGES.STATUS_CHANGED, function(_, changed, state, previous)
        if changed == member then
            changes[#changes + 1] = (previous or "none") .. " > " .. (state or "none")
        end
    end)
    return function()
        return ns.Status:Get(member)
    end, changes, ns
end

--- The other member goes north for some seconds, and the game tells it only every so many.
local function Travel(speed, seconds, every)
    local from = game.positions.party1[1]
    for second = 1, seconds do
        if second % every == 0 then
            Place(from + speed * second)
        end
        game.pass(1)
    end
end

--- Takes the other member to the door, and waits until it is noticed.
local function Arrive()
    Place(10)
    game.pass(20)
end

test("who is outside is moving, on foot or mounted, once they are seen in another place", function()
    local get, changes = Start()
    game.pass(15)
    equal(get(), nil)
    Travel(7, 60, FAR_UPDATE)
    Travel(14, 60, FAR_UPDATE)
    equal(get(), "MOVING")
    equal(changes, { "none > MOVING" })
end)

test("offline begins after a moment, and ends at once", function()
    local get, changes = Start()
    game.pass(10)
    game.offline.party1 = true
    game.pass(4)
    equal(get(), nil)
    game.pass(6)
    equal(get(), "OFFLINE")
    game.offline.party1 = nil
    game.pass(2)
    equal(get(), nil)
    equal(changes, { "none > OFFLINE", "OFFLINE > none" })
end)

test("a short disconnection is not told", function()
    local _, changes = Start()
    for _ = 1, 5 do
        game.offline.party1 = true
        game.pass(4)
        game.offline.party1 = nil
        game.pass(4)
    end
    equal(changes, { "none > STOPPED" })
end)

test("dead goes on until they have been alive for a moment", function()
    local get, changes = Start()
    game.dead.party1 = true
    game.pass(8)
    equal(get(), "DEAD")
    game.dead.party1 = nil
    game.pass(2)
    equal(get(), "DEAD")
    game.pass(6)
    equal(changes, { "none > DEAD", "DEAD > none" })
end)

test("who is near is flying as soon as the game says it, and until they have landed", function()
    local get, changes = Start()
    game.pass(10)
    game.taxi.party1 = true
    Travel(30, 20, 1)
    equal(get(), "FLYING")
    game.taxi.party1 = nil
    game.pass(16)
    equal(get(), nil, "on the ground, and they have not taken a step")
    game.pass(8)
    equal(get(), "STOPPED")
    equal(changes, { "none > FLYING", "FLYING > none", "none > STOPPED" })
end)

test("the player has landed as soon as the game says it", function()
    local _, _, ns = Start()
    game.pass(10)
    game.taxi.player = true
    for second = 1, 20 do
        game.positions.player = { 3000 + 30 * second, 0, 0, KINGDOMS }
        game.pass(1)
    end
    equal(ns.Status:Get(ns.Roster.members[1]), "FLYING")
    game.taxi.player = nil
    game.pass(2)
    equal(ns.Status:Get(ns.Roster.members[1]), nil)
    game.pass(16)
    equal(ns.Status:Get(ns.Roster.members[1]), nil, "nor does the old speed count")
    game.pass(6)
    equal(ns.Status:Get(ns.Roster.members[1]), "STOPPED")
end)

test("who is far is flying because of their speed", function()
    local get, changes = Start()
    game.pass(10)
    Travel(30, 120, FAR_UPDATE)
    equal(get(), "FLYING")
    Travel(7, 60, FAR_UPDATE)
    equal(changes, { "none > MOVING", "MOVING > FLYING", "FLYING > none", "none > MOVING" })
end)

test("who is summoned from near, or uses a hearthstone, is not flying", function()
    local get, changes = Start()
    game.pass(20)
    Place(3250)
    game.pass(20)
    equal(get(), "MOVING")
    Place(9000)
    game.pass(20)
    equal(get(), nil)
    Place(500, 0, KALIMDOR)
    game.pass(20)
    equal(changes, { "none > MOVING", "MOVING > none" })
end)

test("at the door is inside of its radius, and a bit beyond once there", function()
    local get, changes = Start()
    game.pass(10)
    Place(31)
    game.pass(14)
    equal(get(), nil)
    Place(29)
    game.pass(20)
    equal(get(), "AT_DOOR")
    Place(69)
    game.pass(14)
    equal(get(), "AT_DOOR")
    Place(71)
    game.pass(2)
    equal(get(), "MOVING")
    equal(changes, { "none > AT_DOOR", "AT_DOOR > MOVING" })
end)

test("who waits at the stone of the dungeon has arrived too, but did not go in from there", function()
    local get, _, ns = Start()
    ns.Status:SetDoors({ DOOR }, { north = 330, west = 0, continent = KINGDOMS })
    Place(375)
    game.pass(20)
    equal(get() ~= "AT_STONE", true, "45 yards from it")
    Place(360)
    game.pass(20)
    equal(get(), "AT_STONE")
    Place(180)
    game.pass(20)
    equal(get(), "MOVING", "between the stone and the door")
    Arrive()
    equal(get(), "AT_DOOR")
    Place(330)
    game.pass(20)
    Place(nil)
    game.pass(30)
    equal(get() ~= "INSIDE", true, "nobody goes in 330 yards from the door")

    ns.Status:SetDoors({ DOOR })
    Place(330)
    game.pass(20)
    equal(get() ~= "AT_STONE", true, "the stone of another dungeon")
end)

test("the door of another continent is not this one", function()
    local _, changes = Start()
    Place(0, 0, KALIMDOR)
    game.pass(20)
    equal(changes, {})
end)

test("with several doors, any of them is the door", function()
    local far = { north = 900, west = 0, continent = KINGDOMS, radius = 30, isMeasured = true }
    local get = Start({ doors = { far, DOOR } })
    Arrive()
    equal(get(), "AT_DOOR")
    Place(900)
    game.pass(20)
    equal(get(), "AT_DOOR")
end)

test("who flies over the door is not there", function()
    local get, changes = Start()
    Place(-1500)
    game.pass(10)
    Travel(30, 100, FAR_UPDATE)
    equal(get(), "FLYING")
    equal(changes, { "none > MOVING", "MOVING > FLYING" })
end)

test("who disappears beside the door is inside, until the game places them outside", function()
    local get, changes = Start()
    Arrive()
    Place(nil)
    game.pass(8)
    equal(get(), "AT_DOOR")
    game.pass(6)
    equal(get(), "INSIDE")
    game.pass(600)
    Place(200)
    game.pass(2)
    equal(get(), nil)
    equal(changes, { "none > AT_DOOR", "AT_DOOR > INSIDE", "INSIDE > none" })
end)

test("who disappears far from the door, or beside one that nobody measured, is not inside", function()
    local get = Start()
    game.pass(10)
    Place(nil)
    game.pass(60)
    equal(get(), "NO_DATA")
    get = Start({ doors = { { north = 0, west = 0, continent = KINGDOMS, radius = 30, isMeasured = false } } })
    Arrive()
    equal(get(), "AT_DOOR")
    Place(nil)
    game.pass(60)
    equal(get(), "NO_DATA")
end)

test("a zone is some data", function()
    local get = Start()
    game.pass(10)
    Place(nil)
    game.zones.party1 = WESTFALL
    game.pass(60)
    equal(get(), nil)
    game.zones.party1 = nil
    game.pass(2)
    equal(get(), "NO_DATA")
end)

test("who disconnects inside is inside when they come back", function()
    local get, changes = Start()
    Arrive()
    Place(nil)
    game.pass(20)
    game.offline.party1 = true
    game.pass(300)
    equal(get(), "OFFLINE")
    game.offline.party1 = nil
    game.pass(2)
    equal(get(), "INSIDE")
    equal(#changes, 4)
end)

test("who disconnects at the door did not go in", function()
    local get = Start()
    Arrive()
    game.offline.party1 = true
    Place(nil)
    game.pass(300)
    equal(get(), "OFFLINE")
    game.offline.party1 = nil
    game.pass(2)
    Place(10)
    game.pass(2)
    equal(get(), "AT_DOOR")
end)

test("who dies inside is dead, and inside again once they return as a ghost and live", function()
    local get, changes = Start()
    Arrive()
    Place(nil)
    game.pass(20)
    game.dead.party1 = true
    game.pass(10)
    Place(600)
    game.pass(30)
    equal(get(), "DEAD")
    Place(20)
    game.pass(4)
    Place(nil)
    game.pass(20)
    game.dead.party1 = nil
    game.pass(10)
    equal(get(), "INSIDE")
    equal(changes, { "none > AT_DOOR", "AT_DOOR > INSIDE", "INSIDE > DEAD", "DEAD > INSIDE" })
end)

test("who was already inside when they joined may be inside", function()
    local get = Start({ isNowhere = true })
    game.pass(14)
    equal(get(), "NO_DATA")
    game.pass(20)
    equal(get(), "MAYBE_INSIDE")
    Place(500)
    game.pass(2)
    equal(get(), nil)
end)

test("without a door there is no inside, and nobody is at it", function()
    local get = Start({ isNowhere = true, doors = {} })
    game.pass(60)
    equal(get(), "NO_DATA")
    Place(0)
    game.pass(20)
    equal(get(), nil)
end)

test("while the player takes the tram, who waits at the door goes on waiting there", function()
    local get, changes = Start()
    Arrive()
    local here = game.positions.player
    game.positions.player = nil
    Place(nil)
    game.dead.party1 = true
    game.pass(120)
    equal(get(), "AT_DOOR")
    game.positions.player = here
    game.dead.party1 = nil
    Place(10)
    game.pass(30)
    equal(get(), "AT_DOOR")
    equal(changes, { "none > AT_DOOR" })
end)

test("with another destination, the door and the inside are looked at again", function()
    local get, _, ns = Start()
    Arrive()
    Place(nil)
    game.pass(20)
    ns.Status:SetDoors({ { north = 5000, west = 0, continent = KINGDOMS, radius = 30, isMeasured = true } })
    game.pass(2)
    equal(get(), "NO_DATA")
    Place(5000)
    game.pass(20)
    equal(get(), "AT_DOOR")
end)

test("what the game hides changes nothing", function()
    local get, changes = Start()
    Arrive()
    game.offline.party1, game.dead.party1, game.taxi.party1 = game.SECRET, game.SECRET, game.SECRET
    game.pass(60)
    equal(get(), "AT_DOOR")
    equal(#changes, 1)
end)

test("who leaves the group has no state", function()
    local get = Start()
    Arrive()
    game.party = 0
    game.fire("GROUP_ROSTER_UPDATE")
    equal(get(), nil)
end)

test("the debug log tells the states without a name", function()
    Start({ saved = { schema = 1, debug = { isOn = true, entries = {} } } })
    game.dead.party1 = true
    game.pass(6)
    game.dead.party1 = nil
    game.pass(6)
    local entries = _G.OMWDB.debug.entries
    equal({ entries[#entries - 1], entries[#entries] }, { "1800000006 DEAD P1", "1800000012 NO_STATE P1" })
end)

--- Tells the states a thousand times, and expects nothing to be left behind.
local function ExpectNoGarbage(ns)
    -- The made-up one creates a table for the arguments. The one of the game does not.
    _G.xpcall = function(run, _, ...)
        run(...)
        return true
    end
    _G.geterrorhandler = function() end
    local function Sample(times)
        for _ = 1, times do
            ns:SendMessage(ns.MESSAGES.SAMPLED)
        end
    end
    collectgarbage("collect")
    collectgarbage("stop")
    Sample(1) -- after a collection, the first one makes room for the calls
    local before = collectgarbage("count")
    Sample(1000)
    local grown = collectgarbage("count") - before
    collectgarbage("restart")
    equal(grown < 1, true, grown .. " KB")
end

test("telling the states makes no garbage, however long the group lasts", function()
    local get, _, ns = Start()
    Arrive()
    Place(nil)
    game.pass(20)
    ExpectNoGarbage(ns)
    equal(get(), "INSIDE")
end)

test("who has not moved for a while has stopped, and the minutes are counted from when they did", function()
    local get, _, ns = Start()
    local member = ns.Roster.members[2]
    game.pass(2)
    Travel(7, 60, FAR_UPDATE)
    game.pass(14)
    equal(get(), "MOVING", "a pause")
    equal(ns.Status:GetStoppedMinutes(member), nil)
    game.pass(8)
    equal(get(), "STOPPED")
    equal(ns.Status:GetStoppedMinutes(member), 0)
    game.pass(220)
    equal(ns.Status:GetStoppedMinutes(member), 4)
    Travel(7, 10, 1)
    equal(get(), "MOVING")
    equal(ns.Status:GetStoppedMinutes(member), nil)
end)

test("who wanders around the same place is still stopped", function()
    local get, changes = Start()
    game.pass(60)
    for _ = 1, 20 do
        Place(3020)
        game.pass(6)
        Place(2990)
        game.pass(6)
    end
    equal(get(), "STOPPED")
    equal(changes, { "none > STOPPED" })
end)

test("who walks as slowly as the game allows is moving", function()
    local get = Start()
    game.pass(2)
    Travel(2.5, 120, FAR_UPDATE)
    equal(get(), "MOVING")
end)

test("who disconnects while stopped is counted again when they come back", function()
    local get, _, ns = Start()
    game.pass(200)
    game.offline.party1 = true
    game.pass(300)
    game.offline.party1 = nil
    game.pass(10)
    equal(get(), nil)
    game.pass(50)
    equal(get(), "STOPPED")
    equal(ns.Status:GetStoppedMinutes(ns.Roster.members[2]), 0)
end)

test("what somebody did while the player saw nobody is not guessed", function()
    local get, _, ns = Start()
    local member, here = ns.Roster.members[2], game.positions.player
    game.pass(130)
    equal(ns.Status:GetStoppedMinutes(member), 2)
    game.positions.player = nil
    game.pass(300)
    equal(get(), "STOPPED")
    equal(ns.Status:GetStoppedMinutes(member), 2, "the count waits too")
    game.positions.player = here
    Place(3400)
    game.pass(4)
    equal(get(), nil)
end)

local DARKSHORE = 1439

--- A coast with a boat that waits 300 seconds at most, a flight master and a zeppelin, 500 yards from each other. The
--- other member stands at so many yards from the first of them.
local function StartAtCoast(north)
    local get, changes, ns = Start()
    local function MakePlace(placeNorth, land, stop)
        return { north = placeNorth, west = 0, lands = { land }, stop = stop }
    end
    ns.World:SetData({
        places = {
            MakePlace(5000, WESTFALL, "BOAT"),
            MakePlace(5500, WESTFALL, "FLIGHT"),
            MakePlace(6000, WESTFALL, "ZEPPELIN"),
            MakePlace(0, DARKSHORE, "BOAT"),
        },
        links = { { from = 1, to = 4, seconds = 100, wait = 300, kind = "RIDE" } },
    })
    game.zones.party1 = WESTFALL
    Place(5000 + north)
    game.pass(2)
    return get, changes, ns
end

test("who stands at a dock is waiting there, and for too long once the boat had to come", function()
    local get, _, ns = StartAtCoast(80)
    local member = ns.Roster.members[2]
    game.pass(60)
    equal(get(), "AT_DOCK")
    equal(ns.Status:GetStoppedMinutes(member), 1)
    game.pass(280)
    equal(ns.Status:IsOverdue(member), false)
    game.pass(30)
    equal(ns.Status:IsOverdue(member), true)
    equal(get(), "AT_DOCK")
    equal(ns.Status:GetStoppedMinutes(member), 6)
end)

test("beside a flight master or a zeppelin it is told too, and farther it is not", function()
    local expected =
        { [0] = "AT_DOCK", [120] = "STOPPED", [480] = "AT_FLIGHT_MASTER", [440] = "STOPPED", [950] = "AT_ZEPPELIN" }
    for north, state in pairs(expected) do
        equal(StartAtCoast(north)() or "", "")
        local get = StartAtCoast(north)
        game.pass(60)
        equal(get(), state, north)
    end
end)

test("choosing a flight takes a while, and not longer", function()
    local get, _, ns = StartAtCoast(500)
    local member = ns.Roster.members[2]
    game.pass(170)
    equal(ns.Status:IsOverdue(member), false)
    game.pass(20)
    equal(ns.Status:IsOverdue(member), true)
    equal(get(), "AT_FLIGHT_MASTER")
    Travel(7, 30, FAR_UPDATE)
    equal(ns.Status:IsOverdue(member), false, "they have left")
end)

test("who has only stopped is never late for anything", function()
    local get, _, ns = StartAtCoast(250)
    game.pass(600)
    equal(get(), "STOPPED")
    equal(ns.Status:IsOverdue(ns.Roster.members[2]), false)
end)

test("who leaves a dock as fast as a flight is on the boat, also at the other side of the sea", function()
    local get, changes = StartAtCoast(0)
    game.pass(60)
    Travel(30, 60, FAR_UPDATE)
    equal(get(), "ON_BOAT")
    Place(-900, 0, KALIMDOR)
    game.zones.party1 = nil
    Travel(30, 29, FAR_UPDATE)
    equal(get(), "ON_BOAT")
    game.zones.party1 = DARKSHORE
    Place(0, 0, KALIMDOR)
    game.pass(12)
    Travel(7, 30, FAR_UPDATE)
    equal(get(), "MOVING")
    equal(changes[#changes - 1], "ON_BOAT > none")
end)

test("who waits for a boat is at the dock until it sails, also while they go aboard", function()
    local get, changes, ns = StartAtCoast(0)
    local member = ns.Roster.members[2]
    game.pass(130)
    equal(changes, { "none > AT_DOCK" })
    Travel(5, 6, 1) -- aboard
    game.pass(60)
    equal(get(), "AT_DOCK")
    equal(ns.Status:GetStoppedMinutes(member), 3, "the minutes are the ones of the whole wait")
    -- As the boat of Auberdine was seen to leave: slowly at first.
    Travel(6, 10, 1)
    Travel(14.5, 10, 1)
    Travel(22, 20, 1)
    equal(changes, { "none > AT_DOCK", "AT_DOCK > ON_BOAT" })
end)

--- The player waits at the dock, and the boat goes as the ones of Auberdine and Stormwind were seen to: slowly,
--- with a loading screen so many seconds later, and slowly again when it arrives. Returns the changes of their state.
local function CrossTheSea(secondsToLoad)
    local _, _, ns = StartAtCoast(0)
    local member, changes = ns.Roster.members[1], {}
    local north = 5000
    local function Ride(speed, continent)
        north = north + speed
        game.positions.player = { north, 0, 0, continent }
        game.pass(1)
    end
    game.positions.player, game.zones.player = { north, 0, 0, KINGDOMS }, WESTFALL
    game.pass(60)
    ns:RegisterMessage(ns.MESSAGES.STATUS_CHANGED, function(_, changed, state, previous)
        if changed == member then
            changes[#changes + 1] = (previous or "none") .. " > " .. (state or "none")
        end
    end)
    equal(ns.Status:Get(member), "AT_DOCK")
    for second = 1, secondsToLoad do
        Ride(second <= 10 and 6 or second <= 20 and 14.5 or 22, KINGDOMS)
    end
    game.positions.player = nil
    game.pass(4)
    game.zones.player, north = DARKSHORE, -900
    for _ = 1, 9 do
        Ride(19, KALIMDOR)
    end
    changes[#changes + 1] = "slower"
    for _ = 1, 14 do
        Ride(8, KALIMDOR)
    end
    return changes
end

test("the boat is told before its loading screen, and until it arrives at the other side", function()
    equal(CrossTheSea(29), { "AT_DOCK > ON_BOAT", "slower", "ON_BOAT > MOVING" })
end)

test("a loading screen that comes before the boat is fast is also the one of the boat", function()
    equal(CrossTheSea(15), { "AT_DOCK > ON_BOAT", "slower", "ON_BOAT > MOVING" })
end)

test("who uses a hearthstone at the dock is not on the boat", function()
    local _, changes = StartAtCoast(0)
    game.pass(60)
    Place(-900, 0, KALIMDOR)
    game.pass(30)
    for _, change in ipairs(changes) do
        equal(change:find("ON_BOAT"), nil, change)
    end
end)

test("who rides away from the dock with a mount is not on the boat", function()
    local get = StartAtCoast(0)
    game.pass(60)
    Travel(11.2, 40, 1)
    equal(get(), "MOVING")
end)

test("who leaves the dock on foot is moving soon", function()
    local get = StartAtCoast(0)
    game.pass(60)
    Travel(7, 60, FAR_UPDATE)
    equal(get(), "MOVING")
end)

test("a loading screen in the middle of the sea does not turn the boat into a flight", function()
    local get = StartAtCoast(0)
    game.pass(60)
    Travel(30, 60, FAR_UPDATE)
    Place()
    game.zones.party1 = nil
    game.pass(20)
    equal(get(), "NO_DATA")
    Place(-900, 0, KALIMDOR)
    Travel(30, 30, FAR_UPDATE)
    equal(get(), "ON_BOAT")
end)

test("who leaves from a flight master, or from nowhere known, is flying", function()
    for _, north in ipairs({ 500, 250 }) do
        local get = StartAtCoast(north)
        game.pass(60)
        Travel(30, 40, FAR_UPDATE)
        equal(get(), "FLYING", north)
    end
end)

test("it is known where somebody left from, and how long ago, until they get off", function()
    local FLIGHT_MASTER = 2
    local _, _, ns = StartAtCoast(500)
    local member = ns.Roster.members[2]
    game.pass(60)
    equal(ns.Status:GetRide(member), nil, "still there")
    Travel(30, 40, FAR_UPDATE) -- over the zeppelin, 500 yards farther
    local from, elapsed = ns.Status:GetRide(member)
    equal({ from, elapsed >= 34 and elapsed <= 42 }, { FLIGHT_MASTER, true }, tostring(elapsed))
    Travel(7, 30, FAR_UPDATE)
    equal(ns.Status:GetRide(member), nil, "landed")
end)

test("who takes off beside a dock and goes over it is flying, and not on the boat", function()
    local FLIGHT_MASTER = 1
    local get, _, ns = Start()
    ns.World:SetData({
        places = {
            { north = 5000, west = 0, lands = { WESTFALL }, stop = "FLIGHT" },
            { north = 5120, west = 0, lands = { WESTFALL }, stop = "BOAT" },
        },
        links = {},
    })
    game.zones.party1 = WESTFALL
    for _, yards in ipairs({ 0, 60 }) do -- flown when the game first tells of it. So few seem to be on foot
        Place(5000)
        game.pass(100)
        equal(get(), "AT_FLIGHT_MASTER", yards)
        Place(5000 + yards)
        Travel(30, 40, FAR_UPDATE)
        equal(get(), "FLYING", yards)
        equal((ns.Status:GetRide(ns.Roster.members[2])), FLIGHT_MASTER, yards)
    end
end)

test("nobody knows where from of who was already flying when they joined", function()
    local get, _, ns = Start()
    Travel(30, 40, FAR_UPDATE)
    equal(get(), "FLYING")
    equal(ns.Status:GetRide(ns.Roster.members[2]), nil)
end)

test("who passed by a dock a while ago and flies is flying", function()
    local get = StartAtCoast(0)
    game.pass(10)
    Place(5300)
    game.pass(70)
    Travel(30, 40, FAR_UPDATE)
    equal(get(), "FLYING")
end)

--- A zone with the door at its south, and 6000 yards to the north a flight master from where one flies beside it. The
--- other member is so many yards north of the door. Returns also a function that moves them for some seconds: so many
--- yards north and west each second.
local function StartInZone(north)
    local get, changes, ns = Start()
    ns.World:SetData({
        places = {
            { north = 6000, west = 0, lands = { WESTFALL }, stop = "FLIGHT" },
            { north = 100, west = 0, lands = { WESTFALL }, stop = "FLIGHT" },
        },
        links = { { from = 1, to = 2, seconds = 180, kind = "FLIGHT" } },
    })
    ns.Estimate:SetDoors({ { north = 0, west = 0, continent = KINGDOMS, land = WESTFALL } })
    game.zones.party1 = WESTFALL
    Place(north)
    game.pass(4)
    local function Walk(seconds, northSpeed, westSpeed)
        for _ = 1, seconds do
            local place = game.positions.party1
            Place(place[1] + northSpeed, place[2] + (westSpeed or 0))
            game.pass(1)
        end
    end
    return get, Walk, changes, ns
end

test("who walks to the door is on the way, and soon", function()
    local get, Walk = StartInZone(3000)
    Walk(10, -7)
    equal(get(), "MOVING")
    Walk(10, -7)
    equal(get(), "ON_THE_WAY")
end)

test("telling where they go makes no garbage either", function()
    local get, Walk, _, ns = StartInZone(3000)
    Walk(200, 0, 7)
    ExpectNoGarbage(ns)
    equal(get(), "ELSEWHERE")
end)

test("a road that turns is still the way", function()
    local get, Walk, changes = StartInZone(3000)
    for _ = 1, 10 do
        Walk(20, -5, 5)
        Walk(20, -5, -5)
    end
    equal(get(), "ON_THE_WAY")
    equal(changes, { "none > MOVING", "MOVING > ON_THE_WAY" })
end)

test("who walks away from the door to take a flight is on the way", function()
    local get, Walk = StartInZone(4500)
    Walk(120, 7)
    equal(get(), "ON_THE_WAY")
end)

test("who goes somewhere else is told so only after some minutes, and since when", function()
    local get, Walk, _, ns = StartInZone(2000)
    Walk(170, 0, 7)
    equal(get(), "MOVING")
    Walk(20, 0, 7)
    equal(get(), "ELSEWHERE")
    equal(ns.Status:GetElsewhereMinutes(ns.Roster.members[2]), 3)
    Walk(120, 0, 7)
    equal(ns.Status:GetElsewhereMinutes(ns.Roster.members[2]), 5)
end)

test("who was going somewhere else and comes at last is on the way", function()
    local get, Walk, _, ns = StartInZone(2000)
    Walk(200, 0, 7)
    Walk(60, -5.7, -4) -- 1400 yards west and 2000 north of the door
    equal(get(), "ELSEWHERE", "it may be another turn")
    Walk(40, -5.7, -4)
    equal(get(), "ON_THE_WAY")
    equal(ns.Status:GetElsewhereMinutes(ns.Roster.members[2]), nil)
end)

test("who goes around in circles does not come, though half of each one does", function()
    local get, Walk, changes = StartInZone(2000)
    for _ = 1, 10 do
        Walk(15, 7)
        Walk(15, 0, 7)
        Walk(15, -7)
        Walk(15, 0, -7)
    end
    equal(get(), "ELSEWHERE")
    equal(changes[#changes]:find("> ELSEWHERE", 1, true) ~= nil, true)
    local count = #changes
    Walk(15, 7)
    Walk(15, 0, 7)
    Walk(15, -7)
    equal(#changes, count, "it does not blink")
end)

test("a pause does not change where they go, and a long one is a stop", function()
    local get, Walk, changes = StartInZone(3000)
    Walk(60, -7)
    game.pass(14)
    equal(get(), "ON_THE_WAY")
    game.pass(150)
    equal(get(), "STOPPED")
    Walk(10, -7)
    equal(get(), "ON_THE_WAY")
    equal(changes[#changes], "STOPPED > ON_THE_WAY")
end)

test("what they did before a stop, a hearthstone or another dungeon says nothing of where they go", function()
    local get, Walk, _, ns = StartInZone(3000)
    Walk(200, 0, 7)
    equal(get(), "ELSEWHERE")
    Place(2500)
    game.pass(4)
    Walk(4, 7)
    equal(get(), "MOVING", "after a hearthstone")
    Walk(60, -7)
    equal(get(), "ON_THE_WAY")
    ns.Status:SetDoors({ DOOR })
    game.pass(2)
    equal(get(), "MOVING", "with another dungeon")
end)

test("without a way to the door, or without a dungeon, they only move", function()
    local get, Walk, _, ns = StartInZone(3000)
    ns.Estimate:SetDoors({ { north = 0, west = 0, continent = KINGDOMS, land = DARKSHORE } })
    Walk(300, -7)
    equal(get(), "MOVING")
    ns.Estimate:SetDoors({})
    Walk(300, -7)
    equal(get(), "MOVING")
end)
