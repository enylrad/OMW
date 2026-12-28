local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local HEAD, CHEST, LEGS, RING = 1, 5, 7, 11

--- Logs in with somebody else in the group, and with this wear in each slot: { left, whole }.
local function Start(gear, others)
    game.names.player, game.names.party1 = { "Tarn", "Hollow" }, { "Aldric", "Vey" }
    game.gear, game.party = gear or {}, others or 1
    local ns = suite.login()
    game.pass(10)
    return ns, ns.Roster.members[1], ns.Roster.members[2]
end

local function Wear(gear)
    game.gear = gear
    game.fire("UPDATE_INVENTORY_DURABILITY")
end

--- What was said of the gear since the last time.
local function Read()
    local texts = {}
    for _, message in ipairs(game.sent) do
        texts[#texts + 1] = message[2]:match("^1 GEAR .*")
    end
    game.sent = {}
    return texts
end

local function Hear(text)
    game.fire("CHAT_MSG_ADDON", "OMWParty", text, "PARTY", "Aldric Vey", "", 0, 0, "", 0)
end

test("the wear is the one of all the pieces together, in steps of five", function()
    local ns, player = Start({ [HEAD] = { 40, 40 }, [CHEST] = { 30, 100 }, [RING] = {} })
    equal({ ns.Gear:Get(player) }, { 50, 0 })
    Wear({ [HEAD] = { 39, 40 }, [CHEST] = { 100, 100 } })
    equal({ ns.Gear:Get(player) }, { 100, 0 })
    Wear({ [HEAD] = { 1, 100 } })
    equal({ ns.Gear:Get(player) }, { 5, 0 }, "it is not broken yet")
    Wear({ [HEAD] = { 0, 40 }, [CHEST] = { 0, 60 }, [LEGS] = { 60, 100 } })
    equal({ ns.Gear:Get(player) }, { 30, 2 })
end)

test("without anything that wears out, or that the game tells, there is nothing to say", function()
    for _, gear in ipairs({ {}, { [HEAD] = { game.SECRET, game.SECRET } }, { [HEAD] = { 0, 0 } } }) do
        local ns, player = Start(gear)
        equal(ns.Gear:Get(player), nil)
        equal(ns.Gear:GetWarning(player), nil)
        equal(Read(), {})
    end
end)

test("it warns from the half down, and always of what is broken", function()
    local ns, player = Start({ [HEAD] = { 56, 100 } })
    equal(ns.Gear:GetWarning(player), nil)
    Wear({ [HEAD] = { 50, 100 } })
    equal(ns.Gear:GetWarning(player), "WORN")
    Wear({ [HEAD] = { 100, 100 }, [CHEST] = { 0, 10 } })
    equal(ns.Gear:GetWarning(player), "BROKEN")
end)

test("the group is told when it changes, and not with every hit", function()
    Start({ [HEAD] = { 100, 100 } })
    equal(Read(), { "1 GEAR 100 0" })
    for left = 99, 96, -1 do
        Wear({ [HEAD] = { left, 100 } })
        game.pass(5)
    end
    equal(Read(), {})
    Wear({ [HEAD] = { 90, 100 } })
    Wear({ [HEAD] = { 42, 100 } })
    game.pass(5)
    equal(Read(), { "1 GEAR 45 0" })
    game.gear = { [HEAD] = { 42, 100 }, [CHEST] = { 0, 10 } }
    game.fire("PLAYER_EQUIPMENT_CHANGED", CHEST, false)
    game.pass(5)
    equal(Read(), { "1 GEAR 40 1" })
end)

test("who says hello is told the gear, and alone nobody is", function()
    Start({ [HEAD] = { 42, 100 } })
    Read()
    Hear("1 HELLO")
    game.pass(5)
    equal(Read(), { "1 GEAR 45 0" })
    Start({ [HEAD] = { 42, 100 } }, 0)
    Wear({ [HEAD] = { 10, 100 } })
    game.pass(5)
    equal(Read(), {})
end)

test("the gear that another says is known until they leave", function()
    local ns, player, member = Start()
    Hear("1 GEAR 25 0")
    equal({ ns.Gear:Get(member) }, { 25, 0 })
    equal(ns.Gear:GetWarning(member), "WORN")
    equal(ns.Gear:Get(player), nil)
    Hear("1 GEAR 60 1")
    equal({ ns.Gear:Get(member) }, { 60, 1 })
    equal(ns.Gear:GetWarning(member), "BROKEN")
    ns:SendMessage(ns.MESSAGES.STATUS_CHANGED, member, "OFFLINE", "STOPPED")
    equal(ns.Gear:Get(member), nil)
end)

test("what cannot be a wear is ignored", function()
    local ns, _, member = Start()
    for _, text in ipairs({
        "1 GEAR",
        "1 GEAR 50",
        "1 GEAR 101 0",
        "1 GEAR -5 0",
        "1 GEAR 50 20",
        "1 GEAR 50 0 0",
        "1 GEAR 50.5 0",
        "1 GEAR half 0",
        "2 GEAR 50 0",
        "1 GEAR " .. ("9"):rep(20) .. " 0",
    }) do
        Hear(text)
        equal(ns.Gear:Get(member), nil, text)
    end
end)
