--[[----------------------------------------------------------------------------
    OMW? - Help
    What the interface shares to tell how long somebody needs: the words of a
    range, and the lines of the help that the game shows beside something.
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
