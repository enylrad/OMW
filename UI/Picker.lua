--[[----------------------------------------------------------------------------
    OMW? - Picker
    The plaque with where the group goes. A click on it opens a menu: the first
    line goes with the leader or with the finder, and the rest is chosen by hand.
    The dungeons, the cities and the towns have a menu each, beside it. The last
    line is the player.

    The game opens and closes the menus, and scrolls them. They take the looks from
    here, so that they go with the panel.
------------------------------------------------------------------------------]]

local _, ns = ...
local L, Theme = ns.L, ns.Theme

local Picker = {}
ns.Picker = Picker

local WIDTH = 248 -- the plaque, and the first menu at least
local ORNAMENT_WIDTH = 16 -- of each end of the plaque
local ARROW_WIDTH, ARROW_HEIGHT = 12, 5
local HALF_TURN = math.pi
local KIND_SIZE = 18
local KIND_MARGIN = 6 -- after the picture
local LINE_HEIGHT = 14 -- each of the two of the plaque
local TEXT_RISE = 2 -- over the middle of the plaque, so that no letter that hangs reaches its edge
local TEXT_WIDTH = WIDTH - 2 * ORNAMENT_WIDTH - KIND_SIZE - 2 * KIND_MARGIN - ARROW_WIDTH
local FIT_WIDTH = TEXT_WIDTH - 2 -- of a text made smaller, as the game rounds the size of the letters
local LIST_HEIGHT = 300 -- of the dungeons and of the towns: fifteen lines. What does not fit is scrolled
local LIST_PADDING = 8
local LEATHER_ALPHA = 0.6 -- over black, so that the list is darker than the panel under it
local NAME_LEFT = 20 -- the place of the check
local DETAIL_MARGIN = 12 -- between a name and what is said of it, at least

local UNFOLD_SECONDS = 0.16 -- of a menu that opens, and of the arrow of the plaque that turns
local UNFOLD_START = 0.55 -- how much of a menu is there at once
local ENTER_SECONDS = 0.22 -- of what was chosen, into the plaque
local ENTER_RISE = 7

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

--- Opens a menu little by little: the first one down from the plaque, and the others out to their side. The game lets
--- nobody animate its menus, so their size changes, and what is out of it is not drawn. They close at once.
--- @param menu table the one of the game, which is given as big as it will be
local function Unfold(menu, clock)
    local width, height = menu:GetSize()
    local isFirst = menu:GetOwnerRegion() ~= nil -- the others belong to a line of the one before
    menu:SetClipsChildren(true)
    ns.Motion.Play(clock, UNFOLD_SECONDS, function(progress)
        local part = UNFOLD_START + (1 - UNFOLD_START) * progress
        menu:SetSize(isFirst and width or width * part, isFirst and height * part or height)
        menu:SetAlpha(progress)
        if progress == 1 then
            menu:SetClipsChildren(false)
        end
    end)
end

function look:Generate()
    AddLayer(self, 0, 0):SetColorTexture(unpack(Theme.BRONZE))
    AddLayer(self, 1, Theme.BORDER_WIDTH):SetColorTexture(unpack(Theme.BLACK))
    local leather = AddLayer(self, 2, Theme.BORDER_WIDTH)
    leather:SetAtlas(Theme.LEATHER)
    leather:SetAlpha(LEATHER_ALPHA)

    self:SetAlpha(0)
    local clock = self:AttachFrame("Frame")
    clock:SetScript("OnUpdate", function() -- by then the menu has its lines and its place
        Unfold(self, clock)
    end)
    clock:SetScript("OnHide", function() -- the game uses the frame again for the menus of others
        self:SetClipsChildren(false)
        self:SetAlpha(1)
    end)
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

--- Shows on a texture the picture of a kind of destination.
--- @param kind string|nil see Destination.kind
local function SetKind(texture, kind)
    local cell = Theme.KIND_CELLS[kind or "NONE"]
    texture:SetTexture(Theme.KINDS)
    texture:SetTexCoord((cell - 1) / Theme.KINDS_WIDTH, cell / Theme.KINDS_WIDTH, 0, 1)
    texture:SetVertexColor(unpack(Theme.GOLD))
    texture:SetSize(KIND_SIZE, KIND_SIZE)
end

--- Adds a line to a menu.
--- @param line table { name, detail, kind, isChosen, choose, value }: what it says and what is told of it at its end,
---   the kind of its picture, whether the player goes there already, and what a click does, with the value. Without
---   that, it is a line that opens another menu
--- @return table line the one of the game, where the lines of its own menu are added
local function AddLine(list, line)
    local added = list:CreateButton(line.name, line.choose, line.value)
    added:AddInitializer(function(button)
        local nameLeft = line.kind and NAME_LEFT + KIND_SIZE + KIND_MARGIN or NAME_LEFT
        button.highlight:SetAtlas(Theme.STRIPE)
        button.fontString:SetPoint("LEFT", nameLeft, 0)
        if line.isChosen then
            local check = button:AttachTexture()
            check:SetAtlas(Theme.CHECK, true)
            check:SetPoint("LEFT")
        end
        if line.kind then
            local picture = button:AttachTexture()
            SetKind(picture, line.kind)
            picture:SetPoint("LEFT", NAME_LEFT, 0)
        end
        local detail = button:AttachFontString()
        detail:SetHeight(button.fontString:GetHeight())
        detail:SetTextToFit(line.detail or "")
        detail:SetTextColor(unpack(Theme.MUTED))
        detail:SetPoint("RIGHT")
        local width = nameLeft + button.fontString:GetWidth() + DETAIL_MARGIN + detail:GetWidth()
        return width, button.fontString:GetHeight() -- the size that the game gives the line
    end)
    return added
end

--- Adds a line that opens another menu beside this one.
--- @param lines table[] the ones of that menu, see AddLine. Without any there is no menu
local function AddMenu(list, name, kind, lines)
    if #lines == 0 then
        return
    end
    local isChosen = false
    for _, line in ipairs(lines) do
        isChosen = isChosen or line.isChosen
    end
    local menu = AddLine(list, { name = name, kind = kind, isChosen = isChosen })
    menu:SetScrollMode(LIST_HEIGHT)
    for _, line in ipairs(lines) do
        AddLine(menu, line)
    end
end

local function GetDungeonLines(chosen)
    local lines = {}
    for i, dungeon in ipairs(ns.Destination:GetDungeons()) do
        lines[i] = {
            name = dungeon.name,
            detail = DescribeLevels(dungeon),
            isChosen = dungeon.activity == chosen,
            choose = function(activity)
                ns.Destination:Choose(activity)
            end,
            value = dungeon.activity,
        }
    end
    return lines
end

--- @param towns table[] see Destination:GetTowns
--- @param chosen number|nil the area of the one where the player goes already
--- @param hasZone boolean whether the zone of each one is told
local function GetTownLines(towns, chosen, hasZone)
    local lines = {}
    for i, town in ipairs(towns) do
        lines[i] = {
            name = town.name,
            detail = hasZone and town.zone or nil,
            isChosen = town.area == chosen,
            choose = function(area)
                ns.Destination:ChooseTown(area)
            end,
            value = town.area,
        }
    end
    return lines
end

-- Where "Automatic" comes from.
local SOURCES = { LEADER = "PICKER_LEADER", FINDER = "PICKER_FINDER" }

local function FillList(_, list)
    local activity, area = ns.Destination:GetChosen()
    local isPlayer = ns.Destination.kind == "PLAYER"
    local cities, towns = ns.Destination:GetTowns()
    list:SetMinimumWidth(WIDTH)
    AddLine(list, {
        name = L["PICKER_AUTOMATIC"],
        detail = L[SOURCES[ns.Destination:GetSource()] or "PICKER_NOTHING"],
        isChosen = not activity and not area and not isPlayer,
        choose = function()
            ns.Destination:Choose(nil)
        end,
    })
    list:CreateTitle(L["PICKER_BY_HAND"])
    AddMenu(list, L["PICKER_DUNGEONS"], "DUNGEON", GetDungeonLines(activity))
    AddMenu(list, L["PICKER_CITIES"], "CITY", GetTownLines(cities, area, false)) -- a city has its own name as its zone
    AddMenu(list, L["PICKER_TOWNS"], "TOWN", GetTownLines(towns, area, true))
    AddLine(list, {
        name = L["PICKER_PLAYER"],
        detail = L["PICKER_PLAYER_PLACE"],
        kind = "PLAYER",
        isChosen = isPlayer,
        choose = function()
            ns.Destination:ChoosePlayer()
        end,
    })
end

--------------------------------------------------------------------------------
-- The plaque
--------------------------------------------------------------------------------

--- Turns the arrow of the plaque: up while the menu is open, and down when it is not.
--- @param angle number where it ends, in radians
local function Turn(picker, arrow, angle)
    local start = picker.angle or 0
    ns.Motion.Play(picker, UNFOLD_SECONDS, function(progress)
        picker.angle = start + (angle - start) * progress
        arrow:SetRotation(picker.angle)
    end)
end

--- Creates the plaque. It has no place yet, and Picker:Update says in it where the group goes.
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

    picker.content = CreateFrame("Frame", nil, picker)
    picker.content:SetSize(WIDTH, Theme.PLAQUE_HEIGHT)
    picker.content:SetPoint("CENTER")
    picker.kind = picker.content:CreateTexture(nil, "OVERLAY")
    picker.kind:SetPoint("LEFT", ORNAMENT_WIDTH, 0)
    local function AddText(font, point)
        local text = picker.content:CreateFontString(nil, "OVERLAY", font)
        text:SetPoint(point, picker.kind, "RIGHT", KIND_MARGIN, TEXT_RISE)
        text:SetSize(TEXT_WIDTH, LINE_HEIGHT)
        text:SetJustifyH("LEFT")
        text:SetWordWrap(false)
        return text
    end
    picker.name = AddText("GameFontHighlight", "TOPLEFT")
    picker.title = AddText("GameFontNormalSmall", "BOTTOMLEFT")

    picker.menuMixin = look
    picker:SetupMenu(FillList)
    picker:RegisterCallback(DropdownButtonMixin.Event.OnMenuOpen, function()
        Turn(picker, arrow, HALF_TURN)
    end, picker)
    picker:RegisterCallback(DropdownButtonMixin.Event.OnMenuClose, function()
        Turn(picker, arrow, 0)
    end, picker)
    picker:SetScript("OnHide", picker.CloseMenu)
    return picker
end

--- Writes a text of the plaque, smaller if it does not fit: two dungeons can differ only in their last word.
local function SetFitted(text, words)
    text:SetTextScale(1)
    text:SetText(words)
    local width = text:GetUnboundedStringWidth()
    if width > TEXT_WIDTH then
        text:SetTextScale(FIT_WIDTH / width)
    end
end

-- What the plaque says over the name, by the kind of destination.
local TITLES = { DUNGEON = "PICKER_TITLE_DUNGEON", CITY = "PICKER_TITLE_CITY", TOWN = "PICKER_TITLE_TOWN" }

--- Says in the plaque where the group goes now. Another destination comes into it from below.
function Picker:Update(picker)
    local kind, name = ns.Destination.kind, ns.Destination.name
    SetKind(picker.kind, kind)
    local title = ns.Destination.isFromLeader and "PICKER_TITLE_LEADER" or TITLES[kind] or "PICKER_TITLE"
    SetFitted(picker.title, L[title])
    name = name or L[kind == "PLAYER" and "PICKER_PLAYER" or "PICKER_CHOOSE"]
    SetFitted(picker.name, name)
    if picker.shown and picker.shown ~= name then
        ns.Motion.Play(picker.content, ENTER_SECONDS, function(progress)
            picker.content:SetPoint("CENTER", 0, -ENTER_RISE * (1 - progress))
            picker.content:SetAlpha(progress)
        end)
    end
    picker.shown = name
end
