--[[----------------------------------------------------------------------------
    OMW? - Finder
    Before inviting: in each row of the finder of the game, how long who leads the
    listing needs to reach the dungeon, and where they are. Pointing at the row
    tells more, under the help that the game shows.

    The rows are of the game, and other addons write in them too. This one only
    adds two texts of its own to each, and changes nothing that was there.

    The finder is an addon of the game that loads the first time that it opens.
------------------------------------------------------------------------------]]

local _, ns = ...
local L, Theme, Help = ns.L, ns.Theme, ns.Help

local Finder = ns:NewModule("Finder")

local TITLE = "OMW?"

-- Where the texts go in a row, in from its corners: in line with the name and with the last text of the game. Measured
-- on screenshots. A row is bigger than what is drawn of it.
local RIGHT_MARGIN = 15
local TIME_TOP = 13.5
local TIME_TOP_OF_GROUP = 9.5 -- higher, because the icons of a full group reach under the time
local ZONE_BOTTOM = 11.5

local HELP_GAP = 4 -- under the help of the game

local labels = {} -- { [row] = { time, zone } }: kept here and not in the row, which is of the game
local isAttached = false

--------------------------------------------------------------------------------
-- Words
--------------------------------------------------------------------------------

--- The words for who is in a dungeon.
local INSIDE = { ITS_DUNGEON = "FINDER_ITS_DUNGEON", OTHER_DUNGEON = "FINDER_OTHER_DUNGEON" }
local INSIDE_HELP = { ITS_DUNGEON = "HELP_ITS_DUNGEON", OTHER_DUNGEON = "HELP_OTHER_DUNGEON" }

--- The words of a range, and their color. In the same zone the time says little, unless there is a latest.
--- @param range table see Listings:GetPlace
--- @param sameZone string what to say of who is in the same zone
--- @param isShort boolean true for a row, where the same zone needs no time
local function DescribeRange(range, sameZone, isShort)
    local color = Theme.NEARNESS[range.nearness]
    if range.nearness == "SAME_ZONE" and (isShort or not range.latest) then
        return sameZone, color
    end
    return Help.DescribeRange(range.soonest, range.latest), color
end

--- What the help says of a time that nobody can tell.
local function DescribeRangeOrDoubt(range, sameZone)
    if range then
        return DescribeRange(range, sameZone, false)
    end
    return L["STATE_NO_DATA"], Theme.MUTED
end

--------------------------------------------------------------------------------
-- The rows
--------------------------------------------------------------------------------

local function CreateLabels(row)
    local time = row:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    local zone = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    zone:SetPoint("BOTTOMRIGHT", -RIGHT_MARGIN, ZONE_BOTTOM)
    zone:SetTextColor(unpack(Theme.PLACE))
    return { time = time, zone = zone }
end

--- Writes in a row what is known of its listing, or takes away what it said of the one before.
local function FillRow(row)
    labels[row] = labels[row] or CreateLabels(row)
    local time, zone = labels[row].time, labels[row].zone
    local place = ns.Listings:GetPlace(row.resultID)
    local text, color = "", Theme.WHITE
    if place and place.inside then
        text, color = L[INSIDE[place.inside]], Theme.NEARNESS[place.inside]
    elseif place and place.range then
        text, color = DescribeRange(place.range, L["FINDER_ITS_ZONE"], true)
    end
    time:SetPoint("TOPRIGHT", -RIGHT_MARGIN, -(row.PartyIcon:IsShown() and TIME_TOP_OF_GROUP or TIME_TOP))
    time:SetText(text)
    time:SetTextColor(unpack(color))
    zone:SetText(place and place.area or "")
end

--------------------------------------------------------------------------------
-- The help
--------------------------------------------------------------------------------

--- Tells under the help of the game what is known of who leads a listing, and what is not.
--- @param gameHelp table the frame of the game
local function ShowHelp(gameHelp, result)
    local place = ns.Listings:GetPlace(result)
    if not place then
        GameTooltip:Hide()
        return
    end
    GameTooltip:SetOwner(gameHelp, "ANCHOR_NONE")
    GameTooltip:SetPoint("TOPLEFT", gameHelp, "BOTTOMLEFT", 0, -HELP_GAP)
    GameTooltip:SetText(TITLE, unpack(Theme.GOLD))
    Help.AddLine(L["HELP_ZONE"], place.area, Theme.PLACE)
    if place.inside then
        Help.AddNote(L[INSIDE_HELP[place.inside]])
    else
        Help.AddLine(L["HELP_TO_DOOR"], DescribeRangeOrDoubt(place.range, L["FINDER_ITS_ZONE"]))
        local toPlayer = ns.Listings:GetRangeToPlayer(result)
        Help.AddLine(L["HELP_TO_PLAYER"], DescribeRangeOrDoubt(toPlayer, L["FINDER_YOUR_ZONE"]))
        Help.AddNote(L["HELP_LISTING"])
    end
    GameTooltip:Show()
end

--------------------------------------------------------------------------------
-- The finder of the game
--------------------------------------------------------------------------------

--- Follows the finder from the moment that it is there.
local function Attach()
    if isAttached or not LFGBrowseSearchEntryTooltip then
        return
    end
    isAttached = true
    hooksecurefunc("LFGBrowseSearchEntry_Update", FillRow)
    hooksecurefunc("LFGBrowseSearchEntryTooltip_UpdateAndShow", ShowHelp)
    LFGBrowseSearchEntryTooltip:HookScript("OnHide", function(gameHelp)
        if GameTooltip:IsOwned(gameHelp) then
            GameTooltip:Hide()
        end
    end)
end

Finder.OnLogin = Attach
ns:RegisterEvent("ADDON_LOADED", Attach)

ns:RegisterMessage(ns.MESSAGES.DESTINATION_CHANGED, function()
    for row in pairs(labels) do
        if row:IsVisible() then
            FillRow(row)
        end
    end
end)
