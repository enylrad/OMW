--[[----------------------------------------------------------------------------
    OMW? - GuideStrip
    What the panel has under the name of the dungeon: the next step of the way of
    the player, how far it is, and the arrow that points to it. A click on it tells
    the whole way.

    In a flight or on a boat there is nothing to turn to, so an icon is there and
    not the arrow. Near a door that is only known roughly there is no arrow either:
    it would send the player to the wrong side of a hill.
------------------------------------------------------------------------------]]

local _, ns = ...
local L, Theme, Arrow, Row = ns.L, ns.Theme, ns.Arrow, ns.Row

local GuideStrip = {}
ns.GuideStrip = GuideStrip

local HEIGHT = 48
local MARGIN = 6 -- under it
local ARROW_SIZE = 58 -- lying down it is about half as high, and it has room to turn
local ARROW_MARGIN = 2 -- at both sides
local ICON_SIZE = 30
local TEXT_LEFT = ARROW_MARGIN + ARROW_SIZE + ARROW_MARGIN
local TEXT_MARGIN = 9 -- over the first line and under the second one
local BACKGROUND_ALPHA = 0.4

local SECONDS_PER_MINUTE = 60

-- A distance changes all the time. It is told in steps of so many yards, and in bigger ones from far.
local NEAR_STEP, FAR_STEP = 5, 10
local FAR_YARDS = 50

local DONE_MARK = "|A:" .. Theme.CHECK .. ":12:12|a "

-- What the state of the player is while something carries them.
local RIDING_STATES = { FLIGHT = "FLYING", BOAT = "ON_BOAT", ZEPPELIN = "ON_ZEPPELIN" }

-- The icon of each step that is not on foot, before getting on: the one of a state.
local ICONS = {
    FLIGHT = "AT_FLIGHT_MASTER",
    BOAT = "AT_DOCK",
    ZEPPELIN = "AT_ZEPPELIN",
    TRAM = "MOVING",
    PORTAL = "TELEPORTING",
    TELEPORT = "TELEPORTING",
}

local HAS_TO_WAIT = { BOAT = true, ZEPPELIN = true }

--------------------------------------------------------------------------------
-- The words
--------------------------------------------------------------------------------

--- The name of where a step ends. Of a flight master, "Auberdine, Darkshore", the first part is enough.
local function GetPlaceName(step)
    if step.stop == "DOOR" then
        return ns.Destination.name
    end
    local master = step.point.taxiNode and ns.Flight:GetMasterName(step.point.taxiNode)
    return master and (master:match("^[^,]+") or master) or ns.Client:GetZoneName(ns.World:GetZone(step.land)) or ""
end

--- What there is to do in a step, in a few words.
local function DescribeStep(step)
    if step.kind ~= "WALK" then
        return L["GUIDE_RIDE_" .. step.kind]:format(GetPlaceName(step))
    elseif step.stop == "PASS" then
        return L["GUIDE_STOP_PASS"]:format(GetPlaceName(step))
    end
    return L["GUIDE_STOP_" .. step.stop]
end

--- A distance in yards as it is told, in whole steps.
local function RoundYards(yards)
    local size = yards > FAR_YARDS and FAR_STEP or NEAR_STEP
    return math.max(1, math.floor(yards / size + 0.5)) * size
end

--- What there is under a step that is not on foot: what comes next, or what to do to get on.
local function DescribeRide(step, following)
    if ns.Status:Get(ns.Roster.members[1]) == RIDING_STATES[step.kind] then
        return L["GUIDE_THEN"]:format(DescribeStep(following)), RIDING_STATES[step.kind]
    end
    return L[HAS_TO_WAIT[step.kind] and "GUIDE_WAIT" or "GUIDE_TAKE"], ICONS[step.kind]
end

--- About how long a step takes. The words say that it is not exact.
local function DescribeSeconds(seconds)
    return seconds and L["GUIDE_MINUTES"]:format(math.max(1, math.floor(seconds / SECONDS_PER_MINUTE + 0.5))) or ""
end

--- Tells beside the strip the whole way: what is done, what is now and what comes next.
local function ShowWay(strip)
    local steps, current, left = ns.Guide:GetWay()
    GameTooltip:SetOwner(strip, "ANCHOR_RIGHT")
    GameTooltip:SetText(L["GUIDE_WAY"], unpack(Theme.WHITE))
    for i, step in ipairs(steps) do
        local isDone = i < current
        local red, green, blue = unpack(isDone and Theme.MUTED or i == current and Theme.GOLD or Theme.WHITE)
        local mark = isDone and DONE_MARK or i .. ". "
        local seconds = i == current and left or step.seconds
        local time = isDone and "" or DescribeSeconds(seconds)
        GameTooltip:AddDoubleLine(mark .. DescribeStep(step), time, red, green, blue, red, green, blue)
    end
    GameTooltip:Show()
end

--------------------------------------------------------------------------------
-- The strip
--------------------------------------------------------------------------------

--- Shows an icon in the place of the arrow, or the arrow without one.
--- @param state string|nil the state whose icon it is
local function SetIcon(strip, state)
    strip.icon:SetShown(state ~= nil)
    if state then
        Row.SetIcon(strip, state, false)
        Arrow.SetShown(strip.arrow, false)
    end
end

--- Says the walk of now and how far it is, if it is not what is written already.
--- @param yards number|nil as they are told
--- @param isClose boolean true if the door is near and nobody knows well where
local function SayWalk(strip, yards, isClose)
    if yards == strip.yards and isClose == strip.isClose then
        return
    end
    strip.yards, strip.isClose = yards, isClose
    local distance = yards and not isClose and L["GUIDE_DISTANCE"]:format(yards)
    strip.title:SetText(isClose and L["GUIDE_CLOSE"] or DescribeStep(strip.walk))
    strip.detail:SetText(distance and L["GUIDE_PLACE"]:format(distance, strip.name) or strip.name)
end

--- Points to the step and says how far it is, on each frame of the game. Only while it is a walk.
local function Follow(strip, elapsed)
    if not strip.walk then
        return
    end
    local bearing, yards = ns.Guide:GetDirection()
    local facing = ns.Client:GetFacing()
    SayWalk(strip, yards and RoundYards(yards), yards ~= nil and bearing == nil)
    if bearing and facing then
        SetIcon(strip, nil)
        Arrow.SetShown(strip.arrow, true)
        Arrow.Turn(strip.arrow, bearing - facing, elapsed)
    else
        SetIcon(strip, "ON_THE_WAY")
    end
end

--- Makes the leather of the window a little darker, inside of a thin border.
local function AddBackground(strip)
    local shade = strip:CreateTexture(nil, "BACKGROUND")
    shade:SetColorTexture(0, 0, 0, BACKGROUND_ALPHA)
    shade:SetAllPoints()
    local function AddEdge(from, to, setLength)
        local edge = strip:CreateTexture(nil, "BORDER")
        edge:SetColorTexture(unpack(Theme.BRONZE))
        edge:SetPoint(from)
        edge:SetPoint(to)
        edge[setLength](edge, Theme.BORDER_WIDTH)
    end
    AddEdge("TOPLEFT", "TOPRIGHT", "SetHeight")
    AddEdge("BOTTOMLEFT", "BOTTOMRIGHT", "SetHeight")
    AddEdge("TOPLEFT", "BOTTOMLEFT", "SetWidth")
    AddEdge("TOPRIGHT", "BOTTOMRIGHT", "SetWidth")
end

--- Creates the strip, hidden and without a place.
--- @param window table the panel, which the strip drags
function GuideStrip.Create(window)
    local strip = CreateFrame("Button", nil, window)
    strip:Hide()
    strip:SetHeight(HEIGHT)
    AddBackground(strip)
    strip.arrow = Arrow.Create(strip, ARROW_SIZE)
    strip.arrow:SetPoint("LEFT", ARROW_MARGIN, 0)
    strip.icon = strip:CreateTexture(nil, "ARTWORK")
    strip.icon:SetTexture(Theme.STATE_ICONS)
    strip.icon:SetSize(ICON_SIZE, ICON_SIZE)
    strip.icon:SetPoint("CENTER", strip.arrow, "CENTER")
    strip.title = Row.CreateText(strip)
    strip.title:SetPoint("TOPLEFT", TEXT_LEFT, -TEXT_MARGIN)
    strip.title:SetPoint("TOPRIGHT", -Row.MARGIN, -TEXT_MARGIN)
    strip.title:SetTextColor(unpack(Theme.GOLD))
    strip.detail = Row.CreateText(strip, "GameFontHighlightSmall")
    strip.detail:SetPoint("BOTTOMLEFT", TEXT_LEFT, TEXT_MARGIN)
    strip.detail:SetPoint("BOTTOMRIGHT", -Row.MARGIN, TEXT_MARGIN)
    Row.LetDrag(strip, window)
    strip:SetScript("OnClick", function()
        strip.isTelling = not strip.isTelling
        if strip.isTelling then
            ShowWay(strip)
        else
            GameTooltip:Hide()
        end
    end)
    local function StopTelling()
        if strip.isTelling then
            strip.isTelling = false
            GameTooltip:Hide()
        end
    end
    strip:SetScript("OnLeave", StopTelling)
    strip:SetScript("OnHide", StopTelling)
    strip:SetScript("OnUpdate", Follow)
    return strip
end

--- Says the step where the player is now, or hides the strip if there is no way to tell.
--- @return number height what it takes, with its margin
function GuideStrip.Fill(strip)
    local steps, current = ns.Guide:GetWay()
    strip:SetShown(steps ~= nil)
    if not steps then
        return 0
    end
    local step = steps[current]
    strip.walk = step and step.kind == "WALK" and step or nil
    if strip.walk then
        strip.name, strip.isClose = GetPlaceName(step), nil -- so that it is written again
        Follow(strip, 0)
    elseif step then
        local text, icon = DescribeRide(step, steps[current + 1])
        strip.title:SetText(DescribeStep(step))
        strip.detail:SetText(text)
        SetIcon(strip, icon)
    else
        strip.title:SetText(L["GUIDE_ARRIVED"])
        strip.detail:SetText(L["STATE_AT_DOOR"])
        SetIcon(strip, "AT_DOOR")
    end
    if strip.isTelling then
        ShowWay(strip)
    end
    return HEIGHT + MARGIN
end
