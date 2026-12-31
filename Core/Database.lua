--[[----------------------------------------------------------------------------
    OMW? - Database
    Owns what is saved: OMWDB, which is one for the whole account, and OMWCharDB,
    which each character has their own of.

    Layout:
      OMWDB = {
          schema = <number>,   -- shape of the data, see MIGRATIONS
          <section> = { ... }, -- one for each module that saves something
      }
      OMWCharDB = { <section> = { ... } }

    A module asks for its section in OnInitialize, and says there what is in it. The
    options and the places of the windows are of the account. Where the player goes
    or flies to is of the character.

    Nothing that names another player is ever saved.
------------------------------------------------------------------------------]]

local _, ns = ...

local Database = ns:NewModule("Database")
Database.isEssential = true -- without the saved data nothing must be written over it

local FIRST_SCHEMA = 1

-- Changes of the shape of the saved data, in order, as { version = <schema it leaves>, run = function(db) }. Each one
-- runs once, before any module reads the data, which may be as any older version left it, or damaged. One that was
-- published is never edited: another change is another entry.
Database.MIGRATIONS = {
    {
        version = 2,
        run = function(db) -- they are of each character now, and nobody knows of which one these were
            db.destination, db.flight = nil, nil
        end,
    },
}

--- Fills in what `target` lacks with copies of `defaults`, also inside its tables.
local function ApplyDefaults(target, defaults)
    for key, value in pairs(defaults) do
        if type(value) == "table" then
            target[key] = ApplyDefaults(type(target[key]) == "table" and target[key] or {}, value)
        elseif target[key] == nil then
            target[key] = value
        end
    end
    return target
end

local function Migrate(db)
    for _, migration in ipairs(Database.MIGRATIONS) do
        if db.schema < migration.version then
            migration.run(db)
            db.schema = migration.version
        end
    end
end

function Database:OnInitialize()
    local db = _G.OMWDB
    if type(db) ~= "table" then
        local newest = self.MIGRATIONS[#self.MIGRATIONS]
        db = { schema = newest and newest.version or FIRST_SCHEMA }
        _G.OMWDB = db
    elseif type(db.schema) ~= "number" then
        db.schema = FIRST_SCHEMA
    end
    Migrate(db)
    self.db = db
    if type(_G.OMWCharDB) ~= "table" then
        _G.OMWCharDB = {}
    end
    self.characterDb = _G.OMWCharDB
end

local function GetSection(db, name, defaults)
    local section = db[name]
    db[name] = ApplyDefaults(type(section) == "table" and section or {}, defaults)
    return db[name]
end

--- The part of the saved data that belongs to a module, for the whole account. What is written in it is saved.
--- @param name string
--- @param defaults table what the section holds when nothing was saved
--- @return table section
function Database:Section(name, defaults)
    return GetSection(self.db, name, defaults)
end

--- The same, for what is only of the character who plays.
--- @param name string
--- @param defaults table
--- @return table section
function Database:CharacterSection(name, defaults)
    return GetSection(self.characterDb, name, defaults)
end
