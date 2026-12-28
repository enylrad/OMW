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
local Theme, Help = ns.Theme, ns.Help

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
-- The rows
--------------------------------------------------------------------------------

local function CreateLabels(row)
    local time = row:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    local zone = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    zone:SetPoint("BOTTOMRIGHT", -RIGHT_MARGIN, ZONE_BOTTOM)
    zone:SetTextColor(unpack(Theme.PLACE))
    return { time = time, zone = zone }
end

--- Where who leads a listing is, unless the player does not want to see it.
local function GetPlace(result)
    return ns.Options:Get("showsInFinder") and ns.Listings:GetPlace(result) or nil
end

--- Writes in a row what is known of its listing, or takes away what it said of the one before.
local function FillRow(row)
    labels[row] = labels[row] or CreateLabels(row)
    local time, zone = labels[row].time, labels[row].zone
    local place = GetPlace(row.resultID)
    local text, color = Help.DescribePlace(place)
    time:SetPoint("TOPRIGHT", -RIGHT_MARGIN, -(row.PartyIcon:IsShown() and TIME_TOP_OF_GROUP or TIME_TOP))
    time:SetText(text or "")
    time:SetTextColor(unpack(color or Theme.WHITE))
    zone:SetText(place and place.area or "")
end

--------------------------------------------------------------------------------
-- The help
--------------------------------------------------------------------------------

--- Tells under the help of the game what is known of who leads a listing.
--- @param gameHelp table the frame of the game
local function ShowHelp(gameHelp, result)
    local place = GetPlace(result)
    if not place then
        GameTooltip:Hide()
        return
    end
    GameTooltip:SetOwner(gameHelp, "ANCHOR_NONE")
    GameTooltip:SetPoint("TOPLEFT", gameHelp, "BOTTOMLEFT", 0, -HELP_GAP)
    GameTooltip:SetText(TITLE, unpack(Theme.GOLD))
    Help.AddPlace(place, ns.Listings:GetRangeToPlayer(result))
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

local function FillRows()
    for row in pairs(labels) do
        if row:IsVisible() then
            FillRow(row)
        end
    end
end

ns:RegisterMessage(ns.MESSAGES.DESTINATION_CHANGED, FillRows)
ns:RegisterMessage(ns.MESSAGES.OPTION_CHANGED, FillRows)
