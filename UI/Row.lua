--[[----------------------------------------------------------------------------
    OMW? - Row
    What the panel says of a player, in two lines: who and how long they need, and
    under it what is known of them, with its icon. Pointing at it shows more. At
    the right of the second line is the time with a hearthstone, if it is worth
    it, and where the panel is wide there is something else before it.
------------------------------------------------------------------------------]]

local _, ns = ...
local Theme = ns.Theme

local Row = {
    HEIGHT = 33,
    MARGIN = 8, -- at both sides, and between its pieces
}
ns.Row = Row

local ICON_SIZE = 26
Row.TEXT_LEFT = Row.MARGIN + ICON_SIZE + Row.MARGIN -- where the texts begin, with the icon in the middle of the rest
local TEXT_MARGIN = 3 -- over the first line and under the second one

local LINK_SIZE = 11 -- both arrows together
local LINK_MARGIN = 5 -- from the name
local GEAR_SIZE = 13
local GEAR_MARGIN = 4 -- from the arrows

local STONE_SIZE = 12
local STONE_MARGIN = 3 -- from its time

local EXTRA_FROM = 0.55 -- how wide the panel has to be before there is room for it, from 0 to 1

local DIVIDER_HEIGHT = 7

local pointed -- the row under the mouse, or nil

--- A text in one line, cut where it does not fit.
--- @param font string|nil name of a font of the game
function Row.CreateText(frame, font)
    local text = frame:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    return text
end

--- Draws the line that divides the panel, at the top of a frame.
function Row.AddDivider(frame)
    local divider = frame:CreateTexture(nil, "ARTWORK")
    divider:SetAtlas(Theme.DIVIDER)
    divider:SetHeight(DIVIDER_HEIGHT)
    divider:SetPoint("TOPLEFT")
    divider:SetPoint("TOPRIGHT")
end

--- Makes a piece of a window answer to the mouse. The game then keeps the clicks from the window behind, so the piece
--- drags it too.
function Row.LetDrag(piece, window)
    piece:EnableMouse(true)
    piece:RegisterForDrag("LeftButton")
    piece:SetScript("OnDragStart", window:GetScript("OnDragStart"))
    piece:SetScript("OnDragStop", window:GetScript("OnDragStop"))
end

--- Makes a row show its help while the mouse is on it, and drag the window.
local function FollowMouse(row, window)
    Row.LetDrag(row, window)
    row:SetScript("OnEnter", function()
        pointed = row
        row.showHelp(row)
    end)
    local function Leave()
        if pointed == row then
            pointed = nil
            GameTooltip:Hide()
        end
    end
    row:SetScript("OnLeave", Leave)
    row:SetScript("OnHide", Leave)
end

--- Adds the arrows that tell who has the addon, hidden: row.received and row.sent.
local function AddLink(row)
    row.received, row.sent = row:CreateTexture(nil, "ARTWORK"), row:CreateTexture(nil, "ARTWORK")
    for i, arrow in ipairs({ row.received, row.sent }) do
        arrow:SetTexture(Theme.LINK)
        arrow:SetTexCoord((i - 1) / 2, i / 2, 0, 1)
        arrow:SetSize(LINK_SIZE / 2, LINK_SIZE)
        arrow:Hide()
    end
    row.sent:SetPoint("LEFT", row.received, "RIGHT")
end

--- Adds the sign of the gear after the arrows, hidden: row.gear.
local function AddGear(row)
    row.gear = row:CreateTexture(nil, "ARTWORK")
    row.gear:SetTexture(Theme.GEAR)
    row.gear:SetSize(GEAR_SIZE, GEAR_SIZE)
    row.gear:SetPoint("LEFT", row.sent, "RIGHT", GEAR_MARGIN, 0)
    row.gear:Hide()
end

--- Adds the time with a hearthstone and its icon, hidden: row.stoneTime and row.stone.
local function AddStone(row)
    row.stoneTime = Row.CreateText(row, "GameFontHighlightSmall")
    row.stoneTime:SetPoint("BOTTOMRIGHT", -Row.MARGIN, TEXT_MARGIN)
    row.stone = row:CreateTexture(nil, "ARTWORK")
    row.stone:SetTexture(Theme.HEARTHSTONE)
    row.stone:SetSize(STONE_SIZE, STONE_SIZE)
    row.stone:SetPoint("RIGHT", row.stoneTime, "LEFT", -STONE_MARGIN, 0)
    row.stone:Hide()
end

--- Puts the arrows after the name, or where it is cut.
local function PlaceLink(row)
    local width = math.min(row.name:GetStringWidth(), row.name:GetWidth())
    row.received:SetPoint("LEFT", row.name, "LEFT", width + LINK_MARGIN, 0)
end

--- Creates a row with the texts row.name, row.time, row.state and row.extra, and the icon of no data. It has no place
--- yet.
--- @param window table the panel, which the row drags
--- @param hasStripe boolean true for one of every two
--- @param timeWidth number what the name leaves at its right
--- @param showHelp fun(row: table) what to do when the mouse points at it
function Row.Create(window, hasStripe, timeWidth, showHelp)
    local row = CreateFrame("Button", nil, window)
    row:SetHeight(Row.HEIGHT)
    if hasStripe then
        local stripe = row:CreateTexture(nil, "BACKGROUND")
        stripe:SetAtlas(Theme.STRIPE)
        stripe:SetAllPoints()
    end
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetTexture(Theme.STATE_ICONS)
    row.icon:SetSize(ICON_SIZE, ICON_SIZE)
    row.icon:SetPoint("LEFT", Row.MARGIN, 0)
    row.name = Row.CreateText(row)
    row.name:SetPoint("TOPLEFT", Row.TEXT_LEFT, -TEXT_MARGIN)
    row.name:SetPoint("TOPRIGHT", -(timeWidth + 2 * Row.MARGIN), -TEXT_MARGIN)
    row.state = Row.CreateText(row, "GameFontHighlightSmall")
    row.state:SetPoint("BOTTOMLEFT", Row.TEXT_LEFT, TEXT_MARGIN)
    row.state:SetPoint("BOTTOMRIGHT", -Row.MARGIN, TEXT_MARGIN)
    row.extra = Row.CreateText(row, "GameFontHighlightSmall")
    row.extra:SetPoint("BOTTOMRIGHT", -Row.MARGIN, TEXT_MARGIN)
    row.extra:Hide()
    row.time = Row.CreateText(row)
    row.time:SetPoint("TOPRIGHT", -Row.MARGIN, -TEXT_MARGIN)
    row.time:SetWidth(timeWidth)
    row.time:SetJustifyH("RIGHT")
    row.timeWidth = timeWidth
    AddLink(row)
    AddGear(row)
    AddStone(row)
    row.showHelp = showHelp
    Row.SetIcon(row, nil, false)
    FollowMouse(row, window)
    return row
end

--- Shows the icon of a state.
--- @param state string|nil see Status:Get. Without one it is the icon of no data: nobody knows yet what they do
--- @param isOld boolean true if it is not of now
function Row.SetIcon(row, state, isOld)
    local cell = Theme.STATE_ICON_CELLS[state or "NO_DATA"]
    local size = 1 / Theme.STATE_ICONS_SIDE
    local left, top = (cell[2] - 1) * size, (cell[1] - 1) * size
    row.icon:SetTexCoord(left, left + size, top, top + size)
    row.icon:SetDesaturated(isOld)
end

--- Shows after the name, which is written already, if the addon of the player receives and sends, and if the gear of
--- who is in the row is worn. That is known only of who has arrows.
--- @param hasLink boolean false for no arrows
--- @param isReceived boolean true if something reaches the player
--- @param isSent boolean true if what the player sends reaches the others
--- @param warning string|nil see Gear:GetWarning
function Row.SetSigns(row, hasLink, isReceived, isSent, warning)
    local sign = hasLink and Theme.GEAR_WARNINGS[warning]
    local taken = row.timeWidth + 2 * Row.MARGIN + (hasLink and LINK_MARGIN + LINK_SIZE or 0)
    taken = taken + (sign and GEAR_MARGIN + GEAR_SIZE or 0)
    row.name:SetPoint("TOPRIGHT", -taken, -TEXT_MARGIN)
    row.gear:SetShown(sign and true or false)
    if sign then
        row.gear:SetTexCoord((sign.cell - 1) / 2, sign.cell / 2, 0, 1)
        row.gear:SetVertexColor(unpack(sign.color))
    end
    row.received:SetShown(hasLink)
    row.sent:SetShown(hasLink)
    if hasLink then
        PlaceLink(row)
        row.received:SetVertexColor(unpack(isReceived and Theme.LINK_ON or Theme.LINK_OFF))
        row.sent:SetVertexColor(unpack(isSent and Theme.LINK_ON or Theme.LINK_OFF))
    end
end

--- Shows the time that somebody needs with their hearthstone. The rest of the line is not in its place until
--- Row.SetOpenness.
--- @param text string|nil nothing without it
--- @param color table|nil one of ns.Theme
function Row.SetStone(row, text, color)
    row.stoneTime:SetText(text or "")
    row.stoneTime:SetTextColor(unpack(color or Theme.HEARTHSTONE_COLOR))
    row.stone:SetShown(text ~= nil)
end

--- What a piece takes at the right of the second line, from what is before it.
local function GetTaken(text, iconWidth)
    local width = text:GetStringWidth()
    return width > 0 and width + iconWidth + Row.MARGIN or 0
end

--- Fits the pieces of a row in the width of the panel, or after they change. It runs on every frame while it widens.
--- @param openness number from 0, as narrow as it gets, to 1
function Row.SetOpenness(row, openness)
    local stone = GetTaken(row.stoneTime, STONE_MARGIN + STONE_SIZE)
    local extra = GetTaken(row.extra, 0) * openness
    row.state:SetPoint("BOTTOMRIGHT", -(Row.MARGIN + stone + extra), TEXT_MARGIN)
    row.extra:SetPoint("BOTTOMRIGHT", -(Row.MARGIN + stone), TEXT_MARGIN)
    row.extra:SetShown(openness > EXTRA_FROM)
    row.extra:SetAlpha(math.max(0, openness - EXTRA_FROM) / (1 - EXTRA_FROM))
    PlaceLink(row)
end

--- Tells again what the help of a row says, if the mouse is still there. For after it changes.
function Row.RefreshHelp(row)
    if pointed == row then
        row.showHelp(row)
    end
end
