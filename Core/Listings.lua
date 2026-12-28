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
local dungeons -- { [name] = { [activity] = true } }, the same. The wings of a dungeon share its name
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

local function AddDungeon(name, activity)
    dungeons[name] = dungeons[name] or {}
    dungeons[name][activity] = true
end

--- The dungeons that a place can be, or nil if it is none. The finder and the game do not always call them the same.
local function GetDungeons(name)
    if not dungeons then
        dungeons = {}
        for _, dungeon in ipairs(ns.Destination:GetDungeons()) do
            local info = C_LFGList.GetActivityInfoTable(dungeon.activity)
            AddDungeon(info.fullName, dungeon.activity)
            if info.mapID then
                AddDungeon(GetRealZoneText(info.mapID), dungeon.activity)
            end
        end
    end
    return dungeons[name]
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

--- Tells apart who is in the dungeon of their listing and who is in another one. Nil if the place is not a dungeon.
local function GetInside(area, activities)
    local inside = GetDungeons(area)
    if not inside then
        return nil
    end
    local shared = GetSharedActivity(activities)
    for _, activity in ipairs(shared and { shared } or activities) do
        if inside[activity] then
            return "ITS_DUNGEON"
        end
    end
    return "OTHER_DUNGEON"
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

--- How long somebody needs from the zone where they are, or nil if there is no way that the addon knows of.
--- @param player table { level, class, area }: see Client:GetListing
--- @param goal table|nil see Estimate:NewGoal
--- @return table|nil range see Listings:Locate
function Listings:GetRange(player, goal)
    local traveler = { faction = ns.Client:GetFaction("player"), level = player.level, class = player.class }
    local zone = player.area and GetZone(player.area)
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

--- Where somebody is, and how long they need to reach a dungeon. Nil if it is not known where they are.
--- @param player table { level, class, area }: see Client:GetListing
--- @param activities number[] the dungeons that they would go to
--- @param goal table|nil where the range goes to when it is not to the dungeon. See Estimate:NewGoal
--- @return table|nil place { area, inside, range }: the name of the place, "ITS_DUNGEON" or "OTHER_DUNGEON" if they are
---   in one, and { soonest, latest, nearness } if it is known. See Estimate:Get and Estimate:GetNearness
function Listings:Locate(player, activities, goal)
    if not player.area then
        return nil
    end
    return {
        area = player.area,
        inside = not GetZone(player.area) and GetInside(player.area, activities) or nil,
        range = self:GetRange(player, goal or GetGoal(activities)),
    }
end

--- Where who leads a listing is, and how long they need to reach its dungeon. Nil if the finder does not tell.
--- @param result number the one of the finder
--- @return table|nil place see Listings:Locate
function Listings:GetPlace(result)
    local activities, leader = ns.Client:GetListing(result)
    return activities and self:Locate(leader, activities)
end

--- How long who leads a listing needs to reach the player. Nil if it is not known.
--- @param result number the one of the finder
--- @return table|nil range see Listings:Locate
function Listings:GetRangeToPlayer(result)
    local activities, leader = ns.Client:GetListing(result)
    return activities and self:GetRange(leader, ns.Estimate:GetPlayerGoal())
end
