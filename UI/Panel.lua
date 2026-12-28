--[[----------------------------------------------------------------------------
    OMW? - Panel
    The window with the group. /omw opens and closes it, and while it is open it
    is on the screen only when there is a group. It remembers both that and where
    the player left it.
------------------------------------------------------------------------------]]

local _, ns = ...
local L, Theme = ns.L, ns.Theme

local Panel = ns:NewModule("Panel")

local WIDTH = 338
local PLAQUE_WIDTH = 250
local PLAQUE_MARGIN = 6 -- above and below
local CONTENT_TOP = Theme.WINDOW_TOP + PLAQUE_MARGIN + Theme.PLAQUE_HEIGHT + PLAQUE_MARGIN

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
    label:SetText(L["PANEL_GROUP"])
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
    frame:SetSize(WIDTH, CONTENT_TOP + Theme.WINDOW_BOTTOM)
    frame.TitleContainer.TitleText:SetFontObject(GameFontHighlight)
    frame.TitleContainer.TitleText:SetText("OMW?")

    local leather = frame:CreateTexture(nil, "BACKGROUND")
    leather:SetAtlas(Theme.LEATHER)
    leather:SetPoint("TOPLEFT", Theme.WINDOW_LEFT, -Theme.WINDOW_TOP)
    leather:SetPoint("BOTTOMRIGHT", -Theme.WINDOW_RIGHT, Theme.WINDOW_BOTTOM)

    CreatePlaque(frame)
    CreateCloseButton(frame)
    MakeMovable(frame, saved)
    return frame
end

--------------------------------------------------------------------------------
-- When it is there
--------------------------------------------------------------------------------

function Panel:Refresh()
    local isShown = self.saved.isOpen and #ns.Roster.members > 0
    if isShown and not self.frame then
        self.frame = CreateWindow(self.saved)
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

local function OnGroupChanged()
    Panel:Refresh()
end
ns:RegisterMessage(ns.MESSAGES.MEMBER_JOINED, OnGroupChanged)
ns:RegisterMessage(ns.MESSAGES.MEMBER_LEFT, OnGroupChanged)
