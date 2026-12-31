--[[----------------------------------------------------------------------------
    OMW? - Database
    Owns what is saved: OMWDB, which is one for the whole account, and OMWCharDB,
    which each character has their own of.

    Layout:
      OMWDB = {
          schema = <number>,   -- shape of the data, see MIGRATIONS
          <section> = { ... }, -- one for each module that saves something
      }
      OMWCharDB = {
          owner = { mark, class, level }, -- whose data it is, see IsOfAnother
          <section> = { ... },
      }

    A module asks for its section in OnInitialize, and says there what is in it. The
    options and the places of the windows are of the account. Where the player goes
    or flies to is of the character.

    The game keeps OMWCharDB by the name of the character. Whoever is created with
    the name of a deleted one would find what that one left, so it is looked at who
    plays before any other module uses it.

    Nothing that names a player is ever saved, and of its owner only a number.
------------------------------------------------------------------------------]]

local _, ns = ...

local Database = ns:NewModule("Database")
Database.isEssential = true -- without the saved data nothing must be written over it

local FIRST_SCHEMA = 1

local characterDefaults = {} -- { [section] = its defaults }, of the ones that the modules asked for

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
    characterDefaults[name] = defaults
    return GetSection(self.characterDb, name, defaults)
end

--- Returns whether what was saved is of a character who is not the one who plays. Without the mark of both, it is known
--- by their class and level: nobody changes the first one or loses the second one.
--- @param owner table as it was saved, by any version or damaged
--- @param player table the one who plays, the same
local function IsOfAnother(owner, player)
    if type(owner.mark) == "number" and player.mark then
        return owner.mark ~= player.mark
    end
    return type(owner.class) == "number" and player.class ~= nil and owner.class ~= player.class
        or type(owner.level) == "number" and player.level ~= nil and player.level < owner.level
end

--- Empties what was saved of a character. The modules have their sections already, so each one stays the same table.
local function ForgetCharacter(db)
    for name, section in pairs(db) do
        local defaults = characterDefaults[name]
        if defaults and type(section) == "table" then
            for key in pairs(section) do
                section[key] = nil
            end
            ApplyDefaults(section, defaults)
        else
            db[name] = nil
        end
    end
end

--- The one of the version 1.0.0 has no owner, and stays with who plays.
function Database:OnLogin()
    local owner, client = self.characterDb.owner, ns.Client
    local player =
        { mark = client:GetOwnMark(), class = client:GetClassNumber("player"), level = client:GetLevel("player") }
    if type(owner) == "table" and IsOfAnother(owner, player) then
        ForgetCharacter(self.characterDb)
    end
    self.characterDb.owner = player
end
