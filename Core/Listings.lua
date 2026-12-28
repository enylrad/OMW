--[[----------------------------------------------------------------------------
    OMW? - Listings
    How far who leads a listing of the finder is, before anybody invites them.

    The finder tells where that player is with the name of a zone, in the
    language of the game, and nothing else. The maps of the zones have the same
    names, so the name says the map, and Estimate the range from there. It can be
    the name of a dungeon too: then they are in it, and nobody knows for how long.

    The range goes to the dungeon of the listing, which is the one that its row
    says. When there are several, to the one of the player if it is one of them.
    It is the zone of when the finder answered: they may have moved.

    The names of who is in a listing are not read, and nothing of it is kept.
------------------------------------------------------------------------------]]

local _, ns = ...

local Listings = ns:NewModule("Listings")

local zones -- { [name] = map }, made the first time that it is needed
local dungeonNames -- { [name] = true }, the same
local goals = {} -- { [activity] = goal, or false when nobody knows its door }

--------------------------------------------------------------------------------
-- Names of places
--------------------------------------------------------------------------------

--- The map of a zone, or nil if no zone is called like that. Two maps with the same name are of the same place.
local function GetZone(name)
    if not zones then
        zones = {}
        ns.World:ForEachZone(function(zone)
            local info = C_Map.GetMapInfo(zone)
            if info and info.name then
                zones[info.name] = math.min(zone, zones[info.name] or zone)
            end
        end)
    end
    return zones[name]
end

--- Returns whether a place is a dungeon. The finder and the game do not always call them the same.
local function IsDungeon(name)
    if not dungeonNames then
        dungeonNames = {}
        for _, dungeon in ipairs(ns.Destination:GetDungeons()) do
            local info = C_LFGList.GetActivityInfoTable(dungeon.activity)
            dungeonNames[info.fullName] = true
            if info.mapID then
                dungeonNames[GetRealZoneText(info.mapID)] = true
            end
        end
    end
    return dungeonNames[name] == true
end

--------------------------------------------------------------------------------
-- Where to
--------------------------------------------------------------------------------

--- The dungeon that a listing is for, or nil if they are several. The wings of the same one count as one.
local function GetOnlyActivity(activities)
    local only, map
    for _, activity in ipairs(activities) do
        local info = C_LFGList.GetActivityInfoTable(activity)
        if not info or only and (not map or info.mapID ~= map) then
            return nil
        end
        only, map = only or activity, info.mapID
    end
    return only
end

--- The dungeon of the player when a listing is for it, or nil.
local function GetSharedActivity(activities)
    local wanted = ns.Destination:GetActivity()
    for _, activity in ipairs(activities) do
        if activity == wanted then
            return activity
        end
    end
end

--- Where the range of a listing goes to, or nil if it is not known.
local function GetGoal(activities)
    local activity = GetSharedActivity(activities) or GetOnlyActivity(activities)
    if not activity then
        return nil
    end
    if goals[activity] == nil then
        local info = C_LFGList.GetActivityInfoTable(activity)
        local doors = info and ns.Entrances:GetDoors(activity, info.mapID)
        goals[activity] = doors and ns.Estimate:NewGoal(doors) or false
    end
    return goals[activity] or nil
end

ns:RegisterMessage(ns.MESSAGES.DESTINATION_CHANGED, function() -- also when the player learned a door
    goals = {}
end)

--------------------------------------------------------------------------------
-- What the others ask
--------------------------------------------------------------------------------

--- The range from a zone, or nil if there is no way that the addon knows of.
local function GetRange(leader, zone, goal)
    local traveler = { faction = ns.Client:GetFaction("player"), level = leader.level, class = leader.class }
    if not zone or not goal or not traveler.faction then
        return nil
    end
    local soonest, latest = ns.Estimate:FromZone(traveler, zone, goal)
    if not soonest then
        return nil
    end
    local nearness = ns.Estimate:GetNearness(zone, latest, goal)
    soonest, latest = ns.Estimate:Round(soonest, latest)
    return { soonest = soonest, latest = latest, nearness = nearness }
end

--- Where who leads a listing is, and how long they need to reach the dungeon. Nil if the finder does not tell.
--- @param result number the one of the finder
--- @return table|nil place { area, isInside, range }: the name of the place, whether it is a dungeon, and
---   { soonest, latest, nearness }, or nil if it is not known. See Estimate:Get and Estimate:GetNearness
function Listings:GetPlace(result)
    local activities, leader = ns.Client:GetListing(result)
    if not activities or not leader.area then
        return nil
    end
    local zone = GetZone(leader.area)
    return {
        area = leader.area,
        isInside = not zone and IsDungeon(leader.area),
        range = GetRange(leader, zone, GetGoal(activities)),
    }
end

--- How long who leads a listing needs to reach the player. Nil if it is not known.
--- @param result number the one of the finder
--- @return table|nil range see Listings:GetPlace
function Listings:GetRangeToPlayer(result)
    local activities, leader = ns.Client:GetListing(result)
    if activities and leader.area then
        return GetRange(leader, GetZone(leader.area), ns.Estimate:GetPlayerGoal())
    end
end
