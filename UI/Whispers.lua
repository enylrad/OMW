--[[----------------------------------------------------------------------------
    OMW? - The list of whispers
    The part of the panel with who wrote to the player: a line for each one, with
    where they are and how long they need. Of who nobody knows where they are, a
    button asks the game. A click on any other line asks again.
------------------------------------------------------------------------------]]

local _, ns = ...
local L, Theme, Help, Row = ns.L, ns.Theme, ns.Help, ns.Row

local WhisperList = {}
ns.WhisperList = WhisperList

local HEADER_HEIGHT = 30 -- the line that divides the panel, and the title under it
local TITLE_BOTTOM = 4
local NAME_WIDTH = 150 -- with the level
local TIME_WIDTH = 130 -- "zona de la mazmorra"
local BUTTON_WIDTH = 72
local SECONDS_PER_MINUTE = 60
local LEVEL_COLOR = CreateColor(unpack(Theme.MUTED))

--------------------------------------------------------------------------------
-- What it says
--------------------------------------------------------------------------------

--- The name of who wrote, and their level if the game tells it.
local function DescribeWriter(whisper)
    return whisper.level and whisper.key .. " " .. LEVEL_COLOR:WrapTextInColorCode(tostring(whisper.level))
        or whisper.key
end

local function GetNameColor(whisper)
    return (RAID_CLASS_COLORS[whisper.class] or HIGHLIGHT_FONT_COLOR):GetRGB()
end

--- How long ago the game said where somebody was.
local function DescribeAge(whisper)
    local minutes = math.floor((GetTime() - whisper.areaTime) / SECONDS_PER_MINUTE)
    return minutes > 0 and L["WHISPER_MINUTES_AGO"]:format(minutes) or L["WHISPER_NOW"]
end

--- Tells beside a line all that is known of who wrote, and how to know more.
local function ShowHelp(row)
    local whisper = row.whisper
    local place = ns.Whispers:GetPlace(whisper)
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetText(whisper.key, GetNameColor(whisper))
    if place then
        Help.AddPlace(place, ns.Whispers:GetRangeToPlayer(whisper))
        Help.AddLine(L["HELP_SEEN"], DescribeAge(whisper))
        Help.AddNote(L["HELP_ASK_AGAIN"])
    else
        Help.AddLine(L["HELP_ZONE"], L["STATE_NO_DATA"], Theme.MUTED)
        Help.AddNote(L["HELP_ASK"])
    end
    GameTooltip:Show()
end

local function FillRow(row, whisper)
    local asked, place = ns.Whispers:GetAsked(), ns.Whispers:GetPlace(whisper)
    local isAsked, text, color = asked == whisper, Help.DescribePlace(place)
    row.whisper = whisper
    row.name:SetText(DescribeWriter(whisper))
    row.name:SetTextColor(GetNameColor(whisper))
    row.state:SetText(isAsked and L["WHISPER_ASKING"] or place and place.area or "")
    row.state:SetTextColor(unpack(isAsked and Theme.MUTED or Theme.PLACE))
    row.time:SetText(text or "")
    row.time:SetTextColor(unpack(color or Theme.WHITE))
    row.button:SetShown(not place and not isAsked)
    row.button:SetEnabled(asked == nil) -- the game answers one at a time
    Row.RefreshHelp(row)
end

--------------------------------------------------------------------------------
-- The list
--------------------------------------------------------------------------------

local function CreateRow(window, hasStripe)
    local row = Row.Create(window, hasStripe, NAME_WIDTH, TIME_WIDTH, ShowHelp)
    local function Ask()
        ns.Whispers:Ask(row.whisper)
    end
    row:SetScript("OnClick", Ask)
    row.button = CreateFrame("Button", nil, row, Theme.BUTTON)
    row.button:SetSize(BUTTON_WIDTH, Row.HEIGHT)
    row.button:SetPoint("LEFT", row.name, "RIGHT", Row.MARGIN, 0)
    row.button:SetText(L["WHISPER_WHERE"])
    row.button:SetScript("OnClick", Ask)
    return row
end

--- Creates the list, with nobody in it.
--- @param window table the panel
function WhisperList.Create(window)
    local header = CreateFrame("Frame", nil, window)
    header:SetHeight(HEADER_HEIGHT)
    Row.AddDivider(header)
    header.title = Row.CreateText(header)
    header.title:SetPoint("BOTTOMLEFT", Row.MARGIN, TITLE_BOTTOM)
    header.title:SetTextColor(unpack(Theme.GOLD))
    header.title:SetText(L["WHISPER_TITLE"])
    header:Hide()
    return { window = window, header = header, rows = {} }
end

--- Shows who wrote, from so many units under the top of the panel.
--- @param list table see WhisperList.Create
--- @param margin number at both sides of the lines
--- @return number height of the list: 0 when there is nobody
function WhisperList.Fill(list, top, margin)
    local whispers = ns.Whispers:GetAll()
    list.header:SetPoint("TOPLEFT", margin, -top)
    list.header:SetPoint("TOPRIGHT", -margin, -top)
    list.header:SetShown(#whispers > 0)
    for i = 1, math.max(#whispers, #list.rows) do
        list.rows[i] = list.rows[i] or CreateRow(list.window, i % 2 == 1)
        local row, y = list.rows[i], -(top + HEADER_HEIGHT + (i - 1) * Row.HEIGHT)
        row:SetPoint("TOPLEFT", margin, y)
        row:SetPoint("TOPRIGHT", -margin, y)
        row:SetShown(i <= #whispers)
        if whispers[i] then
            FillRow(row, whispers[i])
        end
    end
    return #whispers > 0 and HEADER_HEIGHT + #whispers * Row.HEIGHT or 0
end
