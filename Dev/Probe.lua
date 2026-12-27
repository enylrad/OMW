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

local MAX_REPORTS = 20
local MAX_MARKS = 100

local SECRET, MISSING, FAILED, NOTHING = "<secret>", "<missing>", "<error>", "<nil>"

local HEARTHSTONE = 6948 -- item
local FREQUENT_FLIER = 1225490 -- the spell that makes its owner fly faster
local WORLD, KALIMDOR, EASTERN_KINGDOMS = 947, 1414, 1415 -- maps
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

--- Calls a function of the game and writes its answer in the report, under the call itself.
local function Read(report, isPublicText, path, ...)
    local arguments = {}
    for i = 1, select("#", ...) do
        arguments[i] = tostring((select(i, ...)))
    end
    local key = ("%s(%s)"):format(path, table.concat(arguments, ","))
    local call = Resolve(path)
    report[key] = call == nil and MISSING or DescribeAll(isPublicText, pcall(call, ...))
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

--- Where the map says that the player is, in yards, to learn the order of the axes.
local function ReadMapPosition(report)
    local map = ns.Client:GetZone("player")
    local position = map and C_Map.GetPlayerMapPosition(map, "player")
    if not position or ns.IsSecret(position.x) then
        report.yardsFromMap = position and SECRET or NOTHING
        return
    end
    local continent, yards = C_Map.GetWorldPosFromMapPos(map, position)
    report.yardsFromMap = yards and { Describe(continent), Describe(yards.x), Describe(yards.y) } or NOTHING
end

--- The character: where it is, how fast it goes and how it can travel.
function questions.self(report)
    Read(report, true, "UnitFactionGroup", "player")
    Read(report, false, "UnitLevel", "player")
    Read(report, false, "UnitPosition", "player")
    Read(report, false, "C_Map.GetBestMapForUnit", "player")
    ReadMapPosition(report)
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

--- @param question string a name of `questions`
--- @param label string where or how it was asked, such as "inside"
local function Ask(question, label)
    local answers = {}
    local ok, problem = pcall(questions[question], answers)
    if not ok then
        answers.stopped = FAILED
        geterrorhandler()(problem)
    end
    local reports = Saved().probe
    reports[#reports + 1] = { question = question, label = label, at = time(), answers = answers }
    if #reports > MAX_REPORTS then
        table.remove(reports, 1)
    end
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
    ns:Print(("mark: %s, door %s, at %.1f, %.1f."):format(info.fullName, door, north, west))
end

--------------------------------------------------------------------------------
-- Commands
--------------------------------------------------------------------------------

local ALONE = { "env", "self", "taxi", "entrances" } -- what "all" asks, in order

function ns.commands.probe(input)
    local command, first, second = input:match("^(%l*) ?(%w*) ?(%w*)$")
    if command == "mark" then
        Mark(tonumber(first), second ~= "" and second or "main")
    elseif command == "all" then
        for _, question in ipairs(ALONE) do
            Ask(question, first)
        end
    elseif questions[command] then
        Ask(command, first)
    else
        ns:Print("probe env | self | taxi | entrances | all [label], or probe mark <activity> [door]")
    end
end
