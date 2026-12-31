--[[----------------------------------------------------------------------------
    OMW? - Panel
    The window with the group: where the player has to go next, what each one is
    doing and how long they need, and how many have arrived. Under it, who wrote to
    the player while they look for people.

    It opens by itself when a group has a dungeon to go to, and when somebody
    writes and nobody else is in that list. It closes when the player goes into
    it, the group is full and has arrived, or the group ends. The command, its
    button and the tab in the finder do the same by hand, and that lasts until
    somebody joins or the group goes to another dungeon. A /reload changes nothing.
    It also remembers where the player left it.

    While the finder is open the panel is there too, if there is anybody else to
    show. Without anybody it is only there if the player opened it, and then they
    can choose where to go alone. What appears with the finder open does it under
    that tab. While it is on the screen it never moves by itself: when the finder
    closes it stays where it is, and the next time it is where the player left it.

    With its pin in it is always there, and where it is: also without a group, inside
    of the dungeon and after logging in. Closing it by hand only hides it: whatever
    shows it again, it keeps its pin and its place, and it is always there again.

    A button makes it wider, with room for the longest texts and for how worn the
    gear of each one is. It stays as the player left it.

    The player can turn off each thing that it does by itself: see Options.
------------------------------------------------------------------------------]]

local _, ns = ...
local L, Theme, Help, Row = ns.L, ns.Theme, ns.Help, ns.Row

local Panel = ns:NewModule("Panel")
ns.Panel = Panel

local WIDTH = 264 -- the state and the zone of almost anybody fit, and pointing at a line tells the rest
local WIDE_WIDTH = 392 -- the longest state and its zone fit, with the gear at their right
local WIDEN_SECONDS = 0.28
local PLAQUE_MARGIN = 6 -- above and below
local CONTENT_TOP = Theme.WINDOW_TOP + PLAQUE_MARGIN + Theme.PLAQUE_HEIGHT + PLAQUE_MARGIN
local SIDE_MARGIN = 14
local PERCENT = 100
local SECONDS_PER_MINUTE = 60
local TIME_WIDTH = 62 -- "10-20 min"
local NOTICE_HEIGHT = 22
local EMPTY_HEIGHT = 36 -- two lines
local TAB_MARGIN = 4 -- between the tab in the finder and the panel
local FOOTER_HEIGHT = 36
local PIXEL_TOLERANCE = 0.01 -- so that 27.999 pixels, by the error of a division, are 28

local ARRIVED_SECONDS = 30 -- with everybody at the door, before it closes: enough to read it
local GROUP_SECONDS = 10 -- after logging in, what the game can take to tell who is in the group. A guess

--------------------------------------------------------------------------------
-- The window
--------------------------------------------------------------------------------

--- How many have arrived, under a line.
local function CreateFooter(frame)
    local footer = CreateFrame("Frame", nil, frame)
    footer:SetHeight(FOOTER_HEIGHT)
    footer:SetPoint("BOTTOMLEFT", SIDE_MARGIN, Theme.WINDOW_BOTTOM)
    footer:SetPoint("BOTTOMRIGHT", -SIDE_MARGIN, Theme.WINDOW_BOTTOM)
    Row.AddDivider(footer)
    footer.count = Row.CreateText(footer)
    footer.count:SetPoint("LEFT", Row.MARGIN, 0)
    footer.count:SetPoint("RIGHT", -Row.MARGIN, 0)
    footer.count:SetTextColor(unpack(Theme.GOLD))
    return footer
end

--- The biggest measure in whole pixels of the screen that is not over the one given.
local function FloorToPixels(frame, measure)
    local pixel = PixelUtil.GetPixelToUIUnitFactor() / frame:GetEffectiveScale()
    return math.floor(measure / pixel + PIXEL_TOLERANCE) * pixel
end

--- Gives the buttons of the title the size and the height that the game draws in its own windows. Seen in two
--- screenshots where 28 units are 33.6 pixels: it draws 33. Rounded to the nearest, ours were taller and higher.
local function FitTitleButtons(frame)
    local size = FloorToPixels(frame, Theme.CLOSE_BUTTON_SIZE)
    for _, button in ipairs(frame.titleButtons) do
        button:SetSize(size, size)
        PixelUtil.SetRoundLayoutToNearestPixelRecursively(button, true)
    end
    frame.titleButtons[1]:SetPoint("TOPRIGHT", 0, FloorToPixels(frame, Theme.CLOSE_BUTTON_RISE))
end

local function CreateCloseButton(frame)
    local button = CreateFrame("Button", nil, frame, Theme.CLOSE_BUTTON)
    button:SetScript("OnClick", function()
        Panel:SetOpen(false)
    end)
    return button
end

local function ShowPinHelp(pin)
    GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
    GameTooltip:SetText(L[Panel.saved.isPinned and "PIN_OUT" or "PIN_IN"], unpack(Theme.WHITE))
    Help.AddNote(L["PIN_HELP"])
    GameTooltip:Show()
end

--- Creates the pin, beside the close button and with its same frame, so that both look alike.
local function CreatePin(frame, closeButton)
    local pin = CreateFrame("Button", nil, frame, Theme.CLOSE_BUTTON)
    pin:SetPoint("RIGHT", closeButton, "LEFT")
    pin.art = pin:CreateTexture(nil, "OVERLAY")
    pin.art:SetTexture(Theme.PIN)
    pin.art:SetSize(Theme.PIN_WIDTH, Theme.PIN_HEIGHT)
    pin.art:SetPoint("CENTER")
    pin:SetScript("OnClick", function()
        Panel:SetPinned(not Panel.saved.isPinned)
        ShowPinHelp(pin)
    end)
    pin:SetScript("OnEnter", ShowPinHelp)
    local function HideHelp()
        if GameTooltip:IsOwned(pin) then
            GameTooltip:Hide()
        end
    end
    pin:SetScript("OnLeave", HideHelp)
    pin:SetScript("OnHide", HideHelp)
    return pin
end

local function FillPin(pin, isPinned)
    local left = isPinned and 0.5 or 0
    pin.art:SetTexCoord(left, left + 0.5, 0, 1)
end

local tab -- the one in the finder, while the finder is open
local goesUnderTab = false -- it was not on the screen when the finder opened, nor did the player move it since
local whereItIs -- where the window is: the saved one, or one only for now. Nil under the tab

--- @param newPlace table { point, relativePoint, x, y }, in the screen
local function PlaceAt(frame, newPlace)
    whereItIs = newPlace
    frame:ClearAllPoints()
    frame:SetPoint(whereItIs.point, UIParent, whereItIs.relativePoint, whereItIs.x, whereItIs.y)
end

--- Puts the window that appears under the tab in the finder, or where the player left it. Closed and opened again with
--- the finder there, it is still where it was.
local function Place(frame, saved)
    if tab and goesUnderTab and not saved.isPinned then
        whereItIs = nil
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", tab, "BOTTOMLEFT", 0, -TAB_MARGIN)
    elseif not tab or not whereItIs then
        PlaceAt(frame, saved)
    end
end

--- Leaves the window where it is, without what it hung from.
--- @param kept table where its place is written
local function StayHere(frame, kept)
    kept.point, kept.relativePoint = "TOPLEFT", "BOTTOMLEFT"
    kept.x, kept.y = frame:GetLeft(), frame:GetTop()
    PlaceAt(frame, kept)
end

--- Makes the place where the window is the one where the player left it, from its top left corner.
local function KeepPlace(frame, saved)
    goesUnderTab = false
    StayHere(frame, saved)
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
        whereItIs, goesUnderTab = saved, false
    end)
end

--- Gives the window the size that the player chose. The game measures its place with that size too, so what is saved
--- changes with it, and the window grows from where it is.
local function Resize(frame, saved)
    local scale, before = ns.Options:Get("scale") / PERCENT, saved.scale
    frame:SetScale(scale)
    FitTitleButtons(frame)
    if scale ~= before then
        saved.x, saved.y, saved.scale = saved.x * before / scale, saved.y * before / scale, scale
        if whereItIs and whereItIs ~= saved then
            whereItIs.x, whereItIs.y = whereItIs.x * before / scale, whereItIs.y * before / scale
        end
        if whereItIs then
            PlaceAt(frame, whereItIs)
        end
    end
end

local openness = 0 -- how wide the window is, from 0 to 1. In between while it changes

--- Makes the window as wide as it has to be now, and fits its lines in it.
local function ShowOpenness(frame)
    local eased = openness * openness * (3 - 2 * openness) -- it starts and ends slowly, the same in both directions
    frame:SetWidth(WIDTH + (WIDE_WIDTH - WIDTH) * eased)
    for _, row in ipairs(frame.rows) do
        Row.SetOpenness(row, eased)
    end
end

--- Changes the width a little more, on each frame of the game until it is there.
local function KeepWidening(frame, elapsed)
    local goal, step = Panel.saved.isWide and 1 or 0, elapsed / WIDEN_SECONDS
    openness = goal > openness and math.min(openness + step, goal) or math.max(openness - step, goal)
    ShowOpenness(frame)
    if openness == goal then
        frame:SetScript("OnUpdate", nil)
    end
end

--- Makes the window wide or narrow. Its left side does not move.
local function SetWide(frame, saved, isWide)
    saved.isWide = isWide
    if whereItIs and whereItIs.point ~= "TOPLEFT" then
        KeepPlace(frame, saved)
    end
    frame:SetScript("OnUpdate", KeepWidening)
end

--- Creates the button that makes the window wide or narrow, beside the pin. The game changes how it looks.
local function CreateSizeButton(frame, pin, saved)
    local button = CreateFrame("Frame", nil, frame, Theme.SIZE_BUTTON)
    button:SetPoint("RIGHT", pin, "LEFT")
    if saved.isWide then
        button:Maximize()
    else
        button:Minimize()
    end
    button:SetOnMaximizedCallback(function()
        SetWide(frame, saved, true)
    end)
    button:SetOnMinimizedCallback(function()
        SetWide(frame, saved, false)
    end)
    return button
end

--- With a click anywhere on the panel, if the player wants it so, asks where the next one who whispered is.
local function AskNext()
    if ns.Options:Get("asksWithAnyClick") then
        ns.Whispers:AskNext()
    end
end

local function CreateWindow(saved)
    local frame = CreateFrame("Frame", nil, UIParent, Theme.WINDOW)
    frame:Hide()
    frame:SetRoundLayoutToNearestPixel(true) -- its buttons are placed from it
    openness = saved.isWide and 1 or 0
    frame.TitleContainer.TitleText:SetFontObject(GameFontHighlight)
    frame.TitleContainer.TitleText:SetText("OMW?")

    local leather = frame:CreateTexture(nil, "BACKGROUND")
    leather:SetAtlas(Theme.LEATHER)
    leather:SetPoint("TOPLEFT", Theme.WINDOW_LEFT, -Theme.WINDOW_TOP)
    leather:SetPoint("BOTTOMRIGHT", -Theme.WINDOW_RIGHT, Theme.WINDOW_BOTTOM)

    frame.picker = ns.Picker:Create(frame)
    frame.picker:SetPoint("TOP", 0, -(Theme.WINDOW_TOP + PLAQUE_MARGIN))
    frame.notice = Row.CreateText(frame)
    frame.notice:SetPoint("TOPLEFT", SIDE_MARGIN + Row.MARGIN, -CONTENT_TOP)
    frame.notice:SetTextColor(unpack(Theme.GOLD))
    frame.empty = Row.CreateText(frame)
    frame.empty:SetPoint("TOPLEFT", SIDE_MARGIN, -CONTENT_TOP)
    frame.empty:SetPoint("TOPRIGHT", -SIDE_MARGIN, -CONTENT_TOP)
    frame.empty:SetJustifyH("CENTER")
    frame.empty:SetWordWrap(true)
    frame.empty:SetTextColor(unpack(Theme.MUTED))
    frame.rows = {}
    frame.whispers = ns.WhisperList.Create(frame)
    frame.footer = CreateFooter(frame)
    local closeButton = CreateCloseButton(frame)
    frame.pin = CreatePin(frame, closeButton)
    frame.titleButtons = { closeButton, frame.pin, CreateSizeButton(frame, frame.pin, saved) }
    MakeMovable(frame, saved)
    frame:SetScript("OnMouseUp", AskNext)
    frame.guide = ns.GuideStrip.Create(frame)
    frame.guide:SetPoint("TOPLEFT", SIDE_MARGIN, -CONTENT_TOP)
    frame.guide:SetPoint("TOPRIGHT", -SIDE_MARGIN, -CONTENT_TOP)
    frame.guide:SetScript("OnMouseUp", AskNext)
    Resize(frame, saved)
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
    return name and L["STATE_FLYING_TO"]:format(Help.Mute(name:match("^[^,]+") or name)) or L["STATE_FLYING"]
end

--- What somebody uses to go somewhere else at once, and where to if it is known.
local function DescribeTeleport(member)
    local kind, name = ns.Teleport:Get(member)
    local key = kind == "HEARTHSTONE" and "STATE_HEARTHSTONE" or "STATE_TELEPORTING"
    return name and L[key .. "_TO"]:format(Help.Mute(name)) or L[key]
end

--- What somebody is doing, and its color. Nil while it is too soon to tell.
local function DescribeState(member)
    local state = ns.Status:Get(member)
    local color = state and Theme.STATES[state] or Theme.WHITE
    local text = state and Help.DescribeState(state)
    if state == "FLYING" then
        return DescribeFlight(member), color
    elseif state == "TELEPORTING" then
        return DescribeTeleport(member), color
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
    local zone = (not state or STATES_WITH_ZONE[state]) and ns.Client:GetZoneName(ns.Sampler:GetZone(member))
    if zone then
        text = text and L["STATE_WITH_ZONE"]:format(text, Help.Mute(zone)) or L["STATE_IN_ZONE"]:format(zone)
    end
    return text or L["STATE_WAITING"], color
end

-- The states of who is not coming now: their time is what they would need, and not when they arrive.
local STATES_NOT_COMING = { STOPPED = true, ELSEWHERE = true, DEAD = true }

--- How long somebody needs with their hearthstone, or nil when it is not worth it.
local function DescribeStoneTime(member)
    local soonest, latest = ns.Estimate:GetWithStone(member)
    return soonest and Help.DescribeTime(member) and Help.DescribeRange(soonest, latest) or nil
end

--- Returns whether there is anybody else to show.
local function HasOthers()
    return ns.Roster:GetGroupSize() > 0 or #ns.Whispers:GetAll() > 0
end

--- Returns whether there is anybody to show.
local function HasSomebody()
    return #ns.Roster.members > 0 or HasOthers()
end

--- What the player has to know to read the panel, or nil. Without a group nobody is looked at, so nobody is missed.
local function DescribeNotice()
    if ns.Sampler.isBlind and #ns.Roster.members > 0 then
        return L["PANEL_BLIND"]
    elseif ns.Destination.isToPlayer and HasSomebody() then
        return L[ns.Destination.name and "PANEL_TO_PLAYER" or "PANEL_NO_DUNGEON"]
    end
end

local function GetNameColor(member)
    return (RAID_CLASS_COLORS[ns.Client:GetClass(member.unit)] or HIGHLIGHT_FONT_COLOR):GetRGB()
end

--- Shows the arrows of a line: of somebody else, what goes between them and the player, if they have the addon. Of the
--- player, what goes between them and the whole group. After them, the sign of a worn gear.
local function FillSigns(row, member)
    local isReceived = member.isPlayer and ns.Share:HearsAnybody() or ns.Share:HasAddon(member)
    local warning = ns.Gear:GetWarning(member)
    Row.SetSigns(row, member.isPlayer or isReceived, isReceived, ns.Share:IsHeard(), warning)
end

--- How much is left of the gear of somebody, and its color. Nil if nobody knows.
local function DescribeGear(member)
    local percent, broken = ns.Gear:Get(member)
    if not percent then
        return nil
    end
    local text, sign = L["GEAR_LEFT"]:format(percent), Theme.GEAR_WARNINGS[ns.Gear:GetWarning(member)]
    if broken > 0 then
        text = L[broken == 1 and "GEAR_BROKEN_ONE" or "GEAR_BROKEN_MANY"]:format(text, broken)
    end
    return text, sign and sign.color
end

--- What the time of somebody is, for the help.
local function DescribeTimeLabel(member)
    if STATES_NOT_COMING[ns.Status:Get(member)] then
        return L[member.isPlayer and "HELP_IF_YOU_GO" or "HELP_IF_THEY_COME"]
    end
    local place = ns.Destination.isToPlayer and "PLAYER" or ns.Destination.isTown and "TOWN" or "DOOR"
    return L["HELP_TO_" .. place]
end

--- Writes at the right of a line how much is left of the gear, which is seen while the panel is wide.
local function FillGear(row, member)
    local percent, sign = ns.Gear:Get(member), Theme.GEAR_WARNINGS[ns.Gear:GetWarning(member)]
    row.extra:SetText(percent and L["PANEL_GEAR"]:format(percent) or "")
    row.extra:SetTextColor(unpack(sign and sign.color or Theme.MUTED))
end

--- Adds to the help how long somebody needs with their hearthstone, to where it goes, and when they can use it.
local function AddStoneHelp(member)
    local time = DescribeStoneTime(member)
    local _, wait, town = ns.Teleport:GetStone(member)
    if not time or not town then
        return
    end
    local minutes = math.ceil(wait / SECONDS_PER_MINUTE)
    Help.AddLine(L["HELP_WITH_STONE"]:format(town), time, Theme.HEARTHSTONE_COLOR)
    Help.AddLine(L["HELP_STONE"], minutes > 0 and L["HELP_STONE_IN"]:format(minutes) or L["HELP_STONE_READY"])
end

--- Tells beside a line of the panel all that is known of who is in it.
local function ShowHelp(row)
    local member = row.member
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetText(member.key, GetNameColor(member))
    Help.AddLine(L["HELP_STATE"], DescribeState(member))
    Help.AddLine(L["HELP_ZONE"], ns.Client:GetZoneName(ns.Sampler:GetZone(member)))
    Help.AddLine(DescribeTimeLabel(member), Help.DescribeTime(member))
    AddStoneHelp(member)
    Help.AddLine(L["HELP_GEAR"], DescribeGear(member))
    GameTooltip:Show()
end

local function FillRow(row, member, isBlind)
    local text, color = DescribeStateAndZone(member)
    row.member = member
    Row.SetIcon(row, ns.Status:Get(member), isBlind)
    row.name:SetText(member.isPlayer and L["PANEL_YOU"] or member.key)
    FillSigns(row, member)
    FillGear(row, member)
    row.state:SetText(text)
    row.time:SetText(Help.DescribeTime(member) or "")
    Row.SetStone(row, DescribeStoneTime(member), isBlind and Theme.MUTED or nil)
    local isComing = not isBlind and not STATES_NOT_COMING[ns.Status:Get(member)]
    row.time:SetTextColor(unpack(isComing and Theme.WHITE or Theme.MUTED))
    if isBlind then
        row.name:SetTextColor(unpack(Theme.MUTED))
        row.state:SetTextColor(unpack(Theme.MUTED))
    else
        row.name:SetTextColor(GetNameColor(member))
        row.state:SetTextColor(unpack(color))
    end
    Row.RefreshHelp(row)
end

local function DescribeCount(total)
    local arrived = ns.Status:Count("AT_DOOR") + ns.Status:Count("AT_STONE")
    local text = L["PANEL_COUNT"]:format(arrived, total)
    local inside = ns.Status:Count("INSIDE")
    return inside > 0 and L["PANEL_COUNT_INSIDE"]:format(text, inside) or text
end

--- Puts the rows one under another, and makes the window as high as they need.
local function Arrange(frame, count, hasNotice, hasCount)
    local isEmpty = not HasSomebody()
    local guideHeight = ns.GuideStrip.Fill(frame.guide)
    local top = CONTENT_TOP + guideHeight + (hasNotice and NOTICE_HEIGHT or isEmpty and EMPTY_HEIGHT or 0)
    for i = 1, math.max(count, #frame.rows) do
        if not frame.rows[i] then
            frame.rows[i] = Row.Create(frame, i % 2 == 1, TIME_WIDTH, ShowHelp)
            frame.rows[i]:SetScript("OnMouseUp", AskNext) -- the line keeps the click from the window
        end
        local row, y = frame.rows[i], -(top + (i - 1) * Row.HEIGHT)
        row:SetPoint("TOPLEFT", SIDE_MARGIN, y)
        row:SetPoint("TOPRIGHT", -SIDE_MARGIN, y)
        row:SetShown(i <= count)
    end
    top = top + count * Row.HEIGHT
    top = top + ns.WhisperList.Fill(frame.whispers, top, SIDE_MARGIN)
    frame.notice:SetShown(hasNotice)
    frame.empty:SetText(L["PANEL_EMPTY"])
    frame.empty:SetShown(isEmpty)
    frame.footer:SetShown(hasCount)
    frame:SetHeight(top + (hasCount and FOOTER_HEIGHT or Row.MARGIN) + Theme.WINDOW_BOTTOM)
end

local function Fill(frame)
    local members, isBlind, notice = ns.Roster.members, ns.Sampler.isBlind, DescribeNotice()
    -- How many have arrived, when it is known which one.
    local hasCount = ns.Roster:GetGroupSize() > 0 and ns.Destination.name ~= nil and not notice
    Arrange(frame, #members, notice ~= nil, hasCount)
    FillPin(frame.pin, Panel.saved.isPinned)
    frame.notice:SetText(notice)
    ns.Picker:Update(frame.picker)
    for i = 2, #members do -- the player is the first one of the group, and the last one here
        FillRow(frame.rows[i - 1], members[i], isBlind)
    end
    if members[1] then
        FillRow(frame.rows[#members], members[1], isBlind)
    end
    frame.footer.count:SetText(DescribeCount(#members))
    ShowOpenness(frame)
end

--------------------------------------------------------------------------------
-- When it is there
--------------------------------------------------------------------------------

local isWithFinder = false -- the finder is open, and the player has not closed the panel since
local isOpenByPin = false -- it came with the finder, still open, and only the pin will keep it

local function IsWanted()
    local saved = Panel.saved
    return saved.isPinned and not saved.isHidden
        or saved.isOpen and saved.isByHand
        or (saved.isOpen or isWithFinder) and HasOthers()
end

function Panel:IsShown()
    return self.frame ~= nil and self.frame:IsShown()
end

function Panel:Refresh()
    local wasShown, isShown = self:IsShown(), IsWanted()
    if isShown and not self.frame then
        self.frame = CreateWindow(self.saved)
    end
    if isShown then
        self.saved.isHidden = false
        Fill(self.frame)
    end
    if isShown ~= wasShown then
        if isShown then
            Place(self.frame, self.saved)
        end
        self.frame:SetShown(isShown)
        ns:SendMessage(ns.MESSAGES.PANEL_CHANGED, isShown)
    end
end

local function Close()
    Panel.saved.isOpen, isWithFinder, isOpenByPin = false, false, false
    Panel:Refresh()
end

--- Opens or closes the panel, as the player asks. With nobody to show, an open one waits for them.
function Panel:SetOpen(isOpen)
    if isOpen then
        self.saved.isOpen, self.saved.isByHand = true, true
        self:Refresh()
    else
        self.saved.isHidden = self.saved.isPinned
        Close()
    end
end

--- Puts the pin in or takes it out. The panel is on the screen.
function Panel:SetPinned(isPinned)
    local saved = self.saved
    saved.isPinned = isPinned
    if isPinned then
        isOpenByPin = not saved.isOpen
        saved.isOpen = true
        if whereItIs ~= saved then
            KeepPlace(self.frame, saved)
        end
    elseif isOpenByPin then
        isOpenByPin, saved.isOpen = false, false
    else -- it stays until something else closes it
        saved.isOpen, saved.isByHand = true, true
    end
    self:Refresh()
end

--- Opens or closes the panel by hand, also with nobody to show: there the player can choose where to go.
function Panel:Toggle()
    self:SetOpen(not self:IsShown())
end

--- Shows the panel while the finder is open, if there is anybody to show and the player wants it so. After it, all is
--- as it was before.
--- @param finderTab table|nil the tab of the panel in the finder, or nil when it closes
function Panel:SetFinderOpen(finderTab)
    tab, isOpenByPin = finderTab, false
    goesUnderTab = finderTab ~= nil and not self:IsShown()
    isWithFinder = finderTab ~= nil and ns.Options:Get("opensWithFinder")
    self:Refresh()
    if not tab and not whereItIs and self:IsShown() then
        StayHere(self.frame, {})
    end
end

--- Opens it if there is somebody and somewhere to go, and the player is not there already.
local function OpenForJourney()
    if not ns.Options:Get("opensForDungeon") then
        return
    end
    if ns.Destination.name and HasOthers() and not ns.Destination:IsReached() then
        Panel.saved.isByHand = Panel.saved.isOpen and Panel.saved.isByHand
        Panel.saved.isOpen = true
    end
end

local closesAt -- while everybody is there, as of GetTime. False once it has closed for them
local ARRIVED_STATES = { AT_DOOR = true, AT_STONE = true, INSIDE = true, MAYBE_INSIDE = true }

--- Returns whether nobody has to be waited for: the group is full, and all of them are there. While the
--- player sees nobody, or no door is known, it cannot be told.
local function HasEverybodyArrived()
    if #ns.Roster.members < ns.Roster.GROUP_SIZE or not ns.Destination.name or DescribeNotice() then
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
--- While the finder is open it stays: it goes away with it. With the pin in it stays too.
local function CloseWhenArrived()
    if Panel.saved.isPinned or not ns.Options:Get("closesWhenArrived") or not HasEverybodyArrived() then
        closesAt = nil
    elseif closesAt == nil then
        closesAt = GetTime() + ARRIVED_SECONDS
    elseif closesAt and GetTime() >= closesAt then
        closesAt, Panel.saved.isOpen = false, false
    end
end

--- The group that ended while the player was not in the game is not the one that comes next.
local function ForgetOldGroup()
    local saved, count = Panel.saved, ns.Roster:GetGroupSize()
    if count == 0 and saved.groupSize > 0 then
        saved.isOpen = false
    end
    saved.groupSize = count
end

function Panel:OnInitialize()
    self.saved = ns.Database:Section("panel", {
        isOpen = false,
        isByHand = false, -- the player opened it, so it is there also with nobody else to show
        isPinned = false,
        isHidden = false, -- the player closed it with the pin in
        isWide = false,
        groupSize = 0, -- after a /reload, who was already in the group joins again. More than these are new
        dungeon = false, -- the name of the last one, to know when it is another
        point = "CENTER",
        relativePoint = "CENTER",
        x = 0,
        y = 0,
        scale = 1, -- the one that the place was measured with
    })
end

function Panel:OnLogin()
    self:Refresh() -- with the pin in, it does not wait for anybody
    C_Timer.NewTicker(GROUP_SECONDS, ForgetOldGroup, 1)
end

ns.commands[""] = function()
    Panel:Toggle()
end

ns:RegisterMessage(ns.MESSAGES.MEMBER_JOINED, function()
    local saved, count = Panel.saved, ns.Roster:GetGroupSize()
    if count > saved.groupSize then
        saved.groupSize = count
        OpenForJourney()
    end
    Panel:Refresh()
end)

ns:RegisterMessage(ns.MESSAGES.MEMBER_LEFT, function(_, member)
    if not member.isPlayer then
        local saved = Panel.saved
        saved.groupSize = math.max(saved.groupSize - 1, 0) -- somebody else may join at the same time
    end
    Panel:Refresh()
end)

ns:RegisterMessage(ns.MESSAGES.GROUP_ENDED, function()
    Panel.saved.isOpen, Panel.saved.groupSize = false, 0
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

local function RefreshNow()
    Panel:Refresh()
end

ns:RegisterMessage(ns.MESSAGES.FLIGHT_CHANGED, RefreshNow)
ns:RegisterMessage(ns.MESSAGES.TELEPORT_CHANGED, RefreshNow)

ns:RegisterMessage(ns.MESSAGES.OPTION_CHANGED, function()
    if Panel.frame then
        Resize(Panel.frame, Panel.saved)
    end
    Panel:Refresh()
end)

local whisperCount = 0 -- how many wrote, the last time

ns:RegisterMessage(ns.MESSAGES.WHISPERS_CHANGED, function()
    local before = whisperCount
    whisperCount = #ns.Whispers:GetAll()
    if before == 0 and whisperCount > 0 then -- one by one would open it again and again after the player closes it
        OpenForJourney()
    end
    Panel:Refresh()
end)

--- The pixels of the screen are others.
local function FitAgain()
    if Panel.frame then
        FitTitleButtons(Panel.frame)
    end
end
ns:RegisterEvent("UI_SCALE_CHANGED", FitAgain)
ns:RegisterEvent("DISPLAY_SIZE_CHANGED", FitAgain)

ns:RegisterEvent("PLAYER_ENTERING_WORLD", function(_, isLogin, isReload)
    if not isLogin and not isReload and #ns.Roster.members > 0 and ns.Destination:IsReached() then
        Close()
    end
end)

ns:RegisterMessage(ns.MESSAGES.SAMPLED, function() -- the states and the times have changed by then: Core/ loads before
    CloseWhenArrived()
    Panel:Refresh()
end)
