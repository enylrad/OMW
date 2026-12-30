--[[----------------------------------------------------------------------------
    OMW? - LooseArrow
    The arrow of the way out of the panel: bigger, without a frame, and where the
    player drags it. It is there also with the panel closed.

    With the mouse over it there is a button that puts it back. The right button of
    the mouse offers that too, and to leave it still where it is.
------------------------------------------------------------------------------]]

local _, ns = ...
local L, GuideStrip = ns.L, ns.GuideStrip

local LooseArrow = ns:NewModule("LooseArrow")

-- How big the arrow is with each size of the options, and the font of what is under it.
local SIZES = {
    SMALL = { arrow = 76, font = "GameFontHighlightSmall" },
    MEDIUM = { arrow = 106, font = "GameFontHighlight" },
    BIG = { arrow = 146, font = "GameFontHighlightLarge" },
}

local TEXT_WIDTH = 260
local TEXT_GAP = 2 -- between both lines
local TEXT_HEIGHT = 36 -- of both, so that they do not go out of the screen

local FIRST_HEIGHT = 180 -- over the middle of the screen, until the player drags it

local frame -- nil until the first time that it is loose

--------------------------------------------------------------------------------
-- The arrow
--------------------------------------------------------------------------------

local function Place(saved)
    frame:ClearAllPoints()
    frame:SetPoint(saved.point, UIParent, saved.relativePoint, saved.x, saved.y)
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
            local point, _, relativePoint, x, y = frame:GetPoint(1)
            saved.point, saved.relativePoint, saved.x, saved.y = point, relativePoint, x, y
        end
    end)
end

local function PutBack()
    LooseArrow:SetLoose(false)
end

--- Adds the button that puts it back, only seen with the mouse over it or over the arrow.
local function AddButton()
    local button = GuideStrip.CreateButton(frame, 2, "ARROW_DOCK", PutBack)
    button:SetPoint("LEFT", frame, "RIGHT")
    button:SetAlpha(0)
    local function Look()
        button:SetAlpha((frame:IsMouseOver() or button:IsMouseOver()) and 1 or 0)
    end
    for _, piece in ipairs({ frame, button }) do
        piece:HookScript("OnEnter", Look)
        piece:HookScript("OnLeave", Look)
    end
end

--- Opens the menu of the right button, with the one of the game.
local function OpenMenu(saved)
    MenuUtil.CreateContextMenu(frame, function(_, menu)
        menu:CreateCheckbox(L["ARROW_LOCK"], function()
            return saved.isLocked
        end, function()
            saved.isLocked = not saved.isLocked
        end)
        menu:CreateButton(L["ARROW_DOCK"], PutBack)
    end)
end

local function Create(saved)
    frame = CreateFrame("Button", nil, UIParent)
    frame:Hide()
    GuideStrip.AddSign(frame)
    frame.spot:SetPoint("CENTER")
    frame.title:SetPoint("TOP", frame, "BOTTOM")
    frame.detail:SetPoint("TOP", frame.title, "BOTTOM", 0, -TEXT_GAP)
    for _, text in ipairs({ frame.title, frame.detail }) do
        text:SetWidth(TEXT_WIDTH)
        text:SetJustifyH("CENTER")
    end
    AddButton()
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
    local size = SIZES[ns.Options:Get("arrowSize")]
    if frame.side ~= size.arrow then
        frame:SetSize(size.arrow, size.arrow)
        frame.title:SetFontObject(size.font)
        frame.title:SetTextColor(unpack(ns.Theme.GOLD)) -- a font brings its color
        frame.detail:SetFontObject(size.font)
        GuideStrip.SetArrowSize(frame, size.arrow)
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
        frame:SetShown(isWanted and GuideStrip.FillSign(frame))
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
        point = "CENTER",
        relativePoint = "CENTER",
        x = 0,
        y = FIRST_HEIGHT,
    })
end

ns:RegisterMessage(ns.MESSAGES.SAMPLED, Refresh)
ns:RegisterMessage(ns.MESSAGES.DESTINATION_CHANGED, Refresh)
ns:RegisterMessage(ns.MESSAGES.FLIGHT_CHANGED, Refresh)
ns:RegisterMessage(ns.MESSAGES.TELEPORT_CHANGED, Refresh)
ns:RegisterMessage(ns.MESSAGES.MEMBER_LEFT, Refresh)
ns:RegisterMessage(ns.MESSAGES.OPTION_CHANGED, Refresh)
