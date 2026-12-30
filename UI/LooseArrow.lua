--[[----------------------------------------------------------------------------
    OMW? - LooseArrow
    The arrow of the way out of the panel: bigger, without a frame, and where the
    player drags it. It is there also with the panel closed, so it says too how long
    the player needs, with the same range as their line of the panel.

    It has no buttons. The right one of the mouse opens a menu with its size, and
    what leaves it still where it is or puts it back in the panel.
------------------------------------------------------------------------------]]

local _, ns = ...
local L, Theme, Help, Row, GuideStrip = ns.L, ns.Theme, ns.Help, ns.Row, ns.GuideStrip

local LooseArrow = ns:NewModule("LooseArrow")

local PERCENT = 100
local ARROW_SIZE = 64 -- as big as the player has it when they have not touched its size
local BIG_TEXT_FROM = 90 -- the size of the arrow from which the texts are bigger too

local TEXT_WIDTH = 260
local TEXT_GAP = 2 -- between the lines
local TEXT_HEIGHT = 50 -- of the three, so that they do not go out of the screen

local FIRST_HEIGHT = 180 -- over the middle of the screen, until the player drags it

local frame -- nil until the first time that it is loose

--------------------------------------------------------------------------------
-- The arrow
--------------------------------------------------------------------------------

--- Its place is the one of its middle, so that it grows and shrinks to every side.
local function Place(saved)
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "CENTER", saved.centerX, saved.centerY)
end

--- Lets the player drag it, unless they left it still.
local function MakeMovable(saved)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:SetClampRectInsets(0, 0, 0, -TEXT_HEIGHT)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    local isMoving = false
    frame:SetScript("OnDragStart", function()
        if not saved.isLocked then
            isMoving = true
            frame:StartMoving()
        end
    end)
    frame:SetScript("OnDragStop", function()
        if isMoving then
            isMoving = false
            frame:StopMovingOrSizing()
            local x, y = frame:GetCenter()
            local middleX, middleY = UIParent:GetCenter()
            saved.centerX, saved.centerY = x - middleX, y - middleY
            Place(saved)
        end
    end)
end

local function DescribeSize(percent)
    return L["ARROW_SIZE"]:format(percent)
end

--- Adds the slider of the game with the size, which changes the arrow while it is dragged.
local function AddSize(menu)
    local options, event = ns.Options, MinimalSliderWithSteppersMixin.Event.OnValueChanged
    local line = menu:CreateTemplate("MinimalSliderWithSteppersTemplate")
    line:AddInitializer(function(slider)
        local steps = (options.MAX_ARROW_SIZE - options.MIN_ARROW_SIZE) / options.ARROW_SIZE_STEP
        slider:Init(options:Get("arrowSize"), options.MIN_ARROW_SIZE, options.MAX_ARROW_SIZE, steps, {
            [MinimalSliderWithSteppersMixin.Label.Top] = DescribeSize,
        })
        slider:RegisterCallback(event, function(_, percent)
            options:Set("arrowSize", percent)
        end, LooseArrow)
    end)
    line:AddResetter(function(slider) -- the game uses it again for other menus
        slider:UnregisterCallback(event, LooseArrow)
        slider:Release()
    end)
end

--- Opens the menu of the right button, with the one of the game.
local function OpenMenu(saved)
    MenuUtil.CreateContextMenu(frame, function(_, menu)
        AddSize(menu)
        menu:CreateCheckbox(L["ARROW_LOCK"], function()
            return saved.isLocked
        end, function()
            saved.isLocked = not saved.isLocked
        end)
        menu:CreateButton(L["ARROW_DOCK"], function()
            LooseArrow:SetLoose(false)
        end)
    end)
end

local function Create(saved)
    frame = CreateFrame("Button", nil, UIParent)
    frame:Hide()
    GuideStrip.AddSign(frame)
    ns.Arrow.HideShadow(frame.arrow)
    frame.spot:SetPoint("CENTER")
    frame.title:SetPoint("TOP", frame, "BOTTOM")
    frame.detail:SetPoint("TOP", frame.title, "BOTTOM", 0, -TEXT_GAP)
    frame.time = Row.CreateText(frame, "GameFontHighlightSmall")
    frame.time:SetPoint("TOP", frame.detail, "BOTTOM", 0, -TEXT_GAP)
    frame.time:SetTextColor(unpack(Theme.MUTED))
    frame.texts[#frame.texts + 1] = frame.time
    for _, text in ipairs(frame.texts) do
        text:SetWidth(TEXT_WIDTH)
        text:SetJustifyH("CENTER")
    end
    MakeMovable(saved)
    frame:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    frame:SetScript("OnClick", function(_, mouseButton)
        if mouseButton == "RightButton" then
            OpenMenu(saved)
        else
            GuideStrip.ToggleWay(frame)
        end
    end)
    Place(saved)
end

--- Gives it the size that the player chose.
local function Resize()
    local size = ARROW_SIZE * ns.Options:Get("arrowSize") / PERCENT
    if frame.side ~= size then
        local font = size >= BIG_TEXT_FROM and "GameFontHighlight" or "GameFontHighlightSmall"
        frame:SetSize(size, size)
        frame.title:SetFontObject(font)
        frame.title:SetTextColor(unpack(Theme.GOLD)) -- a font brings its color
        frame.detail:SetFontObject(font)
        GuideStrip.SetArrowSize(frame, size)
    end
end

--------------------------------------------------------------------------------
-- When it is there
--------------------------------------------------------------------------------

--- Returns whether the player wants the arrow out of the panel.
function LooseArrow:IsLoose()
    return self.saved.isLoose
end

--- Shows it while it is loose and there is a way to tell.
local function Refresh()
    local saved = LooseArrow.saved
    local isWanted = saved.isLoose and ns.Options:Get("showsArrow")
    if isWanted and not frame then
        Create(saved)
    end
    if frame then
        Resize()
        local isThere = isWanted and GuideStrip.FillSign(frame)
        local time = isThere and not frame.hasArrived and Help.DescribeTime(ns.Roster.members[1])
        frame.time:SetText(time and L["ARROW_TIME"]:format(time) or "")
        frame:SetShown(isThere)
    end
end

--- Takes the arrow out of the panel, or puts it back there. It flies from one place to the other.
function LooseArrow:SetLoose(isLoose)
    local before = GuideStrip.GetPlace(isLoose and ns.Panel.frame.guide or frame)
    self.saved.isLoose = isLoose
    Refresh()
    if isLoose then
        ns.Panel:Refresh()
    else
        ns.Panel:SetOpen(true)
    end
    local sign = isLoose and frame or ns.Panel.frame.guide
    if before and sign:IsVisible() then
        GuideStrip.FlyFrom(sign, before)
    end
end

function LooseArrow:OnInitialize()
    self.saved = ns.Database:Section("arrow", {
        isLoose = false,
        isLocked = false,
        centerX = 0,
        centerY = FIRST_HEIGHT,
    })
end

ns:RegisterMessage(ns.MESSAGES.SAMPLED, Refresh)
ns:RegisterMessage(ns.MESSAGES.DESTINATION_CHANGED, Refresh)
ns:RegisterMessage(ns.MESSAGES.FLIGHT_CHANGED, Refresh)
ns:RegisterMessage(ns.MESSAGES.TELEPORT_CHANGED, Refresh)
ns:RegisterMessage(ns.MESSAGES.MEMBER_LEFT, Refresh)
ns:RegisterMessage(ns.MESSAGES.OPTION_CHANGED, Refresh)
