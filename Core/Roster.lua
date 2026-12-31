--[[----------------------------------------------------------------------------
    OMW? - Roster
    Who is in the group: the player and up to four more. The others of a raid are
    not in it, since the addon is for the group of a dungeon.

    Without a group it is empty, or only the player when they go somewhere.

    A member is the same table from the moment they join until they leave,
    although the game gives them another unit when somebody before them leaves:
      { key = "Name Surname", unit = "party2", isPlayer = false }

    Whoever joins is known when the game tells the name, which can be later.
------------------------------------------------------------------------------]]

local _, ns = ...

local Roster = ns:NewModule("Roster")

local OTHERS = { "party1", "party2", "party3", "party4" }
local IS_OTHER = { party1 = true, party2 = true, party3 = true, party4 = true }

Roster.GROUP_SIZE = #OTHERS + 1 -- a full one: the others and the player
Roster.members = {} -- the player first, and the others in the order of the game
Roster.leader = nil -- the member who leads the group. Nil without one, or while the game does not tell

local isPlayerFollowed = false -- also without a group

local function Find(members, field, value)
    for _, member in ipairs(members) do
        if member[field] == value then
            return member
        end
    end
end

--- The units of the others that hold somebody now.
local function GetUnits()
    local units = {}
    if IsInRaid() then
        return units
    end
    for _, unit in ipairs(OTHERS) do
        if ns.Client:Exists(unit) then
            units[#units + 1] = unit
        end
    end
    return units
end

--- Who is in each of the units, by their name. The game may hide the names in the middle of a group: then a unit still
--- holds whoever had it, but only if nobody came or left, because that moves the others from one unit to another.
local function Identify(units, before)
    local found, unnamed = {}, {}
    for i, unit in ipairs(units) do
        local key = ns.Names:GetUnitKey(unit)
        if key then
            found[i] = Find(before, "key", key) or { key = key, isPlayer = false }
            found[i].unit = unit
        else
            unnamed[#unnamed + 1] = i
        end
    end
    if #units == #before - 1 then
        for _, i in ipairs(unnamed) do
            found[i] = Find(before, "unit", units[i])
        end
    end
    return found
end

--- Tells the other modules, and the debug log, who is in only one of the lists.
local function Announce(message, word, members, others, count)
    for _, member in ipairs(members) do
        if not Find(others, "key", member.key) then
            ns.Trace:WriteMember(word, member, count)
            ns:SendMessage(message, member)
        end
    end
end

--- Who leads the group now. The game can hide it inside a dungeon, and then it is still whoever it was.
local function FindLeader(members, before)
    if #members > 1 then
        for _, member in ipairs(members) do
            if ns.Client:IsLeader(member.unit) then
                return member
            end
        end
        return before and Find(members, "key", before.key)
    end
end

--- Tells the other modules when somebody else leads the group.
local function UpdateLeader()
    local leader = FindLeader(Roster.members, Roster.leader)
    if leader ~= Roster.leader then
        Roster.leader = leader
        ns:SendMessage(ns.MESSAGES.LEADER_CHANGED)
    end
end

--- How many are in the group, with the player. None when they are alone.
--- @return number
function Roster:GetGroupSize()
    return #self.members > 1 and #self.members or 0
end

--- Looks at the group again, and tells who left and who joined.
function Roster:Refresh()
    local before, after, units = self.members, {}, GetUnits()
    local hadGroup = self:GetGroupSize() > 0
    if #units > 0 or isPlayerFollowed then
        after[1] = before[1] or { key = ns.Names:GetUnitKey("player"), unit = "player", isPlayer = true }
        local found = Identify(units, before)
        for i = 1, #units do
            after[#after + 1] = found[i]
        end
    end
    self.members = after
    for _, member in ipairs(before) do
        if not Find(after, "key", member.key) then
            member.unit = nil -- it is of somebody else now
        end
    end
    Announce(ns.MESSAGES.MEMBER_LEFT, "LEFT", before, after, #after)
    Announce(ns.MESSAGES.MEMBER_JOINED, "JOINED", after, before, #after)
    local hasGroup = #after > 1
    if hasGroup ~= hadGroup then
        ns:SendMessage(ns.MESSAGES[hasGroup and "GROUP_STARTED" or "GROUP_ENDED"])
    end
    UpdateLeader()
end

--- Has the player here also without a group, or not any more.
--- @param isFollowed boolean
function Roster:FollowPlayer(isFollowed)
    if isFollowed ~= isPlayerFollowed then
        isPlayerFollowed = isFollowed
        self:Refresh()
    end
end

function Roster:OnLogin()
    self:Refresh()
end

ns:RegisterEvent("GROUP_ROSTER_UPDATE", function()
    Roster:Refresh()
end)

ns:RegisterEvent("PARTY_LEADER_CHANGED", UpdateLeader)

ns:RegisterEvent("UNIT_NAME_UPDATE", function(_, unit)
    if not ns.IsSecret(unit) and IS_OTHER[unit] then
        Roster:Refresh()
    end
end)
