--[[----------------------------------------------------------------------------
    OMW? - Entrances
    The doors of the dungeons, learned as the player walks through them.

    The data of the addon has the doors that the client of the game tells, which
    can be a bit off. Of the dungeons that are new in Forever, it has some rough
    ones, which only say how far they are. The last place of the player before the
    loading screen of a dungeon is better: it is where the door is. So the player
    only has to play.

    Layout of the saved section, which has only places of the player:
      entrances = { [map of the dungeon] = { { north, west, continent, zone }, ... } }

    The game tells which dungeon it is, but not which of its wings. So the doors
    of all the wings of a dungeon are together, and count for any of them.
------------------------------------------------------------------------------]]

local _, ns = ...

local Entrances = ns:NewModule("Entrances")

local LOOK_SECONDS = 1

-- Who is summoned into a dungeon stands still, and is not at its door. Who walks in was moving a moment before.
local WALK_SECONDS = 3

local JUMP_DISTANCE = 100 -- yards. Farther than this between two looks, nobody has walked
local SAME_DOOR_DISTANCE = 60 -- yards. Two doors of the same dungeon are farther from each other
local DATA_DOOR_DISTANCE = 150 -- what the client tells of a door that was learned is not farther from it
local RADIUS = 40 -- around a door, for who waits beside it
local MAX_DOORS = 4 -- of each dungeon: as many as the one that has the most

local saved -- see the layout above
local seen = {} -- the last place of the player outside, and when they last moved
local left = nil -- the same when the loading screen began, if they were walking

local function GetDistance(one, other)
    if one.continent ~= other.continent then
        return math.huge
    end
    return math.sqrt((one.north - other.north) ^ 2 + (one.west - other.west) ^ 2)
end

--------------------------------------------------------------------------------
-- Learning
--------------------------------------------------------------------------------

--- Returns whether the player cannot have walked to a point from where they were seen last.
local function IsJump(north, west, continent)
    if not seen.north then
        return false
    end
    local distance = math.sqrt((north - seen.north) ^ 2 + (west - seen.west) ^ 2)
    return continent ~= seen.continent or distance > JUMP_DISTANCE
end

--- Notes where the player is. It runs all the time, so it creates no table.
--- @param isLeaving boolean when a loading screen begins. The game was seen to answer then with where the player had
---   landed some minutes before, in another continent
local function Look(isLeaving)
    local north, west, continent = ns.Client:GetPosition("player")
    local isJump = north and IsJump(north, west, continent)
    if not north or isJump and isLeaving then
        return
    end
    if north ~= seen.north or west ~= seen.west then
        seen.north, seen.west, seen.movedAt = north, west, not isJump and GetTime() or nil
    end
    local zone = ns.World:KeepZone(seen.zone, ns.Client:GetZone("player"), north, west, continent)
    seen.continent, seen.zone = continent, zone or seen.zone
end

--- Keeps a door of a dungeon. One that was known is only put in its place, and the oldest one goes when there are many.
--- @return boolean isNew
local function Keep(map, door)
    local doors = saved[map] or {}
    saved[map] = doors
    for i = 1, #doors do
        if GetDistance(doors[i], door) <= SAME_DOOR_DISTANCE then
            doors[i] = door
            return false
        end
    end
    doors[#doors + 1] = door
    if #doors > MAX_DOORS then
        table.remove(doors, 1)
    end
    return true
end

ns:RegisterEvent("PLAYER_LEAVING_WORLD", function()
    Look(true)
    local isWalking = seen.movedAt and seen.zone and GetTime() - seen.movedAt <= WALK_SECONDS
    left = isWalking and { north = seen.north, west = seen.west, continent = seen.continent, zone = seen.zone } or nil
end)

ns:RegisterEvent("PLAYER_ENTERING_WORLD", function()
    local map = ns.Client:GetDungeon()
    if map and left and Keep(map, left) then
        ns.Trace:Write("LEARNED", "player", map)
        ns.Destination:Refresh()
    end
    if map then
        ns.Trace:Write("ENTERED", "player", map, ns.Destination:IsReached())
    end
    left, seen.movedAt = nil, nil
end)

function Entrances:OnInitialize()
    saved = ns.Database:Section("entrances", {})
end

function Entrances:OnLogin()
    C_Timer.NewTicker(LOOK_SECONDS, function()
        Look(false)
    end)
end

--------------------------------------------------------------------------------
-- What the others ask
--------------------------------------------------------------------------------

--- The one of some doors that is the same as another one, seen by somebody else.
local function FindNear(doors, door)
    for _, other in ipairs(doors) do
        if GetDistance(other, door) <= DATA_DOOR_DISTANCE then
            return other
        end
    end
end

--- The doors of a dungeon: the learned ones, and the ones of the data that are none of them. Nil if none is known.
--- @param activity number the one of the group finder
--- @param map number|nil the one of the dungeon
--- @return table[]|nil see World:GetDoors
function Entrances:GetDoors(activity, map)
    local known, learned = ns.World:GetDoors(activity), saved[map]
    if not learned then
        return known
    end
    local doors = {}
    for i, door in ipairs(learned) do
        local same = FindNear(known or {}, door)
        doors[i] = {
            north = door.north,
            west = door.west,
            continent = door.continent,
            land = ns.World:GetLand(door.zone, door.north, door.west),
            radius = math.max(RADIUS, same and same.radius or 0),
            isMeasured = true,
        }
    end
    for _, door in ipairs(known or {}) do
        if door.radius > 0 and not FindNear(learned, door) then
            doors[#doors + 1] = door
        end
    end
    return doors
end
