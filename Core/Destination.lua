--[[----------------------------------------------------------------------------
    OMW? - Destination
    Where the group goes to, or the player alone: a dungeon, a city or a town.

    A dungeon is read from the finder: the one of the listing of the group, or else the
    one that the player looks for among the others. Either way only if it is one
    and not several. What the leader of the group chose wins over it, if both have
    the addon. The player can also choose here where to go, and that wins over
    everything until they say otherwise.

    The game takes the listing away when the group is full, so what it said stays
    until the group ends, also through a /reload. What the player looks for lasts
    as long as it is chosen there. What the player chooses alone stays until they
    choose something else, or until a group that came later ends. The player can also
    choose themself: then the others come to where they are.

    Without anywhere to go, or with a dungeon whose door nobody knows, what can be told is how
    long the others need to reach the player. Then the player is the door.
------------------------------------------------------------------------------]]

local _, ns = ...

local Destination = ns:NewModule("Destination")

local DUNGEONS = 2 -- the category of the finder. The others, such as raids and quests, are not for this addon

local NO_ACTIVITY_GROUP = 0 -- where the finder has what is in none of its groups

local SEARCH_SECONDS = 2 -- between two looks at what the player looks for
local GROUP_SECONDS = 10 -- after logging in, what the game can take to tell that there is a group. A guess

Destination.name = nil -- the dungeon or the town, in the language of the game, or nil
Destination.kind = nil -- "DUNGEON", "CITY", "TOWN", "PLAYER" when the player chose that the others come to them, or nil
Destination.isFromLeader = false -- when it is what the leader of the group chose, and not the player nor the finder
Destination.isTown = false -- also a city. Nobody goes into one through a door
Destination.isToPlayer = true -- when the ranges are to the player, because there is no dungeon or its door is not known

-- { listed, chosen, town, isPlayer, isOfGroup }: the dungeon of the listing, the one that the player chose here and the
-- area of the town that they chose instead, numbers or false, whether they chose themself, and whether what they chose
-- ends with the group.
local saved
local current -- the activity that the group goes to, or nil
local currentTown -- the area of the town that it goes to instead, or nil
local isListed = false -- true when there is a listing now that says the dungeon
local searched -- the only dungeon that the player looks for in the finder, or nil. As there, a /reload forgets it
local followed -- the goal of Estimate that is the player, while the ranges go to them

--------------------------------------------------------------------------------
-- Doors
--------------------------------------------------------------------------------

--- Makes the player the door, unless they are still near the last place where they were it.
local function FollowPlayer()
    local goal = ns.Estimate:GetPlayerGoal()
    if goal and goal ~= followed then
        followed = goal
        ns.Estimate:SetGoal(goal)
    end
end

local function GetTownDoors(area)
    return ns.World:GetTownDoors(area, ns.Client:GetFaction("player"))
end

--- Tells the other modules where the group goes: to the current dungeon, to the current town or nowhere.
local function Apply(name, kind)
    local info = current and C_LFGList.GetActivityInfoTable(current)
    local doors = info and ns.Entrances:GetDoors(current, info.mapID) or currentTown and GetTownDoors(currentTown)
    Destination.name, Destination.kind = name, kind
    Destination.isTown, Destination.isToPlayer = currentTown ~= nil, not doors
    ns.Trace:Write("DESTINATION", "player", current, currentTown)
    ns.Status:SetDoors(doors or {}, info and doors and ns.World:GetStone(current))
    ns.Estimate:SetDoors(doors or {})
    if Destination.isToPlayer then
        followed = nil
        FollowPlayer()
    end
    ns.Roster:FollowPlayer(name ~= nil)
    ns:SendMessage(ns.MESSAGES.DESTINATION_CHANGED)
end

--------------------------------------------------------------------------------
-- Which one
--------------------------------------------------------------------------------

--- A dungeon of the finder as the game describes it, or nil if it is not one.
local function GetDungeon(activity)
    local info = C_LFGList.GetActivityInfoTable(activity)
    return info and info.categoryID == DUNGEONS and info or nil
end

--- The name of a dungeon as the finder writes it.
local function GetName(dungeon)
    local shortName = dungeon.shortName
    return shortName and shortName ~= "" and shortName or dungeon.fullName
end

--- The name of a town where the player can go, or nil. The one that a character of the other faction chose is none.
--- @return string|nil name
--- @return string|nil kind "CITY" or "TOWN"
local function GetTown(area)
    local doors = GetTownDoors(area)
    if doors then
        return ns.Client:GetAreaName(area), doors[1].isCity and "CITY" or "TOWN"
    end
end

--- What there is of a choice, or nothing if the game does not have it or the player cannot go there.
--- @param activity number|false|nil
--- @param town number|false|nil its area, which wins
--- @return table|nil goal { activity, town, name, kind }, with one of the first two
local function Look(activity, town)
    local name, kind
    if town then
        name, kind = GetTown(town)
    end
    if name then
        return { town = town, name = name, kind = kind }
    end
    local dungeon = activity and GetDungeon(activity)
    return dungeon and { activity = activity, name = GetName(dungeon), kind = "DUNGEON" } or nil
end

--- Where to go without a choice of the player: where the leader chose, or else to the dungeon of the finder.
--- @return table|nil goal see Look
--- @return string|nil source "LEADER" or "FINDER"
local function LookAutomatic()
    local goal = Look(ns.Share:GetLeaderChoice())
    if goal then
        return goal, "LEADER"
    end
    goal = Look(saved.listed or searched)
    return goal, goal and "FINDER"
end

local NOWHERE, PLAYER = {}, { kind = "PLAYER" }

--- Goes to where the player chose, or else to where "Automatic" does.
local function Update()
    local goal, source = saved.isPlayer and PLAYER or Look(saved.chosen, saved.town), nil
    if not goal then
        goal, source = LookAutomatic()
        goal = goal or NOWHERE
    end
    Destination.isFromLeader = source == "LEADER"
    if
        current ~= goal.activity
        or currentTown ~= goal.town
        or Destination.name ~= goal.name
        or Destination.kind ~= goal.kind
    then
        current, currentTown = goal.activity, goal.town
        Apply(goal.name, goal.kind)
    end
end

--- Keeps what the player chose, and goes there.
--- @param activity number|false
--- @param town number|false
--- @param isPlayer boolean
local function Keep(activity, town, isPlayer)
    saved.chosen, saved.town, saved.isPlayer = activity, town, isPlayer
    saved.isOfGroup = ns.Roster:GetGroupSize() > 0
    Update()
    ns:SendMessage(ns.MESSAGES.CHOICE_CHANGED)
end

--- Goes to a dungeon, whatever the finder says, until the group ends if there is one.
--- @param activity number|nil its number, or nil to go back to the one of the leader or of the finder
--- @return string|nil name nil if it is not a dungeon, and then the others say it too
function Destination:Choose(activity)
    local dungeon = activity and GetDungeon(activity)
    Keep(dungeon and activity or false, false, false)
    return dungeon and GetName(dungeon) or nil
end

--- The same with a town or a city.
--- @param area number one of Destination:GetTowns
function Destination:ChooseTown(area)
    Keep(false, area, false)
end

--- Makes the others come to the player, wherever they are, whatever the finder says.
function Destination:ChoosePlayer()
    Keep(false, false, true)
end

--- Who says where the group goes, though the player may have chosen something else.
--- @return string|nil source "LEADER" or "FINDER"
function Destination:GetSource()
    return select(2, LookAutomatic())
end

--- What the player chose. Nothing when it is of the leader or of the finder, or the player.
--- @return number|nil activity
--- @return number|nil town its area
function Destination:GetChosen()
    return saved.chosen or nil, saved.town or nil
end

--- The dungeon that the group goes to, or nil if it is not known.
--- @return number|nil activity
function Destination:GetActivity()
    return current
end

--- Returns whether the player is in the dungeon where the group goes. Of one whose map the finder does not say, being
--- in any is enough.
--- @return boolean
function Destination:IsReached()
    local map, info = ns.Client:GetDungeon(), current and C_LFGList.GetActivityInfoTable(current)
    return map ~= nil and info ~= nil and (info.mapID or map) == map
end

--- Looks again at the doors of the dungeon, when there is another one.
function Destination:Refresh()
    Apply(self.name, self.kind)
end

local function IsBefore(dungeon, other)
    if dungeon.minLevel ~= other.minLevel then
        return dungeon.minLevel < other.minLevel
    elseif dungeon.maxLevel ~= other.maxLevel then
        return dungeon.maxLevel < other.maxLevel
    end
    return dungeon.name < other.name
end

--- Every dungeon that the finder offers, from the lowest level to the highest. A level is 0 when it says none.
--- @return table[] dungeons { activity, name, minLevel, maxLevel }
function Destination:GetDungeons()
    local dungeons = {}
    local function AddGroup(group)
        for _, activity in ipairs(C_LFGList.GetAvailableActivities(DUNGEONS, group)) do
            local info = GetDungeon(activity)
            if info then
                dungeons[#dungeons + 1] = {
                    activity = activity,
                    name = GetName(info),
                    minLevel = info.minLevelSuggestion,
                    maxLevel = info.maxLevelSuggestion,
                }
            end
        end
    end
    AddGroup(NO_ACTIVITY_GROUP)
    for _, group in ipairs(C_LFGList.GetAvailableActivityGroups(DUNGEONS)) do
        AddGroup(group)
    end
    table.sort(dungeons, IsBefore)
    return dungeons
end

local function IsNameBefore(town, other)
    return town.name < other.name
end

--- Every city and every town where the player can go, by their names.
--- @return table[] cities { area, name, zone }
--- @return table[] towns the same. The zone is the name of the one where it is, or nil
function Destination:GetTowns()
    local cities, towns = {}, {}
    for _, town in ipairs(ns.World:GetTowns(ns.Client:GetFaction("player"))) do
        local name = ns.Client:GetAreaName(town.area)
        if name then
            local list = town.isCity and cities or towns
            local zone = ns.Client:GetZoneName(ns.World:GetZone(town.land))
            list[#list + 1] = { area = town.area, name = name, zone = zone }
        end
    end
    table.sort(cities, IsNameBefore)
    table.sort(towns, IsNameBefore)
    return cities, towns
end

--------------------------------------------------------------------------------
-- The finder
--------------------------------------------------------------------------------

--- Reads the listing of the group. Without one, everything stays as it was.
local function ReadListing()
    local listing = C_LFGList.GetActiveEntryInfo()
    if not listing then
        isListed = false
        return
    end
    local dungeon, count = false, 0
    for _, activity in ipairs(listing.activityIDs) do
        if GetDungeon(activity) then
            dungeon, count = activity, count + 1
        end
    end
    isListed = count == 1
    saved.listed = isListed and dungeon
    Update()
end

--- The only dungeon that the player looks for in the finder, or nil. No function of the game tells it: it is what the
--- window of the finder keeps, and that window loads the first time that it opens.
local function GetSearched()
    local dropdown = LFGBrowseFrame and LFGBrowseFrame.ActivityDropdown
    local selected = dropdown and dropdown.selectedValues
    local activity = selected and #selected == 1 and selected[1]
    return activity and GetDungeon(activity) and activity or nil
end

--- Follows what the player looks for, when it changes. With a listing it is only noted: that one goes away when the
--- group is full, and it cannot be then that the group goes somewhere else.
local function FollowSearch()
    local found = GetSearched()
    if found == searched then
        return
    end
    searched = found
    if found and not isListed then
        saved.listed = false
    end
    Update()
end

--- Without a group, forgets what was chosen for it, and also the listing if it is not there to make another one.
local function ForgetWithoutGroup()
    if ns.Roster:GetGroupSize() == 0 then
        if saved.isOfGroup then
            saved.chosen, saved.town, saved.isPlayer = false, false, false
        end
        saved.isOfGroup = false
        saved.listed = isListed and saved.listed
        Update()
    end
end

function Destination:OnInitialize()
    -- Earlier versions could only choose for a group.
    local defaults = { listed = false, chosen = false, town = false, isPlayer = false, isOfGroup = true }
    saved = ns.Database:Section("destination", defaults)
end

function Destination:OnLogin()
    Update()
    ReadListing()
    if Destination.isToPlayer then
        FollowPlayer()
    end
    C_Timer.NewTicker(SEARCH_SECONDS, FollowSearch) -- also alone, when nobody is looked at
    C_Timer.NewTicker(GROUP_SECONDS, ForgetWithoutGroup, 1)
end

ns:RegisterEvent("LFG_LIST_ACTIVE_ENTRY_UPDATE", ReadListing)

ns:RegisterMessage(ns.MESSAGES.GROUP_STARTED, function()
    saved.isOfGroup = true
end)

-- Another destination makes the others look at everybody again, so it waits until they have forgotten who left.
ns:RegisterMessage(ns.MESSAGES.GROUP_ENDED, ForgetWithoutGroup)

ns:RegisterMessage(ns.MESSAGES.LEADER_CHANGED, Update)
ns:RegisterMessage(ns.MESSAGES.LEADER_CHOICE_CHANGED, Update)

ns:RegisterMessage(ns.MESSAGES.SAMPLED, function() -- Estimate loads later, so it already goes to the new place
    if Destination.isToPlayer then
        FollowPlayer()
    end
end)
