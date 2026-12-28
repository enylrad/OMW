--[[----------------------------------------------------------------------------
    OMW? - Destination
    Which dungeon the group goes to.

    It is read from the listing of the group in the finder. A listing with one
    dungeon needs nobody to say anything. With several, one of them has to be
    chosen, and until then there is no destination.

    The game takes the listing away when the group is full, so the destination
    stays until the group ends, also through a /reload.

    Of a dungeon whose door nobody knows, what can be told is how long the others
    need to reach the player. Then the player is the door.
------------------------------------------------------------------------------]]

local _, ns = ...

local Destination = ns:NewModule("Destination")

local DUNGEONS = 2 -- the category of the finder. The others, such as raids and quests, are not for this addon

local FOLLOW_DISTANCE = 200 -- yards that the player moves before the way to them is looked for again
local GROUP_SECONDS = 10 -- after logging in, what the game can take to tell that there is a group. A guess

Destination.name = nil -- the dungeon, in the language of the game, or nil
Destination.choices = {} -- the dungeons of the listing as { activity, name }, when there are several
Destination.isToPlayer = false -- true when the ranges are to the player, because the door is not known

local saved -- { activity = number or false }
local followed = {} -- the place of the player that the ranges go to

--------------------------------------------------------------------------------
-- Doors
--------------------------------------------------------------------------------

--- Makes the player the door, unless they are still near the last place where they were it.
local function FollowPlayer()
    local north, west, continent = ns.Client:GetPosition("player")
    if not north then
        return
    end
    local land = ns.World:GetLand(ns.Client:GetZone("player"), north, west)
    local isSame = followed.land == land and followed.continent == continent
    if isSame and math.sqrt((north - followed.north) ^ 2 + (west - followed.west) ^ 2) < FOLLOW_DISTANCE then
        return
    end
    followed = { north = north, west = west, continent = continent, land = land }
    ns.Estimate:SetDoors({ followed })
end

--- Tells the other modules where the group goes.
local function Apply(activity, name)
    local info = activity and C_LFGList.GetActivityInfoTable(activity)
    local doors = info and ns.Entrances:GetDoors(activity, info.mapID)
    Destination.name, Destination.isToPlayer = name, activity ~= nil and not doors
    ns.Status:SetDoors(doors or {})
    ns.Estimate:SetDoors(doors or {})
    if Destination.isToPlayer then
        followed = {}
        FollowPlayer()
    end
end

--------------------------------------------------------------------------------
-- Which one
--------------------------------------------------------------------------------

--- The name of a dungeon of the finder, or nil if it is not one.
local function GetDungeonName(activity)
    local info = C_LFGList.GetActivityInfoTable(activity)
    return info and info.categoryID == DUNGEONS and info.fullName or nil
end

--- Says which dungeon the group goes to.
--- @param activity number|nil the one of the finder, or nil for none
--- @return string|nil name nil if it is not a dungeon, and then there is no destination
function Destination:Choose(activity)
    local name = activity and GetDungeonName(activity)
    activity = name and activity or nil
    if (saved.activity or nil) ~= activity or self.name ~= name then
        saved.activity = activity or false
        Apply(activity, name)
    end
    return name
end

--- Looks again at the doors of the dungeon, when there is another one.
function Destination:Refresh()
    Apply(saved.activity or nil, self.name)
end

--- Reads the listing of the group. Without one, everything stays as it was.
local function ReadListing()
    local listing = C_LFGList.GetActiveEntryInfo()
    if not listing then
        return
    end
    local choices, isChosenThere = {}, false
    for _, activity in ipairs(listing.activityIDs) do
        local name = GetDungeonName(activity)
        if name then
            choices[#choices + 1] = { activity = activity, name = name }
            isChosenThere = isChosenThere or activity == saved.activity
        end
    end
    Destination.choices = #choices > 1 and choices or {}
    if #choices <= 1 then
        Destination:Choose(choices[1] and choices[1].activity)
    elseif not isChosenThere then
        Destination:Choose(nil)
    end
end

--- Forgets the destination when there is no group, nor a listing to make one.
local function ForgetWithoutGroup()
    if #ns.Roster.members == 0 and not C_LFGList.GetActiveEntryInfo() then
        Destination.choices = {}
        Destination:Choose(nil)
    end
end

function Destination:OnInitialize()
    saved = ns.Database:Section("destination", { activity = false })
end

function Destination:OnLogin()
    self:Choose(saved.activity or nil)
    ReadListing()
    C_Timer.NewTicker(GROUP_SECONDS, ForgetWithoutGroup, 1)
end

ns:RegisterEvent("LFG_LIST_ACTIVE_ENTRY_UPDATE", ReadListing)

ns:RegisterMessage(ns.MESSAGES.MEMBER_LEFT, function(_, member)
    if member.isPlayer then
        ForgetWithoutGroup()
    end
end)

ns:RegisterMessage(ns.MESSAGES.SAMPLED, function() -- Estimate loads later, so it already goes to the new place
    if Destination.isToPlayer then
        FollowPlayer()
    end
end)
