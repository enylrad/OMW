--[[----------------------------------------------------------------------------
    OMW? - Probe (developer tool, never packaged)
    /omw probe

    Asks the game what it answers, because no document says it for sure. Each
    command prints a line in the chat and saves its report in OMWDB.dev, which
    the game writes to the disk on /reload.

    A report never holds a name of a player, or anything somebody typed but the
    label given with the command. Numbers, true and false are kept. A text is
    kept only where it can only be the name of a place or a word of the client;
    of any other one, only its length.
------------------------------------------------------------------------------]]

local _, ns = ...

local MAX_REPORTS = 40
local MAX_MARKS = 100
local WATCH_SECONDS, MAX_WATCH_SECONDS = 60, 600

local SECRET, MISSING, FAILED, NOTHING = "<secret>", "<missing>", "<error>", "<nil>"

local HEARTHSTONE = 6948 -- item
local FREQUENT_FLIER = 1225490 -- the spell that makes its owner fly faster
local WORLD, KALIMDOR, EASTERN_KINGDOMS = 947, 1414, 1415 -- maps
local MAX_PARTY = 4 -- the others in a group of five
local DOOR_RADIUS = 40 -- yards around a mark, for who waits beside the door
local SPEED_SECONDS = 20 -- the time a shown speed is measured over
local LAST_RESTRICTION = 5 -- of Enum.AddOnRestrictionType, which starts at 0

--------------------------------------------------------------------------------
-- Reading
--------------------------------------------------------------------------------

--- What a report keeps of a value.
local function Describe(value, isPublicText)
    if ns.IsSecret(value) then
        return SECRET
    end
    local kind = type(value)
    if kind == "number" or kind == "boolean" then
        return value
    elseif kind == "string" then
        return isPublicText and value or ("<text:%d>"):format(#value)
    end
    return kind == "nil" and NOTHING or ("<%s>"):format(kind)
end

--- The value behind a path such as "C_Map.GetMapInfo", or nil.
local function Resolve(path)
    local value = _G
    for part in path:gmatch("[^%.]+") do
        value = type(value) == "table" and value[part] or nil
    end
    return value
end

local function DescribeAll(isPublicText, ok, ...)
    if not ok then
        return FAILED
    end
    local count = select("#", ...)
    if count <= 1 then
        return Describe((...), isPublicText)
    end
    local values = {}
    for i = 1, count do
        values[i] = Describe((select(i, ...)), isPublicText)
    end
    return values
end

--- Calls a function of the game and gives what a report keeps of its answer.
local function Answer(isPublicText, path, ...)
    local call = Resolve(path)
    return call == nil and MISSING or DescribeAll(isPublicText, pcall(call, ...))
end

--- Calls a function of the game and writes its answer in the report, under the call itself.
local function Read(report, isPublicText, path, ...)
    local arguments = {}
    for i = 1, select("#", ...) do
        arguments[i] = tostring((select(i, ...)))
    end
    local key = ("%s(%s)"):format(path, table.concat(arguments, ","))
    report[key] = Answer(isPublicText, path, ...)
end

--- Calls a function that gives a list, and writes the fields asked for of each thing in it. `fields` says which ones
--- are the name of a place.
local function ReadList(report, fields, path, map)
    local key = ("%s(%d)"):format(path, map)
    local call = Resolve(path)
    if call == nil then
        report[key] = MISSING
        return
    end
    local ok, list = pcall(call, map)
    if not ok or type(list) ~= "table" then
        report[key] = ok and Describe(list) or FAILED
        return
    end
    local rows = {}
    for i, item in ipairs(list) do
        local row = {}
        for field, isPlace in pairs(fields) do
            row[field] = Describe(item[field], isPlace)
        end
        if item.position then
            row.x, row.y = Describe(item.position.x), Describe(item.position.y)
        end
        rows[i] = row
    end
    report[key] = rows
end

--------------------------------------------------------------------------------
-- What to ask
--------------------------------------------------------------------------------

local questions = {}

--- The client, and what it hides from addons right now.
function questions.env(report)
    Read(report, true, "GetBuildInfo")
    Read(report, true, "GetLocale")
    Read(report, true, "IsInInstance")
    for restriction = 0, LAST_RESTRICTION do
        Read(report, false, "C_RestrictedActions.GetAddOnRestrictionState", restriction)
    end
    Read(report, false, "C_Secrets.HasSecretRestrictions")
    Read(report, false, "C_Secrets.ShouldUnitStatsBeSecret")
    Read(report, false, "C_Secrets.ShouldUnitIdentityBeSecret", "player")
    Read(report, false, "C_ChatInfo.InChatMessagingLockdown")
    Read(report, false, "C_ChatInfo.AreOutgoingAddonChatMessagesRestricted")
    for _, name in ipairs({ "Combat", "Encounter", "Map", "Chat" }) do
        Read(report, true, "C_CVar.GetCVar", ("addon%sRestrictionsForced"):format(name))
    end
    local rule = Resolve("Enum.GameRule.IngameWhoListDisabled")
    if rule then
        Read(report, false, "C_GameRules.IsGameRuleActive", rule)
    else
        report["Enum.GameRule.IngameWhoListDisabled"] = MISSING
    end
end

--- Where the map says that a unit is, in yards, to compare it with its position.
local function ReadMapPosition(report, unit)
    local key = ("yardsFromMap(%s)"):format(unit)
    local map = ns.Client:GetZone(unit)
    local position = map and C_Map.GetPlayerMapPosition(map, unit)
    if not position or ns.IsSecret(position.x) then
        report[key] = position and SECRET or NOTHING
        return
    end
    local continent, yards = C_Map.GetWorldPosFromMapPos(map, position)
    report[key] = yards and { Describe(continent), Describe(yards.x), Describe(yards.y) } or NOTHING
end

--- The character: where it is, how fast it goes and how it can travel.
function questions.self(report)
    Read(report, true, "UnitFactionGroup", "player")
    Read(report, false, "UnitLevel", "player")
    Read(report, false, "UnitPosition", "player")
    Read(report, false, "C_Map.GetBestMapForUnit", "player")
    ReadMapPosition(report, "player")
    Read(report, false, "GetUnitSpeed", "player")
    Read(report, false, "IsMounted")
    Read(report, false, "UnitOnTaxi", "player")
    Read(report, true, "GetBindLocation")
    Read(report, false, "C_Container.GetItemCooldown", HEARTHSTONE)
    Read(report, false, "C_SpellBook.IsSpellKnown", FREQUENT_FLIER)
end

--- The flight masters. Asked again in front of one, it tells if the game knows from afar which ones were discovered.
function questions.taxi(report)
    Read(report, false, "GetTaxiMapID")
    for _, map in ipairs({ KALIMDOR, EASTERN_KINGDOMS }) do
        local known = { nodeID = false, name = true, faction = false, isUndiscovered = false }
        ReadList(report, known, "C_TaxiMap.GetTaxiNodesForMap", map)
        ReadList(report, { nodeID = false, state = false }, "C_TaxiMap.GetAllTaxiNodes", map)
    end
end

--- The entrances of dungeons that the game itself shows on its maps.
function questions.entrances(report)
    local fields = { name = true, areaPoiID = false, journalInstanceID = false }
    for _, continent in ipairs({ WORLD, KALIMDOR, EASTERN_KINGDOMS }) do
        for _, zone in ipairs(C_Map.GetMapChildrenInfo(continent) or {}) do
            ReadList(report, fields, "C_EncounterJournal.GetDungeonEntrancesForMap", zone.mapID)
            ReadList(report, { linkedUiMapID = false }, "C_Map.GetMapLinksForMap", zone.mapID)
        end
    end
end

--- The player and the others of the group, as the names the game gives to their place in it: "party1", never who it is.
local function GetGroup()
    local units = { "player" }
    for i = 1, MAX_PARTY do
        local unit = "party" .. i
        if UnitExists(unit) then
            units[#units + 1] = unit
        end
    end
    if #units == 1 then
        ns:Print("probe: you are in no group, so this only says something of you.")
    end
    return units
end

--- Everything that the game may say of each one in the group.
function questions.party(report)
    for _, unit in ipairs(GetGroup()) do
        Read(report, false, "UnitIsConnected", unit)
        Read(report, false, "UnitIsDeadOrGhost", unit)
        Read(report, false, "UnitPosition", unit)
        Read(report, false, "C_Map.GetBestMapForUnit", unit)
        ReadMapPosition(report, unit)
        Read(report, false, "UnitOnTaxi", unit)
        Read(report, false, "GetUnitSpeed", unit)
        Read(report, false, "UnitDistanceSquared", unit)
        Read(report, false, "UnitIsVisible", unit)
        Read(report, false, "UnitPhaseReason", unit)
        Read(report, false, "C_IncomingSummon.IncomingSummonStatus", unit)
        Read(report, false, "UnitLevel", unit)
        Read(report, false, "UnitClass", unit)
        Read(report, false, "UnitRace", unit)
    end
    for i = 1, GetNumGroupMembers() do
        Read(report, false, "GetRaidRosterInfo", i) -- its order is not the one of the units
    end
end

--------------------------------------------------------------------------------
-- Reports
--------------------------------------------------------------------------------

--- Adds up the values of a report, all of them and the ones that say why there is none.
local function Count(value, totals)
    if type(value) == "table" then
        for _, item in pairs(value) do
            Count(item, totals)
        end
        return totals
    end
    totals.all = totals.all + 1
    totals[value] = (totals[value] or 0) + 1
    return totals
end

--- What the probe has saved. It does not exist until the probe is used.
local function Saved()
    return ns.Database:Section("dev", { probe = {}, marks = {} })
end

--- Saves a report, and forgets the oldest one when there are too many.
local function Save(question, label, answers)
    local reports = Saved().probe
    reports[#reports + 1] = { question = question, label = label, at = time(), answers = answers }
    if #reports > MAX_REPORTS then
        table.remove(reports, 1)
    end
end

--- @param question string a name of `questions`
--- @param label string where or how it was asked, such as "inside"
local function Ask(question, label)
    local answers = {}
    local ok, problem = pcall(questions[question], answers)
    if not ok then
        answers.stopped = FAILED
        geterrorhandler()(problem)
    end
    Save(question, label, answers)
    local totals = Count(answers, { all = 0 })
    ns:Print(
        ("probe %s: %d values, %d nil, %d secret, %d missing, %d errors."):format(
            question,
            totals.all,
            totals[NOTHING] or 0,
            totals[SECRET] or 0,
            totals[MISSING] or 0,
            totals[FAILED] or 0
        )
    )
end

--------------------------------------------------------------------------------
-- Watching
--------------------------------------------------------------------------------

local WATCHED = { "UnitPosition", "C_Map.GetBestMapForUnit", "GetUnitSpeed", "UnitOnTaxi", "UnitIsConnected" }

--- What the game says of a unit right now, in one line: an answer after another, in the order of WATCHED.
local function Observe(unit)
    local answers = {}
    for i, path in ipairs(WATCHED) do
        local answer = Answer(false, path, unit)
        local values = type(answer) == "table" and answer or { answer }
        for j, value in ipairs(values) do
            values[j] = tostring(value)
        end
        answers[i] = table.concat(values, ",")
    end
    return table.concat(answers, " ")
end

local watching -- the timer of the watch that is going on, or nil

--- Looks at the group once a second, and saves a line only when something changed. The time between two lines tells how
--- often the game knows more of somebody. The report is saved from the start, so a /reload in the middle keeps it.
local function Watch(seconds, label)
    if watching then
        watching:Cancel()
    end
    local units = GetGroup()
    local lines, last = {}, {}
    for _, unit in ipairs(units) do
        lines[unit] = {}
    end
    Save("watch", label, { order = table.concat(WATCHED, " "), lines = lines })

    local passed = 0
    local function Look()
        for _, unit in ipairs(units) do
            local seen = Observe(unit)
            if seen ~= last[unit] then
                last[unit] = seen
                table.insert(lines[unit], ("%d %s"):format(passed, seen))
            end
        end
        passed = passed + 1
        if passed <= seconds then
            return
        end
        watching = nil
        for _, unit in ipairs(units) do
            ns:Print(("watch: %s changed %d times in %d seconds."):format(unit, #lines[unit] - 1, seconds))
        end
    end
    Look()
    watching = C_Timer.NewTicker(1, Look, seconds)
    ns:Print(("watch: looking for %d seconds."):format(seconds))
end

--------------------------------------------------------------------------------
-- Doors
--------------------------------------------------------------------------------

--- Makes the marks the doors that the group goes to: all of them, or the ones of a dungeon. Returns how many.
local function UseMarks(activity)
    local doors, dungeons, last = {}, 0, nil
    for _, mark in ipairs(ns.Database.db.dev and Saved().marks or {}) do
        if not activity or mark.activity == activity then
            if mark.activity ~= last then
                dungeons, last = dungeons + 1, mark.activity
            end
            doors[#doors + 1] = {
                north = mark.north,
                west = mark.west,
                continent = mark.continent,
                land = ns.World:GetLand(mark.zone, mark.north, mark.west),
                radius = DOOR_RADIUS,
                isMeasured = true,
            }
        end
    end
    local info = dungeons == 1 and Resolve("C_LFGList.GetActivityInfoTable")
    info = info and info(last)
    ns.Status:SetDoors(doors, info and info.fullName or nil)
    ns.Estimate:SetDoors(doors)
    return #doors
end

-- Until the addon reads the destination of the group, it is any dungeon with a mark.
ns:NewModule("Probe").OnLogin = function()
    UseMarks()
end

--- Saves where the player stands as a door of a dungeon. The same door is saved once, the last time.
local function Mark(activity, door)
    local info = activity and C_LFGList.GetActivityInfoTable(activity)
    if not info then
        ns:Print("mark: that is not the number of an activity, such as 799 for Deadmines.")
        return
    end
    local north, west, continent = ns.Client:GetPosition("player")
    if not north then
        ns:Print("mark: the game does not say where you are.")
        return
    end
    local marks = Saved().marks
    for i = #marks, 1, -1 do
        if marks[i].activity == activity and marks[i].door == door then
            table.remove(marks, i)
        end
    end
    if #marks >= MAX_MARKS then
        ns:Print("mark: there is no room for more.")
        return
    end
    marks[#marks + 1] = {
        activity = activity,
        door = door,
        north = north,
        west = west,
        continent = continent,
        zone = ns.Client:GetZone("player"),
        at = time(),
    }
    UseMarks()
    ns:Print(("mark: %s, door %s, at %.1f, %.1f."):format(info.fullName, door, north, west))
end

--------------------------------------------------------------------------------
-- States
--------------------------------------------------------------------------------

local isTelling = false -- true to say every change of state in the chat

local function DescribeEstimate(member)
    local soonest, latest = ns.Estimate:Get(member)
    if not soonest then
        return "no estimate"
    end
    return latest and ("%d-%d min"):format(soonest, latest) or ("%d+ min"):format(soonest)
end

--- One line for the chat, which is not saved: who, their state, how fast they go and how long they need.
local function DescribeMember(member, state)
    local speed = ns.Sampler:GetSpeed(member, SPEED_SECONDS)
    local who = member.isPlayer and "you" or member.key
    speed = speed and ("%.1f yd/s"):format(speed) or "speed unknown"
    return ("%s: %s, %s, %s"):format(who, state or "none", speed, DescribeEstimate(member))
end

--- Shows the state of each one in the group, and says every change from then on. "off" ends it.
local function ShowStates(choice)
    isTelling = choice ~= "off"
    if not isTelling then
        ns:Print("status: the changes are not told any more.")
        return
    end
    ns:Print(("status: %d doors. Telling every change until probe status off."):format(UseMarks(tonumber(choice))))
    if ns.Sampler.isBlind then
        ns:Print("status: the game does not say where you are, so nothing changes.")
    end
    for _, member in ipairs(ns.Roster.members) do
        ns:Print(DescribeMember(member, ns.Status:Get(member)))
    end
end

ns:RegisterMessage(ns.MESSAGES.STATUS_CHANGED, function(_, member, state)
    if isTelling then
        ns:Print(DescribeMember(member, state))
    end
end)

--------------------------------------------------------------------------------
-- Messages between addons
--------------------------------------------------------------------------------

-- They are not chat: only another addon that waits for them hears them. Both players run the command, and then each one
-- sends and listens. Nobody answers, so nothing is sent without somebody typing it.

local PREFIX = "OMWProbe" -- what tells these messages from the ones of other addons
local COMMS_SECONDS = 60
local CHANNEL_GROUP, CHANNEL_RAID, CHANNEL_WHISPER = "PARTY", "RAID", "WHISPER"
local ALL_WAYS = "^[%l ]+$" -- the text of a message is the way it was sent, such as "timer whisper space"

local exchange -- { sent, heard }, what the one that is going on has counted, or nil
local isListening = false

local function Add(counts, key)
    counts[key] = (counts[key] or 0) + 1
end

--- Sends one message, and counts what the game answered: 0 is accepted, and 11 that addons may not talk now. The rest
--- are in Enum.SendAddonMessageResult.
local function Send(way, channel, target)
    local answer = Answer(false, "C_ChatInfo.SendAddonMessage", PREFIX, way, channel, target)
    exchange.sent[way] = exchange.sent[way] or {}
    Add(exchange.sent[way], answer)
end

--- The ways to talk to the group, as a list of { way, channel, target }. The names are only in the memory.
local function GetWays()
    local ways = { { "group", CHANNEL_GROUP }, { "raid", CHANNEL_RAID } }
    for i = 1, MAX_PARTY do
        local key = ns.Names:GetUnitKey("party" .. i)
        if key then
            ways[#ways + 1] = { "whisper space", CHANNEL_WHISPER, key }
            ways[#ways + 1] = { "whisper hyphen", CHANNEL_WHISPER, (key:gsub(" ", "-")) }
        end
    end
    return ways
end

--- How the game writes the name of who sent a message, without the name: "x x" or "x-x".
local function GetShape(name)
    if ns.IsSecret(name) then
        return SECRET
    end
    return type(name) == "string" and name:gsub("[^%s%-]+", "x") or Describe(name)
end

local function OnMessage(_, prefix, text, channel, sender)
    if not exchange or not ns.IsSecret(prefix) and prefix ~= PREFIX then
        return
    end
    local isHidden = ns.IsSecret(prefix) or ns.IsSecret(text)
    local way = isHidden and SECRET or text:match(ALL_WAYS) or Describe(text)
    local who = ns.Names:GetKey(sender)
    who = not who and "unknown" or who == ns.Names:GetUnitKey("player") and "me" or "others"
    Add(exchange.heard, ("%s by %s from %s as %s"):format(way, Describe(channel, true), who, GetShape(sender)))
end

local function PrintCounts(title, counts)
    local lines = {}
    for key, count in pairs(counts) do
        lines[#lines + 1] = ("%s %s: %d"):format(title, tostring(key), count)
    end
    table.sort(lines)
    for _, line in ipairs(lines) do
        ns:Print(line)
    end
    return #lines
end

local function EndExchange()
    for way, answers in pairs(exchange.sent) do
        PrintCounts(("comms: sent %s, answer"):format(way), answers)
    end
    if PrintCounts("comms: heard", exchange.heard) == 0 then
        ns:Print("comms: heard nothing, not even yourself.")
    end
    exchange = nil
end

--- Sends a message each second for a minute, each time in another way, and listens to the ones of the others. The first
--- ones go from the command itself, because the game may not let a timer do the same.
local function Exchange(label)
    if exchange then
        ns:Print("comms: it is still going on.")
        return
    end
    local answers = { sent = {}, heard = {} }
    Read(answers, false, "C_ChatInfo.RegisterAddonMessagePrefix", PREFIX)
    Read(answers, false, "C_ChatInfo.InChatMessagingLockdown")
    Read(answers, false, "C_ChatInfo.AreOutgoingAddonChatMessagesRestricted")
    Read(answers, false, "C_RestrictedActions.GetAddOnRestrictionState", LAST_RESTRICTION)
    Read(answers, true, "IsInInstance")
    Save("comms", label, answers) -- from the start, so a /reload in the middle keeps it
    exchange = answers
    if not isListening then
        isListening = ns:RegisterEvent("CHAT_MSG_ADDON", OnMessage)
    end

    local ways, passed = GetWays(), 0
    for _, way in ipairs(ways) do
        Send("typed " .. way[1], way[2], way[3])
    end
    C_Timer.NewTicker(1, function()
        passed = passed + 1
        if passed < COMMS_SECONDS then
            local way = ways[passed % #ways + 1]
            Send("timer " .. way[1], way[2], way[3])
        else
            EndExchange()
        end
    end, COMMS_SECONDS)
    ns:Print(("comms: talking to the group for %d seconds. The others have to type it too."):format(COMMS_SECONDS))
end

--------------------------------------------------------------------------------
-- Commands
--------------------------------------------------------------------------------

local ALONE = { "env", "self", "taxi", "entrances" } -- what "all" asks, in order

function ns.commands.probe(input)
    local command, first, second = input:match("^(%l*) ?(%w*) ?(%w*)$")
    if command == "mark" then
        Mark(tonumber(first), second ~= "" and second or "main")
    elseif command == "status" then
        ShowStates(first)
    elseif command == "watch" then
        local seconds = tonumber(first)
        Watch(math.min(math.max(seconds or WATCH_SECONDS, 1), MAX_WATCH_SECONDS), seconds and second or first)
    elseif command == "comms" then
        Exchange(first)
    elseif command == "all" then
        for _, question in ipairs(ALONE) do
            Ask(question, first)
        end
    elseif questions[command] then
        Ask(command, first)
    else
        ns:Print("probe env | self | taxi | entrances | all | party | comms [label]")
        ns:Print("probe watch [seconds] [label] | mark <activity> [door] | status [activity or off]")
    end
end
