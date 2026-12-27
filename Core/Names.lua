--[[----------------------------------------------------------------------------
    OMW? - Names
    One key for each player, whatever part of the game names them.

    In Forever a player has a first name and a surname, and no realm. The game
    gives them apart, or together with a space or with a hyphen. The key is
    always "Name Surname", so it is also what the player reads.

    A key lives in the memory only: nothing that names a player is saved.
------------------------------------------------------------------------------]]

local _, ns = ...

local Names = ns:NewModule("Names")

local SEPARATORS = "[%s%-]+"

--- The part of a name as text, or nil when the game does not tell it.
local function Clean(text)
    if ns.IsSecret(text) or type(text) ~= "string" then
        return nil
    end
    text = text:gsub(SEPARATORS, " "):match("^ ?(.-) ?$")
    return text ~= "" and text or nil
end

--- The key of a player from their name, whole or in two parts. Nil if the name is not known, or if any part of it is
--- secret: half a name could be the one of somebody else.
--- @param name string|nil
--- @param surname string|nil
--- @return string|nil key
function Names:GetKey(name, surname)
    local first = Clean(name)
    if not first or ns.IsSecret(surname) then
        return nil
    end
    local last = Clean(surname)
    return last and first .. " " .. last or first
end

--- The key of a unit such as "party1". Nil if there is nobody, or while the game does not know yet who it is.
--- @param unit string
--- @return string|nil key
function Names:GetUnitKey(unit)
    return self:GetKey(ns.Client:GetName(unit))
end
