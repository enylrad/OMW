local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local EMPTY = {
    "OMW?",
    "Choose a destination",
    "Destination",
    "Choose where to go. Your group and who whispers to you will be here too.",
}
local OPEN = 8 -- texts on the screen with two in the group and no dungeon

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

test("an empty panel stays when the finder closes, and somebody who joins is in it", function()
    local interface = Start(0)
    interface.openFinder()
    interface.clickTab()
    _G.LFGParentFrame:Hide()
    equal(interface.read(), EMPTY)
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

test("opened with the tab it is under it, and does not move when the finder closes", function()
    local interface = Start(1)
    interface.openFinder()
    interface.clickTab()
    interface.clickTab()
    equal(GetPlace(interface), "TAB")
    _G.LFGParentFrame:Hide()
    equal(GetPlace(interface), { "TOPLEFT", 555, 310 }, "where the screen says that it was")
    interface.type("")
    interface.type("")
    equal(GetPlace(interface), CENTER, "the next time it is where the player left it")
end)

test("closed and opened again with the tab, one that was on the screen is where it was", function()
    local interface = Start(0)
    interface.type("")
    interface.openFinder()
    interface.clickTab()
    interface.clickTab()
    equal(GetPlace(interface), CENTER)
    _G.LFGParentFrame:Hide()
    equal(GetPlace(interface), CENTER)
end)

test("dragged from the tab, it is still there when it is closed and opened again with the finder", function()
    local interface = Start(0)
    interface.openFinder()
    interface.clickTab()
    interface.drag("TOPLEFT", _G.UIParent, "TOPLEFT", 40, -60)
    interface.clickTab()
    interface.clickTab()
    equal(GetPlace(interface), { "TOPLEFT", 40, -60 })
end)

test("without the pin again, it is where it was pinned also after the tab closes and opens it", function()
    local interface = Start(0)
    interface.openFinder()
    interface.clickTab()
    interface.clickPin()
    _G.LFGParentFrame:Hide()
    _G.LFGParentFrame:Show()
    interface.clickPin()
    interface.clickTab()
    interface.clickTab()
    equal({ interface.isPinned(), GetPlace(interface) }, { false, { "TOPLEFT", 555, 310 } })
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

local PINNED = { "TOPLEFT", 555, 310 } -- where the screen says that it was, under the tab

test("pinned it stays where it is when the finder closes, and after a /reload", function()
    local interface = Start(1)
    interface.openFinder()
    equal(interface.isPinned(), false)
    interface.clickPin()
    equal({ interface.isPinned(), GetPlace(interface) }, { true, PINNED })
    _G.LFGParentFrame:Hide()
    equal({ #interface.read(), GetPlace(interface) }, { OPEN, PINNED })
    _G.LFGParentFrame:Show()
    equal(GetPlace(interface), PINNED, "nor does it move with the finder")
    interface = suite.useInterface()
    suite.login(_G.OMWDB)
    equal({ #interface.read(), interface.isPinned(), GetPlace(interface) }, { OPEN, true, PINNED })
end)

test("without the pin again, it goes away with the finder if it came with it", function()
    local interface = Start(1)
    interface.openFinder()
    interface.clickPin()
    interface.clickPin()
    equal({ #interface.read(), interface.isPinned() }, { OPEN, false })
    _G.LFGParentFrame:Hide()
    equal(interface.read(), {})
end)

test("without the pin again, one that the player opened stays", function()
    local interface = Start(1)
    interface.type("")
    interface.openFinder()
    interface.clickPin()
    interface.clickPin()
    _G.LFGParentFrame:Hide()
    equal(#interface.read(), OPEN)
end)

test("pinned before the finder closed, it stays also when the pin is taken out later", function()
    local interface = Start(1)
    interface.openFinder()
    interface.clickPin()
    _G.LFGParentFrame:Hide()
    interface.clickPin()
    equal(#interface.read(), OPEN)
end)

test("closed by hand with the pin in, it comes back with it", function()
    for _, close in ipairs({ "click", "type" }) do
        local interface = Start(1)
        interface.type("")
        interface.clickPin()
        interface[close](close == "type" and "" or nil)
        equal(interface.read(), {}, close)
        interface.type("")
        equal({ #interface.read(), interface.isPinned() }, { OPEN, true }, close)
    end
end)

test("closed and opened with the tab, a pinned one is where it was and does not go to the finder", function()
    local interface = Start(1)
    interface.openFinder()
    interface.clickPin()
    interface.clickTab()
    equal({ interface.read(), IsLit(interface) }, { {}, false })
    interface.clickTab()
    equal({ #interface.read(), interface.isPinned(), GetPlace(interface) }, { OPEN, true, PINNED })
    _G.LFGParentFrame:Hide()
    equal({ #interface.read(), interface.isPinned(), GetPlace(interface) }, { OPEN, true, PINNED })
end)

test("a pinned one that was closed stays closed after a /reload, until something shows it", function()
    local interface = Start(1)
    interface.type("")
    interface.clickPin()
    interface.click()
    interface = suite.useInterface()
    suite.login(_G.OMWDB)
    game.pass(20)
    equal(interface.read(), {})
    interface.openFinder()
    equal({ #interface.read(), interface.isPinned() }, { OPEN, true })
    _G.LFGParentFrame:Hide()
    equal(#interface.read(), OPEN, "it is always there again")
end)

test("pinned with nobody in it, it waits for them", function()
    local interface = Start(0)
    interface.openFinder()
    interface.clickTab()
    interface.clickPin()
    _G.LFGParentFrame:Hide()
    equal(interface.read(), EMPTY)
    _G.LFGParentFrame:Show()
    equal(interface.read(), EMPTY)
    _G.LFGParentFrame:Hide()
    game.party = 1
    game.fire("GROUP_ROSTER_UPDATE")
    equal(#interface.read(), OPEN)
    game.party = 0
    game.fire("GROUP_ROSTER_UPDATE")
    equal(interface.read(), EMPTY, "the group has ended")
end)

test("pointing at the pin says what a click does", function()
    local interface = Start(1)
    interface.type("")
    local leave = interface.pointAtPin()
    equal(interface.readHelp(), { "Pin the panel", "Pinned, it is always here, also without a group." })
    interface.clickPin()
    equal(interface.readHelp()[1], "Unpin the panel")
    leave()
    equal(interface.readHelp(), {})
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
