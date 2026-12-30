--[[----------------------------------------------------------------------------
    OMW? - Picker
    The plaque with where the group goes. A click on it opens the list of what
    there is: the first line goes with the finder, and any other one is chosen by
    hand, be it a dungeon, a city or a town.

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
local DETAIL_MARGIN = 12 -- between a name and what is said of it, at least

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

local function ChooseTown(area)
    ns.Destination:ChooseTown(area)
end

--- Adds a line that chooses where to go, and says something else at its end.
--- @param choose function what a click does, with the value
--- @param value number|nil
--- @param isChosen boolean whether it is where the player goes already
local function AddLine(list, name, detail, choose, value, isChosen)
    local line = list:CreateButton(name, choose, value)
    line:AddInitializer(function(button)
        button.highlight:SetAtlas(Theme.STRIPE)
        button.fontString:SetPoint("LEFT", NAME_LEFT, 0)
        if isChosen then
            local check = button:AttachTexture()
            check:SetAtlas(Theme.CHECK, true)
            check:SetPoint("LEFT")
        end
        local detailText = button:AttachFontString()
        detailText:SetHeight(button.fontString:GetHeight())
        detailText:SetTextToFit(detail)
        detailText:SetTextColor(unpack(Theme.MUTED))
        detailText:SetPoint("RIGHT")
        local width = NAME_LEFT + button.fontString:GetWidth() + DETAIL_MARGIN + detailText:GetWidth()
        return width, button.fontString:GetHeight() -- the size that the game gives the line
    end)
end

--- Adds the lines of some towns under a title, if there is any.
--- @param chosen number|nil the area of the one where the player goes already
local function AddTowns(list, title, towns, chosen)
    if #towns > 0 then
        list:CreateTitle(title)
    end
    for _, town in ipairs(towns) do
        AddLine(list, town.name, town.zone or "", ChooseTown, town.area, town.area == chosen)
    end
end

local function FillList(_, list)
    local activity, area = ns.Destination:GetChosen()
    list:SetMinimumWidth(WIDTH)
    list:SetScrollMode(LIST_HEIGHT)
    AddLine(list, L["PICKER_AUTOMATIC"], L["PICKER_FINDER"], Choose, nil, not activity and not area)
    list:CreateTitle(L["PICKER_DUNGEONS"])
    for _, dungeon in ipairs(ns.Destination:GetDungeons()) do
        local isChosen = dungeon.activity == activity
        AddLine(list, dungeon.name, DescribeLevels(dungeon), Choose, dungeon.activity, isChosen)
    end
    local cities, towns = ns.Destination:GetTowns()
    for _, city in ipairs(cities) do
        city.zone = nil -- it has its own name
    end
    AddTowns(list, L["PICKER_CITIES"], cities, area)
    AddTowns(list, L["PICKER_TOWNS"], towns, area)
end

--------------------------------------------------------------------------------
-- The plaque
--------------------------------------------------------------------------------

--- Creates the plaque. It has no place yet, and picker.label says where the group goes.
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
