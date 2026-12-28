--[[----------------------------------------------------------------------------
    OMW? - Panel
    The window with the group: a line for each one, with what they are doing and
    how long they need, and how many are at the door.

    It opens by itself when a group has a dungeon to go to, and closes when the
    player goes into it, everybody has arrived or the group ends. /omw and its
    button do the same by hand, and that lasts until somebody joins or the group
    goes to another dungeon. A /reload changes nothing. It also remembers where the
    player left it.
------------------------------------------------------------------------------]]

local _, ns = ...
local L, Theme = ns.L, ns.Theme

local Panel = ns:NewModule("Panel")

local WIDTH = 494 -- the longest state with the longest name of a capital fits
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

local ARRIVED_SECONDS = 30 -- with everybody at the door, before it closes: enough to read it
local GROUP_SECONDS = 10 -- after logging in, what the game can take to tell who is in the group. A guess

--------------------------------------------------------------------------------
-- The window
--------------------------------------------------------------------------------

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
    frame:SetScript("OnDragStart", function()
        frame:StartMoving()
    end)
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

    frame.picker = ns.Picker:Create(frame)
    frame.picker:SetPoint("TOP", 0, -(Theme.WINDOW_TOP + PLAQUE_MARGIN))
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
local STATES_WITH_ZONE = {
    STOPPED = true,
    MOVING = true,
    ON_THE_WAY = true,
    AT_DOCK = true,
    AT_ZEPPELIN = true,
    AT_FLIGHT_MASTER = true,
}

--- Where somebody flies to, or only that they fly. Of "Auberdine, Darkshore", the first part is enough.
local function DescribeFlight(member)
    local _, _, name = ns.Flight:Get(member)
    return name and L["STATE_FLYING_TO"]:format(name:match("^[^,]+") or name) or L["STATE_FLYING"]
end

--- What somebody is doing, and its color. Nil while it is too soon to tell.
local function DescribeState(member)
    local state = ns.Status:Get(member)
    local color = state and Theme.STATES[state] or Theme.WHITE
    local text = state and L["STATE_" .. state]
    if state == "FLYING" then
        return DescribeFlight(member), color
    elseif state == "ELSEWHERE" then
        return L["STATE_FOR_MINUTES"]:format(text, ns.Status:GetElsewhereMinutes(member)), color
    end
    local minutes = STATES_WITH_ZONE[state] and ns.Status:GetStoppedMinutes(member) or 0
    if minutes > 0 then
        text = L["STATE_FOR_MINUTES"]:format(text, minutes)
    end
    return text, ns.Status:IsOverdue(member) and Theme.STATES.STOPPED or color
end

--- The same for a line of the panel: the zone goes along where it says more than the state.
local function DescribeStateAndZone(member)
    local state, text, color = ns.Status:Get(member), DescribeState(member)
    local zone = (not state or STATES_WITH_ZONE[state]) and ns.Client:GetZoneName(member.unit)
    if zone then
        text = text and L["STATE_WITH_ZONE"]:format(text, zone) or L["STATE_IN_ZONE"]:format(zone)
    end
    return text or L["STATE_WAITING"], color
end

-- The states of who has arrived, or of who nothing is known: a time would say something else.
local STATES_WITHOUT_TIME = { AT_DOOR = true, INSIDE = true, MAYBE_INSIDE = true, OFFLINE = true, NO_DATA = true }

--- How long somebody needs, or nil when it cannot be told.
local function DescribeTime(member)
    local soonest, latest = ns.Estimate:Get(member)
    local isDoor = member.isPlayer and ns.Destination.isToPlayer
    if not soonest or isDoor or STATES_WITHOUT_TIME[ns.Status:Get(member)] then
        return nil
    end
    return latest and L["TIME_RANGE"]:format(soonest, latest) or L["TIME_AT_LEAST"]:format(soonest)
end

--- What the player has to know to read the panel, or nil.
local function DescribeNotice()
    return ns.Sampler.isBlind and L["PANEL_BLIND"] or ns.Destination.isToPlayer and L["PANEL_TO_PLAYER"] or nil
end

local function GetNameColor(member)
    return (RAID_CLASS_COLORS[ns.Client:GetClass(member.unit)] or HIGHLIGHT_FONT_COLOR):GetRGB()
end

local GUESSED_STATES = { INSIDE = true, MAYBE_INSIDE = true }
local CARRIED_STATES = { FLYING = true, ON_BOAT = true, ON_ZEPPELIN = true }

--- What is not known of somebody and changes what the panel says, or nil.
local function DescribeDoubt(member)
    local state = ns.Status:Get(member)
    if GUESSED_STATES[state] then
        return L["HELP_GUESS"]
    elseif member.isPlayer or not DescribeTime(member) then
        return nil
    elseif select(2, ns.Estimate:Get(member)) then
        return L["HELP_RANGE"]
    end
    return CARRIED_STATES[state] and L["HELP_LANDING"] or L["HELP_AT_LEAST"]
end

local function AddHelpLine(label, text, color)
    if text then
        local red, green, blue = unpack(color or Theme.WHITE)
        GameTooltip:AddDoubleLine(label, text, Theme.GOLD[1], Theme.GOLD[2], Theme.GOLD[3], red, green, blue)
    end
end

local function AddHelpNote(text)
    if text then
        local red, green, blue = unpack(Theme.MUTED)
        GameTooltip:AddLine(text, red, green, blue, true) -- in as many lines as it needs
    end
end

--- Tells beside a line of the panel all that is known of who is in it, and what is not.
local function ShowHelp(row)
    local member = row.member
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetText(member.key, GetNameColor(member))
    AddHelpLine(L["HELP_STATE"], DescribeState(member))
    AddHelpLine(L["HELP_ZONE"], ns.Client:GetZoneName(member.unit))
    AddHelpLine(ns.Destination.isToPlayer and L["HELP_TO_PLAYER"] or L["HELP_TO_DOOR"], DescribeTime(member))
    AddHelpNote(ns.Status:IsOverdue(member) and L["HELP_OVERDUE"])
    AddHelpNote(DescribeDoubt(member))
    GameTooltip:Show()
end

local function FillRow(row, member, isBlind)
    local text, color = DescribeStateAndZone(member)
    row.member = member
    row.name:SetText(member.isPlayer and L["PANEL_YOU"] or member.key)
    row.state:SetText(text)
    row.time:SetText(DescribeTime(member) or "")
    row.time:SetTextColor(unpack(isBlind and Theme.MUTED or Theme.WHITE))
    if isBlind then
        row.name:SetTextColor(unpack(Theme.MUTED))
        row.state:SetTextColor(unpack(Theme.MUTED))
    else
        row.name:SetTextColor(GetNameColor(member))
        row.state:SetTextColor(unpack(color))
    end
    if row == Panel.pointedRow then
        ShowHelp(row)
    end
end

local function DescribeCount(total)
    local text = L["PANEL_COUNT"]:format(ns.Status:Count("AT_DOOR"), total)
    local inside = ns.Status:Count("INSIDE")
    return inside > 0 and L["PANEL_COUNT_INSIDE"]:format(text, inside) or text
end

--- Makes a row answer to the mouse. The game then keeps the clicks from the window behind, so the row drags it too.
local function AddHelp(row, frame)
    row:EnableMouse(true)
    row:RegisterForDrag("LeftButton")
    row:SetScript("OnDragStart", frame:GetScript("OnDragStart"))
    row:SetScript("OnDragStop", frame:GetScript("OnDragStop"))
    row:SetScript("OnEnter", function()
        Panel.pointedRow = row
        ShowHelp(row)
    end)
    local function Leave()
        if Panel.pointedRow == row then
            Panel.pointedRow = nil
            GameTooltip:Hide()
        end
    end
    row:SetScript("OnLeave", Leave)
    row:SetScript("OnHide", Leave)
    return row
end

--- Puts the rows one under another, and makes the window as high as they need.
local function Arrange(frame, count, hasNotice, hasCount)
    local top = CONTENT_TOP + (hasNotice and NOTICE_HEIGHT or 0)
    for i = 1, math.max(count, #frame.rows) do
        frame.rows[i] = frame.rows[i] or AddHelp(CreateRow(frame, i % 2 == 1), frame)
        local row, y = frame.rows[i], -(top + (i - 1) * ROW_HEIGHT)
        row:SetPoint("TOPLEFT", SIDE_MARGIN, y)
        row:SetPoint("TOPRIGHT", -SIDE_MARGIN, y)
        row:SetShown(i <= count)
    end
    frame.notice:SetShown(hasNotice)
    frame.footer:SetShown(hasCount)
    frame:SetHeight(top + count * ROW_HEIGHT + (hasCount and FOOTER_HEIGHT or ROW_MARGIN) + Theme.WINDOW_BOTTOM)
end

local function Fill(frame)
    local members, isBlind, notice = ns.Roster.members, ns.Sampler.isBlind, DescribeNotice()
    local hasCount = ns.Destination.name ~= nil and not notice -- how many are at the door, when it is known which one
    Arrange(frame, #members, notice ~= nil, hasCount)
    frame.notice:SetText(notice)
    frame.picker.label:SetText(ns.Destination.name or L["PANEL_GROUP"])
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

--- Opens or closes the panel. Out of a group, an open one waits for it.
function Panel:SetOpen(isOpen)
    self.saved.isOpen = isOpen
    self:Refresh()
end

--- Opens it if the group has somewhere to go, and the player is not there already.
local function OpenForJourney()
    if ns.Destination.name and #ns.Roster.members > 0 and not ns.Destination:IsReached() then
        Panel.saved.isOpen = true
    end
end

local closesAt -- while everybody is there, as of GetTime. False once it has closed for them
local ARRIVED_STATES = { AT_DOOR = true, INSIDE = true, MAYBE_INSIDE = true }

--- Returns whether nobody has to be waited for. While the player sees nobody, or no door is known, it cannot be told.
local function HasEverybodyArrived()
    if #ns.Roster.members == 0 or not ns.Destination.name or DescribeNotice() then
        return false
    end
    for _, member in ipairs(ns.Roster.members) do
        if not ARRIVED_STATES[ns.Status:Get(member)] then
            return false
        end
    end
    return true
end

--- Closes it once each time that everybody arrives, so that the player can open it again and look.
local function CloseWhenArrived()
    if not HasEverybodyArrived() then
        closesAt = nil
    elseif closesAt == nil then
        closesAt = GetTime() + ARRIVED_SECONDS
    elseif closesAt and GetTime() >= closesAt then
        closesAt, Panel.saved.isOpen = false, false
    end
end

--- The group that ended while the player was not in the game is not the one that comes next.
local function ForgetOldGroup()
    local saved, count = Panel.saved, #ns.Roster.members
    if count == 0 and saved.groupSize > 0 then
        saved.isOpen = false
    end
    saved.groupSize = count
end

function Panel:OnInitialize()
    self.saved = ns.Database:Section("panel", {
        isOpen = false,
        groupSize = 0, -- after a /reload, who was already in the group joins again. More than these are new
        dungeon = false, -- the name of the last one, to know when it is another
        point = "CENTER",
        relativePoint = "CENTER",
        x = 0,
        y = 0,
    })
end

function Panel:OnLogin()
    C_Timer.NewTicker(GROUP_SECONDS, ForgetOldGroup, 1)
end

ns.commands[""] = function()
    Panel:SetOpen(not Panel.saved.isOpen)
    if Panel.saved.isOpen and #ns.Roster.members == 0 then
        ns:Print(L["PANEL_WAITS"])
    end
end

ns:RegisterMessage(ns.MESSAGES.MEMBER_JOINED, function()
    local saved, count = Panel.saved, #ns.Roster.members
    if count > saved.groupSize then
        saved.groupSize = count
        OpenForJourney()
    end
    Panel:Refresh()
end)

ns:RegisterMessage(ns.MESSAGES.MEMBER_LEFT, function(_, member)
    local saved = Panel.saved
    if member.isPlayer then
        saved.isOpen, saved.groupSize = false, 0
    else
        saved.groupSize = math.max(saved.groupSize - 1, 0) -- somebody else may join at the same time
    end
    Panel:Refresh()
end)

ns:RegisterMessage(ns.MESSAGES.DESTINATION_CHANGED, function()
    local dungeon = ns.Destination.name or false
    if dungeon ~= Panel.saved.dungeon then -- and not only another door of the same one
        Panel.saved.dungeon = dungeon
        OpenForJourney()
    end
    Panel:Refresh()
end)

ns:RegisterEvent("PLAYER_ENTERING_WORLD", function(_, isLogin, isReload)
    if not isLogin and not isReload and #ns.Roster.members > 0 and ns.Destination:IsReached() then
        Panel:SetOpen(false)
    end
end)

ns:RegisterMessage(ns.MESSAGES.SAMPLED, function() -- the states and the times have changed by then: Core/ loads before
    CloseWhenArrived()
    Panel:Refresh()
end)
