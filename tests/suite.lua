--[[----------------------------------------------------------------------------
    What a test file receives: how to declare a test, load the addon into the
    fake game and compare a result. tests/run.test.mjs runs it, in a new Lua for
    each test, so no test sees what another one left behind.
------------------------------------------------------------------------------]]

local ADDON_NAME = "OMW"

local readSource, addonFiles = ...
local traceback = debug.traceback

local function LoadFile(path, ...)
    return assert(loadstring(readSource(path), "@" .. path))(...)
end

local suite = { game = LoadFile("tests/game.lua") }

--- What a traveler of World knows if they have every flight master.
suite.EVERY_FLIGHT = setmetatable({}, {
    __index = function()
        return true
    end,
})
local hasInterface = false
local tests = {}

function suite.test(name, run)
    tests[#tests + 1] = { name = name, run = run }
end

--------------------------------------------------------------------------------
-- The addon
--------------------------------------------------------------------------------

--- Gives the game a made-up interface, empty, and loads UI/ from then on. Returns it, see tests/widgets.lua.
function suite.useInterface()
    suite.game.restart()
    hasInterface = true
    return LoadFile("tests/widgets.lua", suite.game)
end

--- Starts the game and loads the addon as it does, without UI/ unless the test uses it. Returns the namespace.
function suite.load()
    suite.game.restart()
    local ns = {}
    for path in addonFiles:gmatch("[^\n]+") do
        if hasInterface or not path:match("^UI/") then
            LoadFile(path, ADDON_NAME, ns)
        end
    end
    return ns
end

--- Loads the addon and logs a character in, with `saved` as the variables saved for the account, and `character` as the
--- ones of that character. With the ones of the account as they are now it is a /reload, so the character keeps theirs
--- if no others are given. Returns the namespace.
function suite.login(saved, character)
    local isReload = saved ~= nil and saved == _G.OMWDB
    _G.OMWCharDB = character or isReload and _G.OMWCharDB or nil
    _G.OMWDB = saved
    local ns = suite.load()
    suite.game.fire("ADDON_LOADED", ADDON_NAME)
    suite.game.fire("PLAYER_LOGIN")
    return ns
end

--------------------------------------------------------------------------------
-- Comparing
--------------------------------------------------------------------------------

local function Describe(value)
    if type(value) == "string" then
        return ("%q"):format(value)
    elseif type(value) ~= "table" then
        return tostring(value)
    end
    local parts = {}
    for key, item in pairs(value) do
        parts[#parts + 1] = tostring(key) .. " = " .. Describe(item)
    end
    table.sort(parts)
    return "{ " .. table.concat(parts, ", ") .. " }"
end

local function IsSame(actual, expected)
    if type(actual) ~= "table" or type(expected) ~= "table" then
        return actual == expected
    end
    for key, value in pairs(expected) do
        if not IsSame(actual[key], value) then
            return false
        end
    end
    for key in pairs(actual) do
        if expected[key] == nil then
            return false
        end
    end
    return true
end

--- Fails the test unless both values are the same. Tables are compared by what they hold.
function suite.equal(actual, expected, what)
    if not IsSame(actual, expected) then
        local label = what and what .. ": " or ""
        error(("%sexpected %s, got %s"):format(label, Describe(expected), Describe(actual)), 2)
    end
end

--------------------------------------------------------------------------------
-- Running
--------------------------------------------------------------------------------

local runner = {}

--- Reads a test file and returns the names of its tests, one per line.
function runner.open(path)
    LoadFile(path, suite)
    local names = {}
    for i, test in ipairs(tests) do
        names[i] = test.name
    end
    return table.concat(names, "\n")
end

--- Runs one test. Returns nil, or what failed and where.
function runner.run(position)
    local ok, problem = xpcall(tests[position].run, traceback)
    if not ok then
        return problem
    end
    -- The addon goes on after an error of its own, so the test has to look for them.
    local errors = suite.game.takeErrors()
    return #errors > 0 and "error in the addon: " .. table.concat(errors, "\n") or nil
end

return runner
