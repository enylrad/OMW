--[[----------------------------------------------------------------------------
    OMW? - Picker
    The plaque with the dungeon of the group. A click on it opens the list of the
    dungeons of the finder: the first line goes with the finder, and any other
    one is chosen by hand.

    The game opens and closes the list, and scrolls it. It takes the looks from
    here, so that it goes with the panel.
------------------------------------------------------------------------------]]

local _, ns = ...
local L, Theme = ns.L, ns.Theme

local Picker = {}
ns.Picker = Picker

local WIDTH = 248 -- the plaque, and the list at least
local ORNAMENT_WIDTH = 16 -- of each end of the plaque
local ARROW_WIDTH, ARROW_HEIGHT = 12, 5
local ARROW_MARGIN = 4 -- before the arrow
local LIST_HEIGHT = 300 -- fifteen lines. What does not fit is scrolled
local LIST_PADDING = 8
local LEATHER_ALPHA = 0.6 -- over black, so that the list is darker than the panel under it
local NAME_LEFT = 20 -- the place of the check
local LEVELS_MARGIN = 12 -- between a name and its levels, at least

--------------------------------------------------------------------------------
-- The looks of the list
--------------------------------------------------------------------------------

-- What the game asks of the looks of a menu.
local look = {}

--- Fills the list with something, so many units in from its edge.
local function AddLayer(list, level, margin)
    local layer = list:AttachTexture()
    layer:SetDrawLayer("BACKGROUND", level)
    layer:SetPoint("TOPLEFT", margin, -margin)
    layer:SetPoint("BOTTOMRIGHT", -margin, margin)
    return layer
end

function look:Generate()
    AddLayer(self, 0, 0):SetColorTexture(unpack(Theme.BRONZE))
    AddLayer(self, 1, Theme.BORDER_WIDTH):SetColorTexture(unpack(Theme.BLACK))
    local leather = AddLayer(self, 2, Theme.BORDER_WIDTH)
    leather:SetAtlas(Theme.LEATHER)
    leather:SetAlpha(LEATHER_ALPHA)
end

local inset = { left = LIST_PADDING, top = LIST_PADDING, right = LIST_PADDING, bottom = LIST_PADDING }
function look:GetInset()
    return inset
end

local noPadding = { width = 0, height = 0 }
function look:GetChildExtentPadding()
    return noPadding
end

--------------------------------------------------------------------------------
-- The list
--------------------------------------------------------------------------------

local function DescribeLevels(dungeon)
    if dungeon.minLevel == 0 then
        return ""
    elseif dungeon.maxLevel <= dungeon.minLevel then
        return tostring(dungeon.minLevel)
    end
    return L["PICKER_LEVELS"]:format(dungeon.minLevel, dungeon.maxLevel)
end

local function Choose(activity)
    ns.Destination:Choose(activity)
end

--- Adds a line that chooses a dungeon, or the one of the finder without one, and says something else at its end.
local function AddLine(list, name, detail, activity)
    local line = list:CreateButton(name, Choose, activity)
    line:AddInitializer(function(button)
        button.highlight:SetAtlas(Theme.STRIPE)
        button.fontString:SetPoint("LEFT", NAME_LEFT, 0)
        if ns.Destination:GetChosen() == activity then
            local check = button:AttachTexture()
            check:SetAtlas(Theme.CHECK, true)
            check:SetPoint("LEFT")
        end
        local detailText = button:AttachFontString()
        detailText:SetHeight(button.fontString:GetHeight())
        detailText:SetTextToFit(detail)
        detailText:SetTextColor(unpack(Theme.MUTED))
        detailText:SetPoint("RIGHT")
        local width = NAME_LEFT + button.fontString:GetWidth() + LEVELS_MARGIN + detailText:GetWidth()
        return width, button.fontString:GetHeight() -- the size that the game gives the line
    end)
end

local function FillList(_, list)
    list:SetMinimumWidth(WIDTH)
    list:SetScrollMode(LIST_HEIGHT)
    AddLine(list, L["PICKER_AUTOMATIC"], L["PICKER_FINDER"])
    list:CreateTitle(L["PICKER_BY_HAND"])
    for _, dungeon in ipairs(ns.Destination:GetDungeons()) do
        AddLine(list, dungeon.name, DescribeLevels(dungeon), dungeon.activity)
    end
end

--------------------------------------------------------------------------------
-- The plaque
--------------------------------------------------------------------------------

--- Creates the plaque. It has no place yet, and picker.label says the dungeon.
function Picker:Create(parent)
    local picker = CreateFrame("DropdownButton", nil, parent)
    picker:SetSize(WIDTH, Theme.PLAQUE_HEIGHT)
    local plaque = picker:CreateTexture(nil, "ARTWORK")
    plaque:SetAtlas(Theme.PLAQUE)
    plaque:SetAllPoints()

    local arrow = picker:CreateTexture(nil, "OVERLAY")
    arrow:SetAtlas(Theme.ARROW)
    arrow:SetSize(ARROW_WIDTH, ARROW_HEIGHT)
    arrow:SetPoint("RIGHT", -ORNAMENT_WIDTH, 0)

    picker.label = picker:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    picker.label:SetPoint("CENTER", 0, 1)
    picker.label:SetWidth(WIDTH - 2 * (ORNAMENT_WIDTH + ARROW_WIDTH + ARROW_MARGIN))
    picker.label:SetWordWrap(false)

    picker.menuMixin = look
    picker:SetupMenu(FillList)
    picker:SetScript("OnHide", picker.CloseMenu)
    return picker
end
