--[[----------------------------------------------------------------------------
    OMW? - GuideStrip
    What the panel has under the name of the dungeon: the next step of the way of
    the player, how far it is, and the arrow that points to it. A click on it tells
    the whole way.

    In a flight or on a boat there is nothing to turn to, so an icon is there and
    not the arrow. Near a door that is only known roughly there is no arrow either:
    it would send the player to the wrong side of a hill.

    Its button lets the arrow loose, with the same words: see UI/LooseArrow.lua.
    What both have is called here a sign.
------------------------------------------------------------------------------]]

local _, ns = ...
local L, Theme, Arrow, Row = ns.L, ns.Theme, ns.Arrow, ns.Row

local GuideStrip = {}
ns.GuideStrip = GuideStrip

local HEIGHT = 48
local MARGIN = 6 -- under it
local ARROW_SIZE = Row.TEXT_LEFT -- it takes what the icon of a line and its margins do, and is over it
local ICON_SHARE = 0.62 -- how big an icon is in the place of the arrow. In the panel, as the ones of the group
local TEXT_MARGIN = 9 -- over the first line and under the second one
local BACKGROUND_ALPHA = 0.4
local BUTTON_SIZE = 20
local BUTTON_ART_SIZE = 13
local BUTTON_ALPHA = 0.7 -- without the mouse over it
local BUTTON_RIGHT = Row.MARGIN - (BUTTON_SIZE - BUTTON_ART_SIZE) / 2 -- its drawing ends where the texts under it do
local BUTTON_TOP = 5 -- its middle is the one of the first line
local FLY_SECONDS = 0.28 -- of the arrow, between the panel and where it is loose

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
    elseif step.stop == "DOOR" and ns.Destination.isTown then
        return L["GUIDE_STOP_TOWN"]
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

--- Tells beside a sign the whole way: what is done, what is now and what comes next.
local function ShowWay(sign)
    local steps, current, left = ns.Guide:GetWay()
    GameTooltip:SetOwner(sign, "ANCHOR_RIGHT")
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
-- The sign: the arrow, or an icon, and its words
--------------------------------------------------------------------------------

--- Shows an icon in the place of the arrow, or the arrow without one.
--- @param state string|nil the state whose icon it is
local function SetIcon(sign, state)
    sign.icon:SetShown(state ~= nil)
    if state then
        Row.SetIcon(sign, state, false)
        Arrow.SetShown(sign.arrow, false)
    end
end

--- Says the walk of now and how far it is, if it is not what is written already.
--- @param yards number|nil as they are told
--- @param isClose boolean true if the door is near and nobody knows well where
local function SayWalk(sign, yards, isClose)
    if yards == sign.yards and isClose == sign.isClose then
        return
    end
    sign.yards, sign.isClose = yards, isClose
    local distance = yards and not isClose and L["GUIDE_DISTANCE"]:format(yards)
    sign.title:SetText(isClose and L["GUIDE_CLOSE"] or DescribeStep(sign.walk))
    sign.detail:SetText(distance and L["GUIDE_PLACE"]:format(distance, sign.name) or sign.name)
end

--- Points to the step and says how far it is, on each frame of the game. Only while it is a walk.
local function Follow(sign, elapsed)
    if not sign.walk then
        return
    end
    local bearing, yards = ns.Guide:GetDirection()
    local facing = ns.Client:GetFacing()
    SayWalk(sign, yards and RoundYards(yards), yards ~= nil and bearing == nil)
    if bearing and facing then
        SetIcon(sign, nil)
        Arrow.SetShown(sign.arrow, true)
        Arrow.Turn(sign.arrow, bearing - facing, elapsed)
    else
        SetIcon(sign, "ON_THE_WAY")
    end
end

--- Hides the way that a click told.
local function StopTelling(sign)
    if sign.isTelling then
        sign.isTelling = false
        GameTooltip:Hide()
    end
end

--- Tells the whole way beside a sign, or hides it if it is there.
function GuideStrip.ToggleWay(sign)
    if sign.isTelling then
        StopTelling(sign)
    else
        sign.isTelling = true
        ShowWay(sign)
    end
end

--- Gives a button the pieces of a sign: sign.spot, where the arrow goes, sign.title and sign.detail. They have no place
--- yet, and the arrow has no size.
function GuideStrip.AddSign(sign)
    sign.spot = CreateFrame("Frame", nil, sign) -- it stays, and what is over it can fly
    sign.art = CreateFrame("Frame", nil, sign)
    sign.art:SetPoint("CENTER", sign.spot, "CENTER")
    sign.arrow = Arrow.Create(sign.art)
    sign.arrow:SetPoint("CENTER")
    sign.icon = sign.art:CreateTexture(nil, "ARTWORK")
    sign.icon:SetTexture(Theme.STATE_ICONS)
    sign.icon:SetPoint("CENTER")
    sign.title, sign.detail = Row.CreateText(sign), Row.CreateText(sign, "GameFontHighlightSmall")
    sign.title:SetTextColor(unpack(Theme.GOLD))
    sign.texts = { sign.title, sign.detail } -- what appears after the arrow has flown
    sign:SetScript("OnClick", GuideStrip.ToggleWay)
    sign:SetScript("OnLeave", StopTelling)
    sign:SetScript("OnHide", StopTelling)
    sign:SetScript("OnUpdate", Follow)
end

--- @param size number how wide and how high the arrow is
function GuideStrip.SetArrowSize(sign, size)
    sign.side = size
    sign.spot:SetSize(size, size)
    sign.art:SetSize(size, size)
    sign.icon:SetSize(size * ICON_SHARE, size * ICON_SHARE)
    Arrow.SetSize(sign.arrow, size)
end

--- Says the step where the player is now.
--- @return boolean hasWay false if there is nothing to say
function GuideStrip.FillSign(sign)
    local steps, current = ns.Guide:GetWay()
    if not steps then
        return false
    end
    local step = steps[current]
    sign.hasArrived = step == nil
    sign.walk = step and step.kind == "WALK" and step or nil
    if sign.walk then
        sign.name, sign.isClose = GetPlaceName(step), nil -- so that it is written again
        Follow(sign, 0)
    elseif step then
        local text, icon = DescribeRide(step, steps[current + 1])
        sign.title:SetText(DescribeStep(step))
        sign.detail:SetText(text)
        SetIcon(sign, icon)
    else
        sign.title:SetText(L["GUIDE_ARRIVED"])
        sign.detail:SetText(ns.Destination.isTown and ns.Destination.name or L["STATE_AT_DOOR"])
        SetIcon(sign, "AT_DOOR")
    end
    if sign.isTelling then
        ShowWay(sign)
    end
    return true
end

--------------------------------------------------------------------------------
-- Between the panel and the rest of the screen
--------------------------------------------------------------------------------

--- Where the arrow of a sign is on the screen, and how big, for GuideStrip.FlyFrom.
--- @return table|nil place in pixels, or nil if it is nowhere
function GuideStrip.GetPlace(sign)
    local scale = sign.spot:GetEffectiveScale()
    local x, y = sign.spot:GetCenter()
    return x and { x = x * scale, y = y * scale, size = sign.side * scale }
end

--- Makes the arrow of a sign come from where another one was, and its words appear after it.
--- @param place table see GuideStrip.GetPlace
function GuideStrip.FlyFrom(sign, place)
    local here, scale = GuideStrip.GetPlace(sign), sign.spot:GetEffectiveScale()
    local offsetX, offsetY = (place.x - here.x) / scale, (place.y - here.y) / scale
    local growth, passed = place.size / here.size - 1, 0
    local function Move(art, elapsed)
        passed = math.min(passed + elapsed, FLY_SECONDS)
        local progress = passed / FLY_SECONDS
        local left = (1 - progress) ^ 3 -- it starts fast and ends slowly
        local size = 1 + growth * left
        art:SetScale(size)
        art:SetPoint("CENTER", sign.spot, "CENTER", offsetX * left / size, offsetY * left / size)
        local alpha = math.max(0, 2 * progress - 1)
        for _, text in ipairs(sign.texts) do
            text:SetAlpha(alpha)
        end
        if progress == 1 then
            art:SetScript("OnUpdate", nil)
        end
    end
    sign.art:SetScript("OnUpdate", Move)
    Move(sign.art, 0)
end

--------------------------------------------------------------------------------
-- The strip
--------------------------------------------------------------------------------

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

--- Adds the button that lets the arrow loose. Its help says how to bring it back, since the loose one has no buttons.
local function AddButton(strip)
    local button = CreateFrame("Button", nil, strip)
    button:SetSize(BUTTON_SIZE, BUTTON_SIZE)
    button:SetPoint("TOPRIGHT", -BUTTON_RIGHT, -BUTTON_TOP)
    local art = button:CreateTexture(nil, "ARTWORK")
    art:SetTexture(Theme.LOOSE)
    art:SetSize(BUTTON_ART_SIZE, BUTTON_ART_SIZE)
    art:SetPoint("CENTER")
    button:SetScript("OnClick", function()
        ns.LooseArrow:SetLoose(true)
    end)
    button:SetScript("OnEnter", function()
        art:SetVertexColor(unpack(Theme.GOLD))
        art:SetAlpha(1)
        GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["ARROW_LOOSEN"], unpack(Theme.WHITE))
        GameTooltip:AddLine(L["ARROW_HELP"])
        GameTooltip:Show()
    end)
    local function Rest()
        art:SetVertexColor(unpack(Theme.OLD_GOLD))
        art:SetAlpha(BUTTON_ALPHA)
        if GameTooltip:IsOwned(button) then
            GameTooltip:Hide()
        end
    end
    button:SetScript("OnLeave", Rest)
    button:SetScript("OnHide", Rest)
    Rest()
end

--- Creates the strip, hidden and without a place.
--- @param window table the panel, which the strip drags
function GuideStrip.Create(window)
    local strip = CreateFrame("Button", nil, window)
    strip:Hide()
    strip:SetHeight(HEIGHT)
    AddBackground(strip)
    GuideStrip.AddSign(strip)
    GuideStrip.SetArrowSize(strip, ARROW_SIZE)
    strip.spot:SetPoint("LEFT")
    strip.title:SetPoint("TOPLEFT", Row.TEXT_LEFT, -TEXT_MARGIN)
    strip.title:SetPoint("TOPRIGHT", -(BUTTON_RIGHT + BUTTON_SIZE), -TEXT_MARGIN)
    strip.detail:SetPoint("BOTTOMLEFT", Row.TEXT_LEFT, TEXT_MARGIN)
    strip.detail:SetPoint("BOTTOMRIGHT", -Row.MARGIN, TEXT_MARGIN)
    AddButton(strip)
    Row.LetDrag(strip, window)
    return strip
end

--- Fills the strip, or hides it if there is no way to tell or the arrow is not in the panel.
--- @return number height what it takes, with its margin
function GuideStrip.Fill(strip)
    local isInPanel = ns.Options:Get("showsArrow") and not ns.LooseArrow:IsLoose()
    local isThere = isInPanel and GuideStrip.FillSign(strip)
    strip:SetShown(isThere)
    return isThere and HEIGHT + MARGIN or 0
end
