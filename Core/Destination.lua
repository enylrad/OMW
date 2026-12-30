--[[----------------------------------------------------------------------------
    OMW? - Destination
    Which dungeon the group goes to, or the player alone.

    It is read from the finder: the one of the listing of the group, or else the
    one that the player looks for among the others. Either way only if it is one
    and not several. The player can also choose it here, and that wins over the
    finder until they say otherwise.

    The game takes the listing away when the group is full, so what it said stays
    until the group ends, also through a /reload. What the player looks for lasts
    as long as it is chosen there. What the player chooses alone stays until they
    choose something else, or until a group that came later ends.

    Without a dungeon, or with one whose door nobody knows, what can be told is how
    long the others need to reach the player. Then the player is the door.
------------------------------------------------------------------------------]]

local _, ns = ...

local Destination = ns:NewModule("Destination")

local DUNGEONS = 2 -- the category of the finder. The others, such as raids and quests, are not for this addon

local NO_ACTIVITY_GROUP = 0 -- where the finder has what is in none of its groups

local SEARCH_SECONDS = 2 -- between two looks at what the player looks for
local GROUP_SECONDS = 10 -- after logging in, what the game can take to tell that there is a group. A guess

Destination.name = nil -- the dungeon, in the language of the game, or nil
Destination.isToPlayer = true -- when the ranges are to the player, because there is no dungeon or its door is not known

-- { listed, chosen, isOfGroup }: the one of the listing and the one that the player chose here, numbers or false, and
-- whether the chosen one ends with the group.
local saved
local current -- the activity that the group goes to, or nil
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

--- Tells the other modules where the group goes.
local function Apply(activity, name)
    local info = activity and C_LFGList.GetActivityInfoTable(activity)
    local doors = info and ns.Entrances:GetDoors(activity, info.mapID)
    Destination.name, Destination.isToPlayer = name, not doors
    ns.Trace:Write("DESTINATION", "player", activity)
    ns.Status:SetDoors(doors or {}, doors and ns.World:GetStone(activity))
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

--- Goes to the one that the player chose, or else to the one of the finder.
local function Update()
    local activity = saved.chosen or saved.listed or searched
    local dungeon = activity and GetDungeon(activity)
    local name = dungeon and GetName(dungeon) or nil
    activity = name and activity or nil
    if current ~= activity or Destination.name ~= name then
        current = activity
        Apply(activity, name)
    end
end

--- Goes to a dungeon, whatever the finder says, until the group ends if there is one.
--- @param activity number|nil its number, or nil to go back to the one of the finder
--- @return string|nil name nil if it is not a dungeon, and then the finder says it too
function Destination:Choose(activity)
    local dungeon = activity and GetDungeon(activity)
    saved.chosen = dungeon and activity or false
    saved.isOfGroup = ns.Roster:GetGroupSize() > 0
    Update()
    return dungeon and GetName(dungeon) or nil
end

--- The dungeon that the player chose, or nil when it is the one of the finder.
function Destination:GetChosen()
    return saved.chosen or nil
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
    Apply(current, self.name)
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
        saved.chosen = not saved.isOfGroup and saved.chosen
        saved.isOfGroup = false
        saved.listed = isListed and saved.listed
        Update()
    end
end

function Destination:OnInitialize()
    -- Earlier versions could only choose for a group.
    saved = ns.Database:Section("destination", { listed = false, chosen = false, isOfGroup = true })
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

ns:RegisterMessage(ns.MESSAGES.SAMPLED, function() -- Estimate loads later, so it already goes to the new place
    if Destination.isToPlayer then
        FollowPlayer()
    end
end)
