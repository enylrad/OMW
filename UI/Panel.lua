--[[----------------------------------------------------------------------------
    OMW? - Panel
    The window with the group: a line for each one, with what they are doing and
    how long they need, and how many are at the door. /omw opens and closes it, and while it is open it
    is on the screen only when there is a group. It remembers both that and where
    the player left it.
------------------------------------------------------------------------------]]

local _, ns = ...
local L, Theme = ns.L, ns.Theme

local Panel = ns:NewModule("Panel")

local WIDTH = 494 -- the longest state with the longest name of a capital fits
local PLAQUE_WIDTH = 250
local PLAQUE_MARGIN = 6 -- above and below
local CONTENT_TOP = Theme.WINDOW_TOP + PLAQUE_MARGIN + Theme.PLAQUE_HEIGHT + PLAQUE_MARGIN
local SIDE_MARGIN = 14
local ROW_HEIGHT = 20
local ROW_MARGIN = 8 -- inside a row, before and after its texts
local NAME_WIDTH = 120
local TIME_WIDTH = 62 -- "10-20 min"
local NOTICE_HEIGHT = 22
local FOOTER_HEIGHT = 36
local DIVIDER_HEIGHT = 7

--------------------------------------------------------------------------------
-- The window
--------------------------------------------------------------------------------

local function CreatePlaque(frame)
    local plaque = frame:CreateTexture(nil, "ARTWORK")
    plaque:SetAtlas(Theme.PLAQUE)
    plaque:SetSize(PLAQUE_WIDTH, Theme.PLAQUE_HEIGHT)
    plaque:SetPoint("TOP", 0, -(Theme.WINDOW_TOP + PLAQUE_MARGIN))

    local label = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("CENTER", plaque, "CENTER", 0, 1)
    label:SetWidth(PLAQUE_WIDTH - 2 * Theme.PLAQUE_HEIGHT) -- clear of the ornaments of both ends
    label:SetWordWrap(false)
    return label
end

--- A text in one line, cut where it does not fit.
local function CreateText(frame)
    local text = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    return text
end

--- A line of the group. Its place depends on what is above it, see Arrange.
local function CreateRow(frame, hasStripe)
    local row = CreateFrame("Frame", nil, frame)
    row:SetHeight(ROW_HEIGHT)
    if hasStripe then
        local stripe = row:CreateTexture(nil, "BACKGROUND")
        stripe:SetAtlas(Theme.STRIPE)
        stripe:SetAllPoints()
    end
    row.name = CreateText(row)
    row.name:SetPoint("LEFT", ROW_MARGIN, 0)
    row.name:SetWidth(NAME_WIDTH)
    row.state = CreateText(row)
    row.time = CreateText(row)
    row.time:SetPoint("RIGHT", -ROW_MARGIN, 0)
    row.time:SetWidth(TIME_WIDTH)
    row.time:SetJustifyH("RIGHT")
    row.state:SetPoint("LEFT", row.name, "RIGHT", ROW_MARGIN, 0)
    row.state:SetPoint("RIGHT", row.time, "LEFT", -ROW_MARGIN, 0)
    return row
end

--- How many are at the door, under a line.
local function CreateFooter(frame)
    local footer = CreateFrame("Frame", nil, frame)
    footer:SetHeight(FOOTER_HEIGHT)
    footer:SetPoint("BOTTOMLEFT", SIDE_MARGIN, Theme.WINDOW_BOTTOM)
    footer:SetPoint("BOTTOMRIGHT", -SIDE_MARGIN, Theme.WINDOW_BOTTOM)
    local divider = footer:CreateTexture(nil, "ARTWORK")
    divider:SetAtlas(Theme.DIVIDER)
    divider:SetHeight(DIVIDER_HEIGHT)
    divider:SetPoint("TOPLEFT")
    divider:SetPoint("TOPRIGHT")
    footer.count = CreateText(footer)
    footer.count:SetPoint("LEFT", ROW_MARGIN, 0)
    footer.count:SetPoint("RIGHT", -ROW_MARGIN, 0)
    footer.count:SetTextColor(unpack(Theme.GOLD))
    return footer
end

local function CreateCloseButton(frame)
    local button = CreateFrame("Button", nil, frame, Theme.CLOSE_BUTTON)
    button:SetSize(Theme.CLOSE_BUTTON_SIZE, Theme.CLOSE_BUTTON_SIZE)
    button:SetPoint("TOPRIGHT", 0, Theme.CLOSE_BUTTON_RISE)
    button:SetScript("OnClick", function()
        Panel:SetOpen(false)
    end)
end

--- Lets the player drag the window from anywhere, and remembers where it ends.
local function MakeMovable(frame, saved)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        local point, _, relativePoint, x, y = frame:GetPoint(1)
        saved.point, saved.relativePoint, saved.x, saved.y = point, relativePoint, x, y
    end)
    frame:SetPoint(saved.point, UIParent, saved.relativePoint, saved.x, saved.y)
end

local function CreateWindow(saved)
    local frame = CreateFrame("Frame", nil, UIParent, Theme.WINDOW)
    frame:Hide()
    frame:SetWidth(WIDTH)
    frame.TitleContainer.TitleText:SetFontObject(GameFontHighlight)
    frame.TitleContainer.TitleText:SetText("OMW?")

    local leather = frame:CreateTexture(nil, "BACKGROUND")
    leather:SetAtlas(Theme.LEATHER)
    leather:SetPoint("TOPLEFT", Theme.WINDOW_LEFT, -Theme.WINDOW_TOP)
    leather:SetPoint("BOTTOMRIGHT", -Theme.WINDOW_RIGHT, Theme.WINDOW_BOTTOM)

    frame.destination = CreatePlaque(frame)
    frame.notice = CreateText(frame)
    frame.notice:SetPoint("TOPLEFT", SIDE_MARGIN + ROW_MARGIN, -CONTENT_TOP)
    frame.notice:SetTextColor(unpack(Theme.GOLD))
    frame.rows = {}
    frame.footer = CreateFooter(frame)
    CreateCloseButton(frame)
    MakeMovable(frame, saved)
    return frame
end

--------------------------------------------------------------------------------
-- What it says
--------------------------------------------------------------------------------

-- The states of who is somewhere outside, on the ground: the zone tells where.
local STATES_WITH_ZONE = { STOPPED = true, MOVING = true, AT_DOCK = true, AT_ZEPPELIN = true, AT_FLIGHT_MASTER = true }

--- What somebody is doing, and its color. The zone goes along where it says more than the state.
local function DescribeState(member)
    local state = ns.Status:Get(member)
    local color = state and Theme.STATES[state] or Theme.WHITE
    local text = state and L["STATE_" .. state] or L["STATE_WAITING"]
    if state and not STATES_WITH_ZONE[state] then
        return text, color
    end
    local minutes = ns.Status:GetStoppedMinutes(member) or 0
    if minutes > 0 then
        text = L["STATE_FOR_MINUTES"]:format(text, minutes)
    end
    local zone = ns.Client:GetZoneName(member.unit)
    if not zone then
        return text, color
    end
    return state and L["STATE_WITH_ZONE"]:format(text, zone) or L["STATE_IN_ZONE"]:format(zone), color
end

-- The states of who has arrived, or of who nothing is known: a time would say something else.
local STATES_WITHOUT_TIME = { AT_DOOR = true, INSIDE = true, MAYBE_INSIDE = true, OFFLINE = true, NO_DATA = true }

--- How long somebody needs, or nothing when it cannot be told.
local function DescribeTime(member)
    local soonest, latest = ns.Estimate:Get(member)
    local isDoor = member.isPlayer and ns.Destination.isToPlayer
    if not soonest or isDoor or STATES_WITHOUT_TIME[ns.Status:Get(member)] then
        return ""
    end
    return latest and L["TIME_RANGE"]:format(soonest, latest) or L["TIME_AT_LEAST"]:format(soonest)
end

--- What the player has to know to read the panel, or nil. The count makes no sense beside any of these.
local function DescribeNotice()
    return ns.Sampler.isBlind and L["PANEL_BLIND"]
        or not ns.Destination.name and L["PANEL_NO_DESTINATION"]
        or ns.Destination.isToPlayer and L["PANEL_TO_PLAYER"]
        or nil
end

local function FillRow(row, member, isBlind)
    local class = RAID_CLASS_COLORS[ns.Client:GetClass(member.unit)]
    local text, color = DescribeState(member)
    row.name:SetText(member.isPlayer and L["PANEL_YOU"] or member.key)
    row.state:SetText(text)
    row.time:SetText(DescribeTime(member))
    row.time:SetTextColor(unpack(isBlind and Theme.MUTED or Theme.WHITE))
    if isBlind then
        row.name:SetTextColor(unpack(Theme.MUTED))
        row.state:SetTextColor(unpack(Theme.MUTED))
    else
        row.name:SetTextColor((class or HIGHLIGHT_FONT_COLOR):GetRGB())
        row.state:SetTextColor(unpack(color))
    end
end

local function DescribeCount(total)
    local text = L["PANEL_COUNT"]:format(ns.Status:Count("AT_DOOR"), total)
    local inside = ns.Status:Count("INSIDE")
    return inside > 0 and L["PANEL_COUNT_INSIDE"]:format(text, inside) or text
end

--- Puts the rows one under another, and makes the window as high as they need.
local function Arrange(frame, count, hasNotice)
    local top = CONTENT_TOP + (hasNotice and NOTICE_HEIGHT or 0)
    for i = 1, math.max(count, #frame.rows) do
        frame.rows[i] = frame.rows[i] or CreateRow(frame, i % 2 == 1)
        local row, y = frame.rows[i], -(top + (i - 1) * ROW_HEIGHT)
        row:SetPoint("TOPLEFT", SIDE_MARGIN, y)
        row:SetPoint("TOPRIGHT", -SIDE_MARGIN, y)
        row:SetShown(i <= count)
    end
    frame.notice:SetShown(hasNotice)
    frame.footer:SetShown(not hasNotice)
    frame:SetHeight(top + count * ROW_HEIGHT + (hasNotice and ROW_MARGIN or FOOTER_HEIGHT) + Theme.WINDOW_BOTTOM)
end

local function Fill(frame)
    local members, isBlind, notice = ns.Roster.members, ns.Sampler.isBlind, DescribeNotice()
    Arrange(frame, #members, notice ~= nil)
    frame.notice:SetText(notice)
    frame.destination:SetText(ns.Destination.name or L["PANEL_GROUP"])
    for i = 2, #members do -- the player is the first one of the group, and the last one here
        FillRow(frame.rows[i - 1], members[i], isBlind)
    end
    FillRow(frame.rows[#members], members[1], isBlind)
    frame.footer.count:SetText(DescribeCount(#members))
end

--------------------------------------------------------------------------------
-- When it is there
--------------------------------------------------------------------------------

function Panel:Refresh()
    local isShown = self.saved.isOpen and #ns.Roster.members > 0
    if isShown and not self.frame then
        self.frame = CreateWindow(self.saved)
    end
    if isShown then
        Fill(self.frame)
    end
    if self.frame then
        self.frame:SetShown(isShown)
    end
end

--- Opens or closes the panel, until the player says otherwise.
function Panel:SetOpen(isOpen)
    self.saved.isOpen = isOpen
    self:Refresh()
end

function Panel:OnInitialize()
    local defaults = { isOpen = false, point = "CENTER", relativePoint = "CENTER", x = 0, y = 0 }
    self.saved = ns.Database:Section("panel", defaults)
end

ns.commands[""] = function()
    Panel:SetOpen(not Panel.saved.isOpen)
    if Panel.saved.isOpen and #ns.Roster.members == 0 then
        ns:Print(L["PANEL_WAITS"])
    end
end

local function OnChange()
    Panel:Refresh()
end
ns:RegisterMessage(ns.MESSAGES.MEMBER_JOINED, OnChange)
ns:RegisterMessage(ns.MESSAGES.MEMBER_LEFT, OnChange)
ns:RegisterMessage(ns.MESSAGES.SAMPLED, OnChange) -- the states and the times have changed by then: Core/ loads before
