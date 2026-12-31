local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local AUBERDINE, RUT_THERAN = 26, 27
local TELDRASSIL, KALIMDOR_MAP = 1438, 1414
local HELLO = "1 HELLO"
local SENDER = "Aldric Vey"

--- Logs in with others in the group. Whoever the game says that is on a flight counts as flying.
local function Start(others, saved)
    game.names.player, game.names.party1 = { "Tarn", "Hollow" }, { "Aldric", "Vey" }
    game.names.party2 = { "Mira", "Sol" }
    game.party = others or 1
    game.zoneNames[TELDRASSIL], game.zoneNames[KALIMDOR_MAP] = "Teldrassil", "Kalimdor"
    game.parentMaps[TELDRASSIL] = KALIMDOR_MAP
    game.flightMasters[KALIMDOR_MAP] = { { nodeID = RUT_THERAN, name = "Rut'theran Village, Teldrassil" } }
    local ns = suite.login(saved)
    ns.Status.Get = function(_, member)
        return game.taxi[member.unit] and "FLYING" or "STOPPED"
    end
    return ns
end

--- What was sent since the last time.
local function Read()
    local sent = game.sent
    game.sent = {}
    return sent
end

local function Hear(text, sender, channel, prefix)
    game.fire("CHAT_MSG_ADDON", prefix or "OMWParty", text, channel or "PARTY", sender or SENDER, "", 0, 0, "", 0)
end

--- Opens the flight map of Auberdine, where the player has two flight masters. The group is told so the first time.
local function OpenMap()
    game.flights = {
        { nodeID = AUBERDINE, name = "Auberdine, Darkshore", slotIndex = 3, state = 0 },
        { nodeID = RUT_THERAN, name = "Rut'theran Village, Teldrassil", slotIndex = 1, state = 1 },
    }
    game.fire("TAXIMAP_OPENED", 1)
end

local function Take()
    OpenMap()
    _G.TakeTaxiNode(1)
    game.taxi.player = true
end

test("in a group it says hello once, to the group", function()
    Start()
    equal(Read(), {}, "not in the middle of the login")
    game.pass(60)
    equal(Read(), { { "OMWParty", HELLO, "PARTY" } })
    game.party = 2
    game.fire("GROUP_ROSTER_UPDATE")
    game.pass(60)
    equal(Read(), {}, "whoever joins is who says it")
end)

test("alone or in a raid it says nothing", function()
    for _, isRaid in ipairs({ false, true }) do
        game.isRaid = isRaid
        Start(isRaid and 4 or 0)
        Take()
        game.pass(60)
        Hear(HELLO)
        game.pass(60)
        equal(Read(), {})
        game.taxi.player = nil
    end
end)

test("it says the flight that the player takes, and that it is over", function()
    Start()
    Hear("1 GEAR 80 0") -- so nothing is told again for them
    OpenMap()
    game.pass(10)
    Read()
    Take()
    game.pass(30)
    equal(Read(), { { "OMWParty", "1 FLIGHT 27 26 1", "PARTY" } })
    game.taxi.player = nil
    game.pass(30)
    equal(Read(), { { "OMWParty", "1 FLIGHT 0 0 0", "PARTY" } })
end)

test("who takes off is flying at once, also for the group, and not before it leaves", function()
    game.positions.player = { 0, 0, 0, 1 }
    Start()
    local ns = suite.login()
    OpenMap()
    game.pass(10)
    Read()
    Take()
    game.taxi.player = nil
    game.pass(2)
    equal(Read(), {})
    game.taxi.player = true
    game.pass(1) -- everybody is looked at every two seconds, and not now
    equal(ns.Status:Get(ns.Roster.members[1]), "FLYING")
    equal(Read(), { { "OMWParty", "1 FLIGHT 27 26 3", "PARTY" } })
    game.taxi.player = nil
    game.pass(5)
    Read()
    Take()
    game.taxi.player = nil
    game.pass(30)
    equal(Read(), {})
end)

test("who says that they took off is flying at once, until their speed says that they are not", function()
    game.positions.player, game.positions.party1 = { 0, 0, 0, 1 }, { 0, 0, 0, 1 }
    Start()
    local ns = suite.login()
    local member = ns.Roster.members[2]
    game.pass(30)
    equal(ns.Status:Get(member), "STOPPED")
    Hear("1 FLIGHT 27 26 0")
    equal(ns.Status:Get(member), "FLYING")
    for step = 1, 10 do -- the game places who is far only every few seconds
        game.pass(6)
        game.positions.party1 = { step * 180, 0, 0, 1 }
        equal(ns.Status:Get(member), "FLYING")
    end
    game.pass(30)
    equal(ns.Status:Get(member) ~= "FLYING", true, "they landed, although nobody said it")
end)

test("it says that nobody knows where it goes when the player asks to land before", function()
    Start()
    Take()
    game.pass(30)
    Read()
    _G.TaxiRequestEarlyLanding()
    game.pass(5)
    equal(Read(), { { "OMWParty", "1 FLIGHT 0 0 0", "PARTY" } })
end)

test("who joins a group in the middle of a flight says it with the hello", function()
    Start(0)
    Take()
    game.pass(40)
    equal(Read(), {})
    game.party = 1
    game.fire("GROUP_ROSTER_UPDATE")
    game.pass(10)
    equal(Read(), {
        { "OMWParty", HELLO, "PARTY" },
        { "OMWParty", "1 FLIGHT 27 26 42", "PARTY" },
        { "OMWParty", "1 MASTERS 26 27", "PARTY" },
    })
end)

test("a hello is always answered, and many of them only once", function()
    Start()
    game.pass(10)
    Read()
    Hear(HELLO)
    game.pass(10)
    equal(Read(), { { "OMWParty", "1 FLIGHT 0 0 0", "PARTY" } }, "so that they know that it is there")
    Take()
    game.pass(10)
    Read()
    for _ = 1, 100 do
        Hear(HELLO)
    end
    game.pass(10)
    equal(#Read(), 2, "the flight and the flight masters")
    Hear(HELLO, "Tarn Hollow")
    game.pass(10)
    equal(Read(), {}, "it hears itself too")
end)

test("the flight that another says is known, with its name and since when", function()
    local ns = Start()
    game.taxi.party1 = true
    local member = ns.Roster.members[2]
    Hear("1 FLIGHT 27 26 35", "Aldric-Vey")
    equal({ ns.Flight:Get(member) }, { RUT_THERAN, AUBERDINE, "Rut'theran Village, Teldrassil", _G.GetTime() - 35 })
    equal({ ns.Flight:Get(ns.Roster.members[1]) }, {}, "it is not the one of the player")
    game.taxi.party1 = nil
    equal({ ns.Flight:Get(member) }, {}, "they are on the ground")
    game.taxi.party1 = true
    Hear("1 FLIGHT 0 0 0")
    equal({ ns.Flight:Get(member) }, {})
end)

test("where they took off from may not be known", function()
    local ns = Start()
    game.taxi.party1 = true
    Hear("1 FLIGHT 27 0 35")
    local to, from = ns.Flight:Get(ns.Roster.members[2])
    equal({ to, from }, { RUT_THERAN, nil })
end)

test("who left the group and comes back is asked again", function()
    local ns = Start(2)
    game.taxi.party1, game.taxi.party2 = true, true
    Hear("1 FLIGHT 27 26 35")
    game.party, game.names.party1 = 1, { "Mira", "Sol" }
    game.fire("GROUP_ROSTER_UPDATE")
    equal({ ns.Flight:Get(ns.Roster.members[2]) }, {}, "it is somebody else now")
    game.party, game.names.party2 = 2, { "Aldric", "Vey" }
    game.fire("GROUP_ROSTER_UPDATE")
    equal({ ns.Flight:Get(ns.Roster.members[3]) }, {})
end)

test("what makes no sense is ignored, and what was known stays", function()
    local ns = Start()
    game.taxi.party1 = true
    Hear("1 FLIGHT 27 26 35")
    local before = { ns.Flight:Get(ns.Roster.members[2]) }
    for _, text in ipairs({
        "",
        "1 FLIGHT",
        "1 FLIGHT 27 26",
        "1 FLIGHT 27 26 35 9",
        "1 FLIGHT 27 26 -5",
        "1 FLIGHT 27 26 1e3",
        "1 FLIGHT 27 26 3601",
        "1 FLIGHT 99999 26 35",
        "1 FLIGHT 27.5 26 35",
        "1 FLIGHT 27 26 35\n",
        "2 FLIGHT 0 0 0",
        "1 FLIGHT 0 0 " .. ("0"):rep(60),
        ("x"):rep(255),
        game.SECRET,
    }) do
        Hear(text)
        equal({ ns.Flight:Get(ns.Roster.members[2]) }, before, tostring(text))
    end
    Hear("1 FLIGHT 0 0 0", "Mira Sol")
    Hear("1 FLIGHT 0 0 0", game.SECRET)
    Hear("1 FLIGHT 0 0 0", SENDER, "WHISPER")
    Hear("1 FLIGHT 0 0 0", SENDER, game.SECRET)
    Hear("1 FLIGHT 0 0 0", SENDER, "PARTY", "Another")
    Hear("1 FLIGHT 0 0 0", SENDER, "PARTY", game.SECRET)
    equal({ ns.Flight:Get(ns.Roster.members[2]) }, before)
end)

test("who says anything has the addon, until they leave or disconnect", function()
    local ns = Start(2)
    local aldric, mira = ns.Roster.members[2], ns.Roster.members[3]
    local function Get()
        return { ns.Share:HasAddon(aldric), ns.Share:HasAddon(mira) }
    end
    equal(Get(), { false, false })
    equal(ns.Share:HearsAnybody(), false)
    Hear("2 SOMETHING")
    Hear("nonsense", "Mira Sol")
    equal(Get(), { false, false }, "another version does not understand this one")
    Hear(HELLO)
    Hear("1 FLIGHT 0 0 0", "Mira Sol")
    equal(Get(), { true, true })
    ns:SendMessage(ns.MESSAGES.STATUS_CHANGED, mira, "OFFLINE", "STOPPED")
    equal(Get(), { true, false })
    equal(ns.Share:HearsAnybody(), true)
    game.party = 0
    game.fire("GROUP_ROSTER_UPDATE")
    equal(Get(), { false, false })
    equal(ns.Share:HearsAnybody(), false)
end)

test("who says hello before the game tells their name has the addon too", function()
    local ns = Start()
    Hear(HELLO, "Mira Sol")
    game.party = 2
    game.fire("GROUP_ROSTER_UPDATE")
    equal(ns.Share:HasAddon(ns.Roster.members[3]), true)
end)

test("it is known whether what the player says reaches the group", function()
    for _, case in ipairs({ { false, true }, { true, false }, { "refused", false } }) do
        game.isMute = case[1]
        local ns = Start()
        equal(ns.Share:IsHeard(), false, "nothing was said yet")
        game.pass(10)
        equal(ns.Share:IsHeard(), case[2], tostring(case[1]))
        game.isMute = "refused"
        Hear(HELLO)
        game.pass(10)
        equal(ns.Share:IsHeard(), false)
    end
end)

test("nothing of what the others say is saved", function()
    Start()
    game.taxi.party1 = true
    _G.SlashCmdList.OMW("debug")
    Hear("1 FLIGHT 27 26 35")
    local function Look(value)
        if type(value) == "table" then
            for key, inner in pairs(value) do
                Look(key)
                Look(inner)
            end
        end
        equal(type(value) == "string" and value:find("Aldric") or nil, nil)
    end
    Look(_G.OMWDB)
end)

test("the gear is told again while somebody says nothing, who may have forgotten it and cannot ask", function()
    game.gear[1] = { 30, 40 }
    Start(2)
    game.pass(10)
    equal(Read(), { { "OMWParty", HELLO, "PARTY" }, { "OMWParty", "1 GEAR 75 0", "PARTY" } })
    Hear("1 GEAR 80 0")
    game.pass(120)
    local again = { "OMWParty", "1 GEAR 75 0", "PARTY" }
    equal(Read(), { again, again }, "once a minute, for the other one")
    Hear("1 GEAR 80 0", "Mira Sol")
    game.pass(120)
    equal(Read(), {}, "both can ask")
end)

test("alone nothing is said, and the group that comes is greeted though the player goes somewhere already", function()
    local ns = Start(0)
    ns.Roster:FollowPlayer(true)
    game.pass(20)
    equal({ #ns.Roster.members, Read() }, { 1, {} })
    game.party = 1
    game.fire("GROUP_ROSTER_UPDATE")
    game.pass(10)
    equal(Read()[1], { "OMWParty", HELLO, "PARTY" })
end)

--- What was sent since the last time of what the player chose.
local function ReadChoices()
    local choices = {}
    for _, message in ipairs(Read()) do
        choices[#choices + 1] = message[2]:match("^1 LEADS .*")
    end
    return choices
end

local DEADMINES, GOLDSHIRE_AREA = 799, 87

test("who leads the group says what they choose by hand, and that they took it back", function()
    game.activities[DEADMINES] = { fullName = "Deadmines", categoryID = 2 }
    game.isLeader = true
    local ns = Start()
    game.pass(10)
    equal(ReadChoices(), { "1 LEADS 0 0" }, "the others may remember something from before")
    ns.Destination:Choose(DEADMINES)
    game.pass(10)
    equal(ReadChoices(), { "1 LEADS 1 799" })
    ns.Destination:ChooseTown(GOLDSHIRE_AREA)
    game.pass(10)
    equal(ReadChoices(), { "1 LEADS 2 87" })
    Hear(HELLO)
    game.pass(10)
    equal(ReadChoices(), { "1 LEADS 2 87" }, "who arrives is told")
    ns.Destination:ChoosePlayer()
    game.pass(10)
    equal(ReadChoices(), { "1 LEADS 0 0" }, "the others cannot go to wherever the player is")
end)

test("who does not lead the group says nothing of what they choose, until they lead it", function()
    game.activities[DEADMINES] = { fullName = "Deadmines", categoryID = 2 }
    local ns = Start()
    ns.Destination:Choose(DEADMINES)
    Hear(HELLO)
    game.pass(10)
    equal(ReadChoices(), {})
    game.isLeader = true
    game.fire("PARTY_LEADER_CHANGED")
    game.pass(10)
    equal(ReadChoices(), { "1 LEADS 1 799" })
end)

test("the leader who does not share anything does not say what they choose", function()
    game.activities[DEADMINES] = { fullName = "Deadmines", categoryID = 2 }
    game.isLeader = true
    local ns = Start()
    ns.Options:Set("sharesWithGroup", false)
    game.pass(10)
    Read()
    ns.Destination:Choose(DEADMINES)
    game.pass(10)
    equal(Read(), {})
end)

local THEIRS = "1 MASTERS 26 27"

test("the flight masters of the player are told when they are new, and to who asks", function()
    Start()
    game.pass(10)
    Read()
    OpenMap()
    game.pass(10)
    equal(Read(), { { "OMWParty", THEIRS, "PARTY" } })
    OpenMap()
    game.pass(10)
    equal(Read(), {}, "they are the same")
    Hear(HELLO)
    game.pass(10)
    equal(Read(), { { "OMWParty", "1 FLIGHT 0 0 0", "PARTY" }, { "OMWParty", THEIRS, "PARTY" } })
    game.pass(120)
    equal(Read(), {}, "the other one can ask")
end)

test("they are told again while somebody says nothing, and never by who does not share", function()
    Start()
    OpenMap()
    game.pass(10)
    Read()
    game.pass(60)
    equal(Read(), { { "OMWParty", THEIRS, "PARTY" } })
    local ns = Start()
    ns.Options:Set("sharesWithGroup", false)
    game.pass(10)
    Read()
    OpenMap()
    game.pass(120)
    equal(Read(), {})
end)

test("the ones that another says are known, until they leave", function()
    local ns = Start()
    local member = ns.Roster.members[2]
    local function Get()
        local masters = ns.Flight:GetMasters(member)
        return masters and masters.key
    end
    equal(Get(), nil)
    Hear("1 MASTERS -6 2 27")
    equal(Get(), "-6 2 27")
    local before = ns.Flight:GetMasters(member)
    Hear("1 MASTERS 27 -6 2 99999")
    equal(ns.Flight:GetMasters(member) == before, true, "nothing is new, and one is not of the data")
    for _, text in ipairs({
        "1 MASTERS",
        "1 MASTERS ",
        "1 MASTERS 0",
        "1 MASTERS 99999",
        "1 MASTERS 2 6-",
        "1 MASTERS 2 --6",
        "1 MASTERS 2 - 6",
        "1 MASTERS 2 1e1",
        "1 MASTERS 2 6.5",
        "1 MASTERS 2 6\n",
        "2 MASTERS 2 6",
        "1 MASTERS 2" .. (" 6"):rep(130),
    }) do
        Hear(text)
        equal(Get(), "-6 2 27", text)
    end
    Hear("1 BYE")
    equal(Get(), nil)
    Hear("1 MASTERS 2")
    ns:SendMessage(ns.MESSAGES.STATUS_CHANGED, member, "OFFLINE", "STOPPED")
    equal(Get(), nil)
end)

test("all the ones of a faction fit in a message", function()
    for _, faction in ipairs({ "Alliance", "Horde" }) do
        game.factions.player = faction
        local ns = Start()
        game.pass(10)
        Read()
        game.flights = {}
        for number = 1, 100 do
            game.flights[number] = { nodeID = number, name = "?", slotIndex = number, state = 2 }
        end
        game.fire("TAXIMAP_OPENED", 1)
        game.pass(10)
        local sent = Read()
        equal({ #sent, #sent[1][2] > 100, #sent[1][2] <= 255 }, { 1, true, true }, sent[1][2])
        Hear(sent[1][2])
        equal(ns.Flight:GetMasters(ns.Roster.members[2]).count, 0)
    end
end)
