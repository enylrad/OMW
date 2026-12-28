--[[----------------------------------------------------------------------------
    OMW? - Row
    A line of the panel about a player: who, what is known of them and how long
    they need. Pointing at it shows more.
------------------------------------------------------------------------------]]

local _, ns = ...
local Theme = ns.Theme

local Row = {
    HEIGHT = 20,
    MARGIN = 8, -- before and after its texts
}
ns.Row = Row

local DIVIDER_HEIGHT = 7

local pointed -- the row under the mouse, or nil

--- A text in one line, cut where it does not fit.
function Row.CreateText(frame)
    local text = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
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

--- Makes a row answer to the mouse. The game then keeps the clicks from the window behind, so the row drags it too.
local function FollowMouse(row, window)
    row:EnableMouse(true)
    row:RegisterForDrag("LeftButton")
    row:SetScript("OnDragStart", window:GetScript("OnDragStart"))
    row:SetScript("OnDragStop", window:GetScript("OnDragStop"))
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

--- Creates a row with the texts row.name, row.state and row.time. It has no place yet.
--- @param window table the panel, which the row drags
--- @param hasStripe boolean true for one of every two
--- @param showHelp fun(row: table) what to do when the mouse points at it
function Row.Create(window, hasStripe, nameWidth, timeWidth, showHelp)
    local row = CreateFrame("Button", nil, window)
    row:SetHeight(Row.HEIGHT)
    if hasStripe then
        local stripe = row:CreateTexture(nil, "BACKGROUND")
        stripe:SetAtlas(Theme.STRIPE)
        stripe:SetAllPoints()
    end
    row.name = Row.CreateText(row)
    row.name:SetPoint("LEFT", Row.MARGIN, 0)
    row.name:SetWidth(nameWidth)
    row.state = Row.CreateText(row)
    row.time = Row.CreateText(row)
    row.time:SetPoint("RIGHT", -Row.MARGIN, 0)
    row.time:SetWidth(timeWidth)
    row.time:SetJustifyH("RIGHT")
    row.state:SetPoint("LEFT", row.name, "RIGHT", Row.MARGIN, 0)
    row.state:SetPoint("RIGHT", row.time, "LEFT", -Row.MARGIN, 0)
    row.showHelp = showHelp
    FollowMouse(row, window)
    return row
end

--- Tells again what the help of a row says, if the mouse is still there. For after it changes.
function Row.RefreshHelp(row)
    if pointed == row then
        row.showHelp(row)
    end
end
