local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

local DEFAULTS = { isShown = true, position = { x = 0, y = 0 } }

--- Loads the addon with `saved` as its saved variables, and only a migration for each function given: the first one
--- leaves the schema 2.
local function Start(saved, ...)
    _G.OMWDB = saved
    local ns = suite.load()
    ns.Database.MIGRATIONS = {}
    for i, run in ipairs({ ... }) do
        ns.Database.MIGRATIONS[i] = { version = i + 1, run = run }
    end
    game.fire("ADDON_LOADED", "OMW")
end

--- What these tests write, without the sections that the modules of the addon add on their own.
local function Saved()
    return { schema = _G.OMWDB.schema, panel = _G.OMWDB.panel, window = _G.OMWDB.window }
end

test("the first time, a section holds its defaults and is saved", function()
    local ns = suite.login()
    equal(ns.Database:Section("panel", DEFAULTS), { isShown = true, position = { x = 0, y = 0 } })
    equal(Saved(), { schema = 2, panel = { isShown = true, position = { x = 0, y = 0 } } })
end)

test("what was saved stays, and only what is missing is filled in", function()
    local ns = suite.login({ schema = 1, panel = { isShown = false, position = { x = 40 } } })
    equal(ns.Database:Section("panel", DEFAULTS), { isShown = false, position = { x = 40, y = 0 } })
end)

test("what a module writes in its section is saved, and its defaults stay as they were", function()
    local ns = suite.login()
    ns.Database:Section("panel", DEFAULTS).position.x = 12
    equal(_G.OMWDB.panel.position.x, 12)
    equal(DEFAULTS.position.x, 0)
end)

test("damaged data is replaced, and the rest is kept", function()
    local ns = suite.login({ schema = "?", panel = "?", entrances = { [1] = "kept" } })
    equal(ns.Database:Section("panel", DEFAULTS).isShown, true)
    equal(_G.OMWDB.entrances, { [1] = "kept" })
    equal(_G.OMWDB.schema, 2)
    equal(type(suite.login("?").Database.db), "table")
end)

test("data of an older version goes once through each change it lacks, in order", function()
    local function Rename(db)
        db.panel = { x = db.window }
        db.window = nil
    end
    local function Double(db)
        db.panel.x = db.panel.x * 2
    end
    Start({ schema = 1, window = 5 }, Rename, Double)
    equal(Saved(), { schema = 3, panel = { x = 10 } })
    Start({ schema = 2, panel = { x = 5 } }, Rename, Double)
    equal(Saved(), { schema = 3, panel = { x = 10 } })
    Start(_G.OMWDB, Rename, Double)
    equal(Saved(), { schema = 3, panel = { x = 10 } }, "the next time")
end)

test("a new installation has the newest shape and no change to go through", function()
    Start(nil, function()
        error("on purpose")
    end)
    equal(Saved(), { schema = 2 })
end)

test("when a change fails nothing else starts, and it is tried again the next time", function()
    _G.OMWDB = { schema = 1, panel = { x = 5 } }
    local ns, hasStarted = suite.load(), false
    ns.Database.MIGRATIONS[1] = {
        version = 2,
        run = function()
            error("on purpose")
        end,
    }
    ns:NewModule("Witness").OnInitialize = function()
        hasStarted = true
    end
    game.fire("ADDON_LOADED", "OMW")
    equal(#game.takeErrors(), 1)
    equal(hasStarted, false)
    equal(_G.OMWDB, { schema = 1, panel = { x = 5 } })
end)

test("where the player went and flew to is of each character, so the one of the account goes away", function()
    suite.login({
        schema = 1,
        destination = { listed = false, chosen = 802 },
        flight = { to = 27, from = 26, name = "Rut'theran Village", startedAt = 5 },
        panel = { x = 5 },
    })
    equal({ _G.OMWDB.destination, _G.OMWDB.flight }, {})
    equal({ _G.OMWDB.schema, _G.OMWDB.panel.x }, { 2, 5 })
    equal({ _G.OMWCharDB.destination.chosen, _G.OMWCharDB.flight.to }, { false, false })
end)

test("each character has their own section, and damaged data of theirs is replaced", function()
    local ns = suite.login(nil, { place = { x = 40 }, other = "?" })
    equal(ns.Database:CharacterSection("place", { x = 0, y = 0 }), { x = 40, y = 0 })
    ns.Database:CharacterSection("other", { x = 1 }).x = 3
    equal({ _G.OMWCharDB.place, _G.OMWCharDB.other }, { { x = 40, y = 0 }, { x = 3 } })
    equal({ _G.OMWDB.place, _G.OMWDB.other }, {})
    suite.login(nil, "?")
    equal(type(_G.OMWCharDB.destination), "table")
end)

local MINE, NEW = "Player-1-0000000A", "Player-1-0000000B" -- the second one was created later, with the same name

--- Logs in with the character of that identifier, class and level, and with what the last one left. Returns where they
--- had chosen to go, and chooses the dungeon 802.
local function Play(guid, class, level)
    game.guid, game.classes.player, game.levels.player = guid, class, level
    suite.login(_G.OMWDB or { schema = 2 })
    local before = _G.OMWCharDB.destination.chosen
    _G.OMWCharDB.destination.chosen = 802
    return before
end

test("who logs in again keeps their data, also with more levels", function()
    equal({ Play(MINE, "MAGE", 9), Play(MINE, "MAGE", 9), Play(MINE, "MAGE", 12) }, { false, 802, 802 })
end)

test("who was created with the name of a deleted character starts from zero", function()
    equal({ Play(MINE, "MAGE", 9), Play(NEW, "MAGE", 9), Play(NEW, "MAGE", 9) }, { false, false, 802 })
end)

test("what a module uses is emptied too, and what nobody asks for goes away", function()
    Play(MINE, "MAGE", 9)
    game.guid, _G.OMWCharDB.old = NEW, { x = 1 }
    local ns = suite.login(_G.OMWDB)
    equal({ ns.Destination:GetChosen() }, {})
    equal(_G.OMWCharDB.old, nil)
    ns.Destination:ChoosePlayer()
    equal(_G.OMWCharDB.destination.isPlayer, true, "it is the same table")
end)

test("when the game does not identify them, they are known by the class and the level", function()
    equal({ Play(nil, "MAGE", 9), Play(nil, "MAGE", 10) }, { false, 802 })
    equal(Play(nil, "MAGE", 1), false, "nobody loses levels")
    equal(Play(nil, "PRIEST", 1), false, "nor changes their class")
    equal(Play(MINE, "PRIEST", 1), 802)
    equal(Play(game.SECRET, "PRIEST", 1), 802, "a secret one is as none")
    equal(Play(NEW, nil, nil), 802, "and the one of before had none")
end)

test("data without an owner, as 1.0.0 left it, or with a damaged one, stays", function()
    local function Load(owner)
        game.guid, game.classes.player, game.levels.player = MINE, "MAGE", 9
        suite.login({ schema = 2 }, { destination = { chosen = 802 }, owner = owner })
        return { _G.OMWCharDB.destination.chosen, type(_G.OMWCharDB.owner.mark) }
    end
    equal(Load(nil), { 802, "number" })
    equal(Load("?"), { 802, "number" })
    equal(Load({ mark = "?", class = {}, level = "?" }), { 802, "number" })
end)

test("a new character does not touch what is of the account", function()
    Play(MINE, "MAGE", 9)
    _G.OMWDB.panel = { x = 5 }
    Play(NEW, "MAGE", 1)
    equal(_G.OMWDB.panel.x, 5)
end)

test("what identifies the character is not written", function()
    Play(MINE, "MAGE", 9)
    for _, value in pairs(_G.OMWCharDB.owner) do
        equal(type(value), "number")
    end
end)
