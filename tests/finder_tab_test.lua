local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local EMPTY = { "OMW?", "Group", "Nobody yet. Your group and who whispers to you will be here." }
local OPEN = 6 -- texts on the screen with two in the group and no dungeon

--- Logs in with so many others in the group, and with the finder never opened.
local function Start(others)
    game.names.player, game.names.party1 = { "Tarn", "Hollow" }, { "Aldric", "Vey" }
    game.party = others
    local interface = suite.useInterface()
    suite.login()
    return interface
end

local function IsLit(interface)
    return interface.finderTab.isChecked
end

test("the panel comes and goes with the finder when there is somebody", function()
    local interface = Start(1)
    equal(interface.read(), {})
    interface.openFinder()
    equal({ #interface.read(), IsLit(interface) }, { OPEN, true })
    _G.LFGParentFrame:Hide()
    equal({ #interface.read(), IsLit(interface) }, { 0, false })
end)

test("a panel that was open stays when the finder closes", function()
    local interface = Start(1)
    interface.type("")
    interface.openFinder()
    equal(IsLit(interface), true)
    _G.LFGParentFrame:Hide()
    equal(#interface.read(), OPEN)
end)

test("with nobody the finder opens alone, and the tab shows an empty panel", function()
    local interface = Start(0)
    interface.openFinder()
    equal({ interface.read(), IsLit(interface) }, { {}, false })
    interface.clickTab()
    equal({ interface.read(), IsLit(interface) }, { EMPTY, true })
    interface.clickTab()
    equal({ interface.read(), IsLit(interface) }, { {}, false })
end)

test("an empty panel goes away with the finder, and is there when somebody joins", function()
    local interface = Start(0)
    interface.openFinder()
    interface.clickTab()
    _G.LFGParentFrame:Hide()
    equal(interface.read(), {})
    game.party = 1
    game.fire("GROUP_ROSTER_UPDATE")
    equal(#interface.read(), OPEN)
end)

test("an empty panel fills when somebody joins", function()
    local interface = Start(0)
    interface.openFinder()
    interface.clickTab()
    game.party = 1
    game.fire("GROUP_ROSTER_UPDATE")
    equal(#interface.read(), OPEN)
    equal(interface.getColor(EMPTY[3]), nil, "it no longer says that there is nobody")
end)

for _, close in ipairs({ "click", "clickTab", "type" }) do
    test("closed with " .. close .. ", it stays closed until the finder opens again", function()
        local interface = Start(1)
        interface.openFinder()
        interface[close](close == "type" and "" or nil)
        equal({ #interface.read(), IsLit(interface) }, { 0, false })
        game.pass(10)
        equal(interface.read(), {})
        _G.LFGParentFrame:Hide()
        equal(interface.read(), {})
        _G.LFGParentFrame:Show()
        equal({ interface.read()[1], IsLit(interface) }, { "OMW?", true })
    end)
end

--- Where the panel is: under the tab, or so many units from a point of the screen.
local function GetPlace(interface)
    local place = interface.getPlace()
    return place[2] == interface.finderTab and "TAB" or { place[1], place[4], place[5] }
end

local CENTER = { "CENTER", 0, 0 }

test("with the finder the panel appears under the tab, and without it in its own place", function()
    local interface = Start(1)
    interface.openFinder()
    equal(GetPlace(interface), "TAB")
    _G.LFGParentFrame:Hide()
    interface.type("")
    equal(GetPlace(interface), CENTER)
end)

test("opened with the tab it is under it, and goes to its own place when the finder closes", function()
    local interface = Start(1)
    interface.openFinder()
    interface.clickTab()
    interface.clickTab()
    equal(GetPlace(interface), "TAB")
    _G.LFGParentFrame:Hide()
    equal(GetPlace(interface), CENTER)
end)

test("a panel that was on the screen does not move with the finder", function()
    local interface = Start(1)
    interface.type("")
    interface.openFinder()
    equal(GetPlace(interface), CENTER)
end)

test("where the player drags it from the tab is its place from then on", function()
    local interface = Start(1)
    interface.openFinder()
    interface.clickTab()
    interface.clickTab()
    interface.drag("TOPLEFT", _G.UIParent, "TOPLEFT", 40, -60)
    _G.LFGParentFrame:Hide()
    equal(GetPlace(interface), { "TOPLEFT", 40, -60 })
    interface.type("")
    _G.LFGParentFrame:Show()
    equal(GetPlace(interface), "TAB", "it appears again")
end)

test("only the left button of the mouse answers", function()
    local interface = Start(1)
    interface.openFinder()
    interface.clickTab("RightButton")
    equal(IsLit(interface), true)
end)

test("pointing at the tab says what it is", function()
    local interface = Start(0)
    interface.openFinder()
    local tab = interface.finderTab
    tab.scripts.OnEnter(tab)
    equal(
        interface.readHelp(),
        { "OMW?", "Who is on the way, and how long they need.", "Click to open or close the panel." }
    )
    tab.scripts.OnLeave(tab)
    equal(interface.readHelp(), {})
end)
