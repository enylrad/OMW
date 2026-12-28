--[[----------------------------------------------------------------------------
    OMW? - The tab in the finder
    One more tab at the right of the finder of the game, under the ones it has,
    which opens and closes the panel. It is lit while the panel is there. The
    panel also comes and goes with the finder: see Panel:SetFinderOpen.

    The finder is an addon of the game that loads the first time that it opens.
------------------------------------------------------------------------------]]

local _, ns = ...
local L, Theme, Help = ns.L, ns.Theme, ns.Help

local FinderTab = ns:NewModule("FinderTab")

local TITLE = "OMW?"
local GAP = 2 -- between two tabs, as in the finder

local tab -- nil until the finder is there

local function ShowHelp()
    GameTooltip:SetOwner(tab, "ANCHOR_RIGHT")
    GameTooltip:SetText(TITLE, unpack(Theme.GOLD))
    GameTooltip:AddLine(L["TAB_HELP"], unpack(Theme.WHITE))
    Help.AddNote(L["TAB_CLICK"])
    GameTooltip:Show()
end

local function CreateTab(finder)
    tab = CreateFrame("Frame", nil, finder, Theme.TAB)
    tab:SetPoint("TOPLEFT", finder.WhoListingTab, "BOTTOMLEFT", 0, -GAP)
    tab.Icon:SetTexture(Theme.ICON)
    tab:SetFillToInterior(true) -- as the ones of the finder: the game gives the icon its size
    tab:SetScript("OnEnter", ShowHelp)
    tab:SetCustomOnMouseUpHandler(function(_, button, isInside)
        if button == "LeftButton" and isInside then
            ns.Panel:Toggle()
        end
    end)
    tab:SetChecked(ns.Panel:IsShown())
end

--- Follows the finder from the moment that it is there.
local function Attach()
    if tab or not LFGParentFrame then
        return
    end
    CreateTab(LFGParentFrame)
    LFGParentFrame:HookScript("OnShow", function()
        ns.Panel:SetFinderOpen(true)
    end)
    LFGParentFrame:HookScript("OnHide", function()
        ns.Panel:SetFinderOpen(false)
    end)
end

FinderTab.OnLogin = Attach
ns:RegisterEvent("ADDON_LOADED", Attach)

ns:RegisterMessage(ns.MESSAGES.PANEL_CHANGED, function(_, isShown)
    if tab then
        tab:SetChecked(isShown)
    end
end)
