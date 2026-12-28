--[[----------------------------------------------------------------------------
    OMW? - Options
    What the player can choose. Nobody has to: without touching anything, the
    addon does what it did before there were options.

    The page that shows them is UI/Options.lua.
------------------------------------------------------------------------------]]

local _, ns = ...

local Options = ns:NewModule("Options")

Options.MIN_SCALE, Options.MAX_SCALE, Options.SCALE_STEP = 70, 130, 5 -- percent
Options.ONLY_BROKEN = 0
Options.GEAR_WARNINGS = { 70, 50, 30, Options.ONLY_BROKEN } -- what is left of the gear, in percent

Options.DEFAULTS = {
    opensForDungeon = true,
    opensWithFinder = true,
    closesWhenArrived = true,
    scale = 100, -- of the panel, in percent
    showsInFinder = true,
    showsWhispers = true,
    asksWithAnyClick = false, -- where who whispers is: with any click on the panel, and not only on its button
    sharesWithGroup = true,
    gearWarning = 50, -- in a dungeon people die, and nobody wants to leave it to repair
}

--- The values that are not only yes or no.
local IS_VALID = {
    scale = function(value)
        return value >= Options.MIN_SCALE and value <= Options.MAX_SCALE
    end,
    gearWarning = function(value)
        return tContains(Options.GEAR_WARNINGS, value)
    end,
}

local function IsValid(name, value)
    return type(value) == type(Options.DEFAULTS[name]) and (not IS_VALID[name] or IS_VALID[name](value))
end

--- What the player chose, or what the addon does by itself.
--- @param name string one of Options.DEFAULTS
function Options:Get(name)
    return self.saved[name]
end

--- Changes an option, and tells it.
function Options:Set(name, value)
    if IsValid(name, value) and value ~= self.saved[name] then
        self.saved[name] = value
        ns:SendMessage(ns.MESSAGES.OPTION_CHANGED, name)
    end
end

function Options:OnInitialize()
    self.saved = ns.Database:Section("options", self.DEFAULTS)
    for name, default in pairs(self.DEFAULTS) do
        if not IsValid(name, self.saved[name]) then
            self.saved[name] = default
        end
    end
end
