local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local WAITS = "|cff4fc3f7OMW?|r The panel will be here when you are in a group of up to five."

--- Logs in with the interface, and with so many others in the group.
local function Start(others, saved)
    game.names.player, game.names.party1 = { "Tarn", "Hollow" }, { "Aldric", "Vey" }
    game.party = others
    local interface = suite.useInterface()
    suite.login(saved)
    return interface
end

local function ChangeGroup(others)
    game.party = others
    game.fire("GROUP_ROSTER_UPDATE")
end

test("the panel is closed until the player opens it", function()
    local interface = Start(1)
    equal(interface.read(), {})
    interface.type("")
    equal(interface.read(), { "OMW?", "Group" })
    equal(game.chat, {})
    interface.type("")
    equal(interface.read(), {})
end)

test("the button closes it, and it opens again", function()
    local interface = Start(1)
    interface.type("")
    interface.click()
    equal(interface.read(), {})
    interface.type("")
    equal(#interface.read(), 2)
end)

test("opened out of a group, it says that it waits, and comes and goes with the group", function()
    local interface = Start(0)
    interface.type("")
    equal(interface.read(), {})
    equal(game.chat, { WAITS })
    ChangeGroup(1)
    equal(#interface.read(), 2)
    ChangeGroup(0)
    equal(interface.read(), {})
    ChangeGroup(1)
    equal(#interface.read(), 2)
end)

test("it is not there in a raid", function()
    local interface = Start(1)
    interface.type("")
    game.isRaid = true
    ChangeGroup(4)
    equal(interface.read(), {})
end)

test("the panel is where the player left it, open or closed as it was", function()
    local interface = Start(1)
    interface.type("")
    interface.drag("TOPLEFT", _G.UIParent, "TOPLEFT", 40, -60)
    interface = Start(1, _G.OMWDB)
    equal(#interface.read(), 2)
    local point, _, relativePoint, x, y = unpack(interface.getPlace(), 1, 5)
    equal({ point, relativePoint, x, y }, { "TOPLEFT", "TOPLEFT", 40, -60 })
    interface.click()
    equal(Start(1, _G.OMWDB).read(), {})
end)

test("in Spanish it speaks Spanish", function()
    game.locale = "esES"
    local interface = Start(1)
    interface.type("")
    equal(interface.read(), { "OMW?", "Grupo" })
end)

test("a command that does not exist tells how to open the panel", function()
    local interface = Start(1)
    interface.type("something")
    equal(game.chat, { "|cff4fc3f7OMW?|r /omw opens and closes the panel with your group." })
    equal(interface.read(), {})
end)
