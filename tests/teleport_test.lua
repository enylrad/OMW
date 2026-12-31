local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local HEARTHSTONE, ASTRAL_RECALL, TELEPORT_IRONFORGE, FROSTBOLT = 8690, 556, 3562, 116
local GOLDSHIRE, IRONFORGE = 87, 1537
local HERE, THERE = { 0, 0, 0, 0 }, { 5000, 5000, 0, 0 }

--- Logs in with somebody else in the group, both where the game places them, and forgets what was sent until now.
local function Start()
    game.names.player, game.names.party1 = { "Tarn", "Hollow" }, { "Aldric", "Vey" }
    game.positions.player, game.positions.party1 = HERE, HERE
    game.home, game.areas = "Goldshire", { [GOLDSHIRE] = "Goldshire", [IRONFORGE] = "Ironforge" }
    game.party = 1
    local ns = suite.login()
    game.pass(10)
    game.sent = {}
    return ns, ns.Roster.members[1], ns.Roster.members[2]
end

local function Cast(event, spell, unit)
    game.fire("UNIT_SPELLCAST_" .. event, unit or "player", "Cast-1", spell)
end

--- The messages since the last time.
local function Read()
    local texts = {}
    for i, message in ipairs(game.sent) do
        texts[i] = message[2]
    end
    game.sent = {}
    return texts
end

local function Hear(text)
    game.fire("CHAT_MSG_ADDON", "OMWParty", text, "PARTY", "Aldric Vey", "", 0, 0, "", 0)
end

test("the hearthstone of the player goes to their inn, and the group is told", function()
    local ns, player = Start()
    Cast("START", HEARTHSTONE)
    equal({ ns.Teleport:Get(player) }, { "HEARTHSTONE", "Goldshire" })
    game.pass(4)
    equal(ns.Status:Get(player), "TELEPORTING")
    equal(Read(), { "1 TELEPORT 1 87" })
    Cast("SUCCEEDED", HEARTHSTONE)
    game.positions.player = THERE
    game.pass(4)
    equal({ ns.Teleport:Get(player) }, {})
    equal(Read(), { "1 TELEPORT 0 0" })
end)

test("who has finished it is still on the way there, until they appear", function()
    local ns, player, member = Start()
    Cast("START", HEARTHSTONE)
    Hear("1 TELEPORT 1 87")
    game.pass(10)
    Cast("SUCCEEDED", HEARTHSTONE)
    Read()
    game.pass(5)
    equal(ns.Status:Get(player), "TELEPORTING", "the loading screen has not come yet")
    equal({ ns.Estimate:Get(player) }, {}, "and a time from here says nothing")
    equal(Read(), {}, "nor is it over for the group")
    game.positions.player = nil
    game.pass(4)
    equal(ns.Status:Get(player), "TELEPORTING")
    game.positions.player, game.positions.party1 = THERE, THERE
    game.pass(2)
    equal(ns.Status:Get(player) ~= "TELEPORTING", true)
    equal({ ns.Teleport:Get(player) }, {})
    equal(ns.Status:Get(member) ~= "TELEPORTING", true)
    game.pass(4)
    equal(Read(), { "1 TELEPORT 0 0" })
end)

test("one that takes the player nowhere far is not for ever", function()
    local ns, player = Start()
    Cast("START", HEARTHSTONE)
    game.pass(10)
    Cast("SUCCEEDED", HEARTHSTONE)
    game.pass(18)
    equal(ns.Status:Get(player), "TELEPORTING")
    game.pass(4)
    equal(ns.Status:Get(player) ~= "TELEPORTING", true)
end)

test("the debug log keeps which one the player used, and where they appeared", function()
    local ELWYNN = 1429
    game.names.player, game.names.party1, game.party = { "Tarn", "Hollow" }, { "Aldric", "Vey" }, 1
    game.positions.player, game.zones.player = HERE, ELWYNN
    suite.login({ schema = 1, debug = { isOn = true, entries = {} } })
    game.pass(12)
    game.positions.player = { 7, 0, 0, 0 }
    game.pass(2)
    Cast("START", HEARTHSTONE)
    Cast("INTERRUPTED", HEARTHSTONE)
    Cast("START", TELEPORT_IRONFORGE)
    Cast("SUCCEEDED", TELEPORT_IRONFORGE)
    game.positions.player = THERE
    game.pass(2)
    local found = {}
    for _, entry in ipairs(_G.OMWDB.debug.entries) do
        local text = entry:match("^%d+ (.*)")
        if text:find("^USED") or text:find("^JUMPED") or text:find("^WAY") then
            found[#found + 1] = text
        end
    end
    equal(found, {
        "WAY ME 0 0 0 1429",
        "WAY ME 7 0 0 1429",
        "USED ME 3562",
        "JUMPED ME 0",
        "WAY ME 5000 5000 0 1429",
    }, "the last place is not ten seconds after the one before")
end)

test("nobody waits to know that it begins or ends", function()
    local ns, player, member = Start()
    Cast("START", HEARTHSTONE)
    equal(ns.Status:Get(player), "TELEPORTING")
    equal(Read(), { "1 TELEPORT 1 87" })
    game.pass(10)
    Cast("INTERRUPTED", HEARTHSTONE)
    equal(ns.Status:Get(player) ~= "TELEPORTING", true)
    equal(Read(), { "1 TELEPORT 0 0" })
    Hear("1 TELEPORT 1 87")
    equal(ns.Status:Get(member), "TELEPORTING")
    Hear("1 TELEPORT 0 0")
    equal(ns.Status:Get(member) ~= "TELEPORTING", true)
end)

test("one that is told before the first look at where they are is shown, and what they do next too", function()
    game.names.player, game.names.party1 = { "Tarn", "Hollow" }, { "Aldric", "Vey" }
    game.positions.player, game.positions.party1 = HERE, HERE
    game.party = 1
    local ns = suite.login()
    local member = ns.Roster.members[2]
    Hear("1 TELEPORT 1 87")
    equal(ns.Status:Get(member), "TELEPORTING")
    Hear("1 TELEPORT 0 0")
    game.pass(30)
    equal(ns.Status:Get(member), "STOPPED")
end)

test("beginning and canceling it many times is not a message each time, and the last one is told", function()
    Start()
    for _ = 1, 20 do
        Cast("START", HEARTHSTONE)
        Cast("INTERRUPTED", HEARTHSTONE)
    end
    equal(Read(), { "1 TELEPORT 1 87" })
    game.pass(3)
    equal(Read(), { "1 TELEPORT 0 0" })
end)

test("in the middle of a loading screen of the player, everybody keeps the state they had", function()
    local ns, _, member = Start()
    local before = ns.Status:Get(member)
    game.positions.player = nil
    game.pass(2)
    Hear("1 TELEPORT 1 87")
    equal(ns.Status:Get(member), before)
end)

test("a teleport out of a group is told to nobody", function()
    game.party = 0
    game.names.player = { "Tarn", "Hollow" }
    suite.login()
    Cast("START", HEARTHSTONE)
    Cast("STOP", HEARTHSTONE)
    game.pass(5)
    equal(game.sent, {})
end)

test("a teleport goes to its city, and the one of a shaman to their inn", function()
    local ns, player = Start()
    Cast("START", TELEPORT_IRONFORGE)
    equal({ ns.Teleport:Get(player) }, { "TELEPORT", "Ironforge" })
    Cast("STOP", TELEPORT_IRONFORGE)
    Cast("START", ASTRAL_RECALL)
    equal({ ns.Teleport:Get(player) }, { "TELEPORT", "Goldshire" })
end)

test("it is over when the player cancels it, and not with another spell", function()
    local ns, player = Start()
    Cast("START", HEARTHSTONE)
    Cast("SUCCEEDED", FROSTBOLT)
    Cast("INTERRUPTED", HEARTHSTONE, "party1")
    equal(ns.Teleport:Get(player), "HEARTHSTONE")
    Cast("INTERRUPTED", HEARTHSTONE)
    equal(ns.Teleport:Get(player), nil)
end)

test("the other spells, the ones of others and the secret ones say nothing", function()
    local ns, player = Start()
    Cast("START", FROSTBOLT)
    Cast("START", HEARTHSTONE, "party1")
    Cast("START", HEARTHSTONE, game.SECRET)
    Cast("START", game.SECRET)
    equal(ns.Teleport:Get(player), nil)
    game.pass(10)
    equal(Read(), {})
end)

test("a teleport whose end the game does not tell is not for ever", function()
    local ns, player = Start()
    Cast("START", HEARTHSTONE)
    game.pass(20)
    equal(ns.Teleport:Get(player), nil)
    Cast("START", HEARTHSTONE)
    Cast("STOP", game.SECRET)
    equal(ns.Teleport:Get(player), nil)
end)

test("an inn that has no number is not told", function()
    for _, home in ipairs({ "Nowhere", "", game.SECRET }) do
        local ns, player = Start()
        game.home = home
        Cast("START", HEARTHSTONE)
        equal({ ns.Teleport:Get(player) }, { "HEARTHSTONE", nil })
        game.pass(4)
        equal(Read(), { "1 TELEPORT 1 0" })
    end
end)

test("who is asked in the middle of it tells it too", function()
    Start()
    Cast("START", HEARTHSTONE)
    game.pass(3)
    Read()
    Hear("1 HELLO")
    game.pass(3)
    equal(Read(), { "1 FLIGHT 0 0 0", "1 TELEPORT 1 87" })
end)

test("the teleport that another says is known until it is over", function()
    local ns, _, member = Start()
    Hear("1 TELEPORT 1 87")
    equal({ ns.Teleport:Get(member) }, { "HEARTHSTONE", "Goldshire" })
    game.pass(4)
    equal(ns.Status:Get(member), "TELEPORTING")
    Hear("1 TELEPORT 0 0")
    equal(ns.Teleport:Get(member), nil)
    Hear("1 TELEPORT 2 0")
    equal({ ns.Teleport:Get(member) }, { "TELEPORT", nil }, "nobody knows where to")
end)

test("it is over when they appear somewhere else, or if they never say that it ended", function()
    local ns, _, member = Start()
    Hear("1 TELEPORT 1 87")
    game.pass(4)
    game.positions.party1 = THERE
    game.pass(4)
    equal(ns.Teleport:Get(member), nil)
    Hear("1 TELEPORT 1 87")
    equal(ns.Teleport:Get(member), "HEARTHSTONE")
    game.pass(40)
    equal(ns.Teleport:Get(member), nil)
end)

test("who left or went offline in the middle of it is not teleporting", function()
    local ns, _, member = Start()
    Hear("1 TELEPORT 1 87")
    game.offline.party1 = true
    game.pass(8)
    game.offline.party1 = nil
    equal(ns.Teleport:Get(member), nil)
end)

test("what is not a teleport is ignored", function()
    local ns, _, member = Start()
    for _, text in ipairs({
        "1 TELEPORT",
        "1 TELEPORT 1",
        "1 TELEPORT 3 87",
        "1 TELEPORT -1 87",
        "1 TELEPORT 1 87 1",
        "1 TELEPORT 1 Goldshire",
        "2 TELEPORT 1 87",
        "1 TELEPORT 1 " .. ("9"):rep(60),
    }) do
        Hear(text)
        equal(ns.Teleport:Get(member), nil, text)
    end
    for _, area in ipairs({ "12345", ("9"):rep(20) }) do
        Hear("1 TELEPORT 1 " .. area)
        equal({ ns.Teleport:Get(member) }, { "HEARTHSTONE", nil }, "a place that the game does not know")
    end
end)

--------------------------------------------------------------------------------
-- The hearthstone of each one
--------------------------------------------------------------------------------

local HOUR = 3600

--- The same group, with a hearthstone that was used so many seconds ago, or never.
local function StartWithStone(elapsed)
    game.hearthstone = elapsed and { game.now - elapsed, HOUR } or { 0, 0 }
    return Start()
end

test("the hearthstone of the player goes to their inn, and is ready an hour after it was used", function()
    local ns, player = StartWithStone()
    equal({ ns.Teleport:GetStone(player) }, { GOLDSHIRE, 0, "Goldshire" })
    game.hearthstone = { game.now - 600, HOUR }
    equal({ ns.Teleport:GetStone(player) }, { GOLDSHIRE, 3000, "Goldshire" })
end)

test("a spell that makes everything wait for a moment does not make the hearthstone wait", function()
    local ns, player = StartWithStone()
    game.hearthstone = { game.now, 1.5 }
    equal(select(2, ns.Teleport:GetStone(player)), 0)
    game.pass(4)
    equal(Read(), {})
end)

test("without a hearthstone, or without knowing where it goes, there is none", function()
    local ns, player, member = Start()
    equal({ ns.Teleport:GetStone(player) }, {})
    equal({ ns.Teleport:GetStone(member) }, {}, "their addon said nothing")
    game.hearthstone, game.home = { 0, 0 }, "Nowhere"
    equal({ ns.Teleport:GetStone(player) }, {})
    game.hearthstone, game.home = { game.SECRET, game.SECRET }, "Goldshire"
    equal({ ns.Teleport:GetStone(player) }, {})
end)

test("the group is told when it is used, or goes to another town, and not when it gets ready", function()
    StartWithStone(HOUR - 60)
    Hear("1 GEAR 100 0") -- to who says nothing it is told again now and then
    game.pass(120)
    game.hearthstone = { 0, 0 }
    game.pass(4)
    equal(Read(), {})
    game.hearthstone = { game.now, HOUR }
    game.pass(4)
    equal(#Read(), 1)
    game.home = "Ironforge"
    game.pass(6)
    equal(#Read(), 1)
    game.hearthstone = nil
    game.pass(6)
    equal(Read(), { "1 STONE 0 0" })
end)

test("who arrives tells their hearthstone once", function()
    game.names.player, game.names.party1, game.party = { "Tarn", "Hollow" }, { "Aldric", "Vey" }, 1
    game.home, game.areas, game.hearthstone = "Goldshire", { [GOLDSHIRE] = "Goldshire" }, { 0, 0 }
    game.positions.player = HERE
    suite.login()
    game.pass(20)
    equal(Read(), { "1 HELLO", "1 STONE 87 0" })
end)

test("who says hello is told where the hearthstone goes and what is left until it is ready", function()
    StartWithStone(HOUR - 100)
    Hear("1 HELLO")
    game.pass(3)
    equal(Read(), { "1 FLIGHT 0 0 0", "1 STONE 87 88" }, "10 seconds of the login, and 2 until it is said")
end)

test("the hearthstone that another says is known, and gets ready with the time", function()
    local ns, player, member = Start()
    Hear("1 STONE 1537 90")
    equal({ ns.Teleport:GetStone(member) }, { IRONFORGE, 90, "Ironforge" })
    equal({ ns.Teleport:GetStone(player) }, {})
    game.pass(100)
    equal({ ns.Teleport:GetStone(member) }, { IRONFORGE, 0, "Ironforge" })
    Hear("1 STONE 0 0")
    equal({ ns.Teleport:GetStone(member) }, {})
end)

test("what cannot be a hearthstone is ignored, and nobody keeps the one of who left", function()
    local ns, _, member = Start()
    for _, text in ipairs({
        "1 STONE",
        "1 STONE 87",
        "1 STONE 87 3601",
        "1 STONE 87 -1",
        "1 STONE 87 0 0",
        "1 STONE Goldshire 0",
        "2 STONE 87 0",
        "1 STONE 87 " .. ("9"):rep(20),
    }) do
        Hear(text)
        equal({ ns.Teleport:GetStone(member) }, {}, text)
    end
    Hear("1 STONE " .. ("9"):rep(20) .. " 0")
    equal(select(3, ns.Teleport:GetStone(member)), nil, "a place that the game does not know")
    Hear("1 BYE")
    equal({ ns.Teleport:GetStone(member) }, {})
end)
