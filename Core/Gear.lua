--[[----------------------------------------------------------------------------
    OMW? - Gear
    How worn the gear of each one is, and how many pieces are broken.

    The game tells it only of the player. The others say it themselves if they
    have the addon: see Share. It goes in steps of STEP_PERCENT, so that a fight
    is not a message for each hit.
------------------------------------------------------------------------------]]

local _, ns = ...

local Gear = ns:NewModule("Gear")

local STEP_PERCENT = 5
local WARNING_PERCENT = 50 -- what is left of it. In a dungeon people die, and nobody wants to leave it to repair

local percent, broken -- of the player: see Gear:Get. Nil if nothing they wear can break

local function Update()
    local left, whole, count = 0, 0, 0
    for slot = INVSLOT_FIRST_EQUIPPED, INVSLOT_LAST_EQUIPPED do
        local current, maximum = ns.Client:GetDurability(slot)
        if current then
            left, whole = left + current, whole + maximum
            count = count + (current == 0 and 1 or 0)
        end
    end
    local before, brokenBefore = percent, broken
    if whole > 0 then -- rounded up: zero is only for when nothing is left
        percent, broken = math.ceil(100 * left / whole / STEP_PERCENT) * STEP_PERCENT, count
    else
        percent, broken = nil, nil
    end
    if percent ~= before or broken ~= brokenBefore then
        ns:SendMessage(ns.MESSAGES.GEAR_CHANGED)
    end
end

--- The same as Gear:Get, of the player, also when they are in no group.
--- @return number|nil percent, number|nil broken
function Gear:GetOwn()
    return percent, broken
end

--- How much is left of the gear of a member, or nil if nobody knows.
--- @return number|nil percent of all the pieces together
--- @return number|nil broken how many pieces are of no use until they are repaired
function Gear:Get(member)
    if member.isPlayer then
        return self:GetOwn()
    end
    return ns.Share:GetGear(member)
end

--- What is worth a warning in the gear of a member: "BROKEN", "WORN" or nil.
--- @return string|nil
function Gear:GetWarning(member)
    local left, brokenPieces = self:Get(member)
    if not left then
        return nil
    elseif brokenPieces > 0 then
        return "BROKEN"
    end
    return left <= WARNING_PERCENT and "WORN" or nil
end

function Gear:OnLogin()
    Update()
end

ns:RegisterEvent("UPDATE_INVENTORY_DURABILITY", Update)
ns:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", Update)
