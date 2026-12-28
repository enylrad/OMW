--[[----------------------------------------------------------------------------
    OMW? - Help
    What the interface shares to tell where somebody is and how long they need:
    the words, and the lines of the help that the game shows beside something.
------------------------------------------------------------------------------]]

local _, ns = ...
local L, Theme = ns.L, ns.Theme

ns.Help = {}

--- The words of a range in minutes, which never is only one number.
--- @param soonest number
--- @param latest number|nil nil when it can be much more
--- @return string
function ns.Help.DescribeRange(soonest, latest)
    return latest and L["TIME_RANGE"]:format(soonest, latest) or L["TIME_AT_LEAST"]:format(soonest)
end

local MUTED_COLOR = CreateColor(unpack(Theme.MUTED))

--- Makes a part of a text less visible than the rest.
function ns.Help.Mute(text)
    return MUTED_COLOR:WrapTextInColorCode(text)
end

--- Adds a line with what something is, and what is known of it. Nothing without a text.
--- @param color table|nil one of ns.Theme, white if there is none
function ns.Help.AddLine(label, text, color)
    if text then
        local red, green, blue = unpack(color or Theme.WHITE)
        GameTooltip:AddDoubleLine(label, text, Theme.GOLD[1], Theme.GOLD[2], Theme.GOLD[3], red, green, blue)
    end
end

--- Adds a text of as many lines as it needs. Nothing without a text.
function ns.Help.AddNote(text)
    if text then
        local red, green, blue = unpack(Theme.MUTED)
        GameTooltip:AddLine(text, red, green, blue, true)
    end
end

--------------------------------------------------------------------------------
-- Who is still to be invited
--------------------------------------------------------------------------------

--- The words for who is in a dungeon.
local INSIDE = { ITS_DUNGEON = "FINDER_ITS_DUNGEON", OTHER_DUNGEON = "FINDER_OTHER_DUNGEON" }
local INSIDE_HELP = { ITS_DUNGEON = "HELP_ITS_DUNGEON", OTHER_DUNGEON = "HELP_OTHER_DUNGEON" }

--- How far somebody is, in a word or two, and its color. Nil if it cannot be told.
--- @param place table|nil see Listings:Locate
--- @return string|nil text, table|nil color, boolean|nil isTime
function ns.Help.DescribePlace(place)
    local range = place and place.range
    if place and place.inside then
        return L[INSIDE[place.inside]], Theme.NEARNESS[place.inside]
    elseif not range then
        return nil
    elseif range.nearness == "SAME_ZONE" then -- a time says little there
        return L["FINDER_ITS_ZONE"], Theme.NEARNESS.SAME_ZONE
    end
    return ns.Help.DescribeRange(range.soonest, range.latest), Theme.NEARNESS[range.nearness], true
end

--- Adds a line with a range, or with what is known instead of it.
--- @param range table|nil see Listings:Locate
--- @param sameZone string what to say of who is in the same zone, when there is no latest
local function AddRange(label, range, sameZone)
    if not range then
        ns.Help.AddLine(label, L["STATE_NO_DATA"], Theme.MUTED)
        return
    end
    local isOnlyZone = range.nearness == "SAME_ZONE" and not range.latest
    local text = isOnlyZone and sameZone or ns.Help.DescribeRange(range.soonest, range.latest)
    ns.Help.AddLine(label, text, Theme.NEARNESS[range.nearness])
end

--- Adds where somebody is, and how long they need to the dungeon and to the player.
--- @param place table see Listings:Locate
--- @param toPlayer table|nil the range to the player
function ns.Help.AddPlace(place, toPlayer)
    ns.Help.AddLine(L["HELP_ZONE"], place.area, Theme.PLACE)
    if place.inside then
        ns.Help.AddNote(L[INSIDE_HELP[place.inside]])
        return
    end
    AddRange(L["HELP_TO_DOOR"], place.range, L["FINDER_ITS_ZONE"])
    AddRange(L["HELP_TO_PLAYER"], toPlayer, L["FINDER_YOUR_ZONE"])
end
