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
