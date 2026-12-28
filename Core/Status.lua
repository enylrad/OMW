--[[----------------------------------------------------------------------------
    OMW? - Status
    What each member of the group is doing. The first of these that is true:
      OFFLINE       disconnected
      DEAD          dead, or a ghost
      INSIDE        the game lost them beside the door of the dungeon
      MAYBE_INSIDE  the game never said where they are, although they are online
      FLYING        on a flight path
      AT_DOOR       waiting at the door of the dungeon
      NO_DATA       the game says neither the place nor the zone
    None of them is no state: they are somewhere outside, on foot or mounted.

    The game does not say who is inside a dungeon, so both of those are guesses.
    Once made, a guess holds until the game places that member outside again.

    Each state waits a little before it begins or ends, so that none blinks.
    While the player cannot be placed, everybody keeps the state they had.

    This runs all the time, so it creates no table and no closure.
------------------------------------------------------------------------------]]

local _, ns = ...

local Status = ns:NewModule("Status")

-- Seconds that something has to last before it is believed.
local OFFLINE_SECONDS = 5
local DEAD_SECONDS = 3
local ALIVE_SECONDS = 3
local FLYING_SECONDS = 10 -- more than one change of place can last, as when a warlock summons somebody
local LANDED_SECONDS = 6
local AT_DOOR_SECONDS = 6
local GONE_SECONDS = 10 -- more than most loading screens
local NEVER_PLACED_SECONDS = 20

-- Yards per second. The fastest mount goes at 14, and a flight at 30.
local FLYING_SPEED = 20
local LANDED_SPEED = 17
local SPEED_SECONDS = 4 -- the time a speed is measured over: here it matters more to be soon than to be exact

-- Yards.
local LEAVE_DOOR_MARGIN = 40 -- beyond the radius of the door, for who walks around while waiting
local ENTER_DOOR_DISTANCE = 150 -- from the door to the last place of who went in, seen every few seconds

local doors = {} -- see Status:SetDoors
local memories = {} -- { [member] = memory }, see NewMemory

--------------------------------------------------------------------------------
-- What is remembered of a member
--------------------------------------------------------------------------------

--- What is believed of a member, and since when the opposite has been seen without a pause, or false.
local function NewMemory()
    return {
        state = false,
        inside = false, -- "INSIDE", "MAYBE_INSIDE" or false
        isOffline = false,
        isDead = false,
        isFlying = false,
        isAtDoor = false,
        isGone = false, -- the game does not say where they are
        isNeverPlaced = false,
        since = {
            isOffline = false,
            isDead = false,
            isFlying = false,
            isAtDoor = false,
            isGone = false,
            isNeverPlaced = false,
        },
    }
end

--- Changes what is believed only when the opposite has lasted for so many seconds.
local function Settle(memory, belief, isSeen, secondsToBegin, isOver, secondsToEnd)
    local isBelieved = memory[belief]
    local isOpposite, seconds = isSeen, secondsToBegin
    if isBelieved then
        isOpposite, seconds = isOver, secondsToEnd
    end
    local since = isOpposite and (memory.since[belief] or GetTime()) or false
    if since and GetTime() - since >= seconds then
        memory[belief], since = not isBelieved, false
    end
    memory.since[belief] = since
end

--- Starts to count again everything that had not lasted enough.
local function ForgetDoubts(memory)
    for belief in pairs(memory.since) do
        memory.since[belief] = false
    end
end

--------------------------------------------------------------------------------
-- Looking
--------------------------------------------------------------------------------

--- Yards from the last known place of a member to the edge of the nearest door, less than zero inside of its radius,
--- and to the nearest door whose place was measured in the game. Nil for what there is not.
local function GetDoorDistances(member)
    local north, west, continent = ns.Sampler:GetPosition(member)
    local toEdge, toMeasured
    for i = 1, north and #doors or 0 do
        local door = doors[i]
        if door.continent == continent then
            local distance = math.sqrt((north - door.north) ^ 2 + (west - door.west) ^ 2)
            toEdge = math.min(toEdge or math.huge, distance - door.radius)
            if door.isMeasured then
                toMeasured = math.min(toMeasured or math.huge, distance)
            end
        end
    end
    return toEdge, toMeasured
end

local function UpdateMovement(memory, member, toEdge)
    local speed = ns.Sampler:GetSpeed(member, SPEED_SECONDS)
    if ns.Client:IsOnTaxi(member.unit) then -- the game says it only of who is near
        memory.isFlying, memory.since.isFlying = true, false
    else
        local isFast, isSlow = speed and speed >= FLYING_SPEED, speed and speed < LANDED_SPEED
        Settle(memory, "isFlying", isFast, FLYING_SECONDS, isSlow, LANDED_SECONDS)
    end
    local isWaiting = toEdge and toEdge <= 0 and not (speed and speed >= LANDED_SPEED)
    Settle(memory, "isAtDoor", isWaiting, AT_DOOR_SECONDS, not toEdge or toEdge > LEAVE_DOOR_MARGIN, 0)
end

--- Guesses who is inside, from how the game stopped placing them.
local function UpdateInside(memory, member, isLost, hasZone, toMeasured)
    local isNeverPlaced = isLost and not hasZone and #doors > 0 and not ns.Sampler:GetPosition(member)
    Settle(memory, "isNeverPlaced", isNeverPlaced, NEVER_PLACED_SECONDS, not isNeverPlaced, 0)
    if not isLost then
        memory.inside = false
    elseif memory.isGone and not memory.inside then
        if toMeasured and toMeasured <= ENTER_DOOR_DISTANCE then
            memory.inside = "INSIDE"
        elseif memory.isNeverPlaced then
            memory.inside = "MAYBE_INSIDE"
        end
    end
end

local function ChooseState(memory, hasZone)
    return memory.isOffline and "OFFLINE"
        or memory.isDead and "DEAD"
        or memory.inside
        or memory.isFlying and "FLYING"
        or memory.isAtDoor and "AT_DOOR"
        or memory.isGone and not hasZone and "NO_DATA"
end

local function Update(member, memory)
    local isConnected = ns.Client:IsConnected(member.unit) ~= false
    if not isConnected and not memory.isOffline and not memory.since.isOffline then
        ForgetDoubts(memory)
    end
    Settle(memory, "isOffline", not isConnected, OFFLINE_SECONDS, isConnected, 0)

    local hasZone = ns.Client:GetZone(member.unit) ~= nil
    if isConnected then -- of who is offline, everything else stays as it was
        local isDead = ns.Client:IsDead(member.unit)
        Settle(memory, "isDead", isDead == true, DEAD_SECONDS, isDead == false, ALIVE_SECONDS)

        local isLost = ns.Sampler:GetLostTime(member) ~= nil
        local toEdge, toMeasured = GetDoorDistances(member)
        Settle(memory, "isGone", isLost, GONE_SECONDS, not isLost, 0)
        if memory.isGone then
            memory.isFlying, memory.isAtDoor = false, false
        elseif not isLost then
            UpdateMovement(memory, member, toEdge)
        end
        UpdateInside(memory, member, isLost, hasZone, toMeasured)
    end

    local state, previous = ChooseState(memory, hasZone), memory.state
    if state ~= previous then
        memory.state = state
        ns.Trace:WriteMember(state or "NO_STATE", member)
        ns:SendMessage(ns.MESSAGES.STATUS_CHANGED, member, state or nil, previous or nil)
    end
end

--------------------------------------------------------------------------------
-- What the others ask
--------------------------------------------------------------------------------

--- What a member is doing: one of the states above, or nil for none of them.
--- @return string|nil
function Status:Get(member)
    return memories[member] and memories[member].state or nil
end

--- How many of the group are in a state.
--- @param state string
--- @return number
function Status:Count(state)
    local count = 0
    for _, memory in pairs(memories) do
        if memory.state == state then
            count = count + 1
        end
    end
    return count
end

--- Says which doors the group goes to. Who was at another one, or inside, is looked at again.
--- @param newDoors table[] { north, west, continent, radius, isMeasured }, in yards. isMeasured is true when somebody
---   stood there: the place that comes with the game can be off, and is not enough to guess who went in
--- @param destination string|nil the name of the dungeon, in the language of the game
function Status:SetDoors(newDoors, destination)
    doors, self.destination = newDoors, destination
    for _, memory in pairs(memories) do
        memory.isAtDoor, memory.isNeverPlaced, memory.inside = false, false, false
        memory.since.isAtDoor, memory.since.isNeverPlaced = false, false
    end
end

ns:RegisterMessage(ns.MESSAGES.MEMBER_JOINED, function(_, member)
    memories[member] = NewMemory()
end)

ns:RegisterMessage(ns.MESSAGES.MEMBER_LEFT, function(_, member)
    memories[member] = nil
end)

ns:RegisterMessage(ns.MESSAGES.SAMPLED, function()
    for member, memory in pairs(memories) do
        if ns.Sampler.isBlind then
            ForgetDoubts(memory)
        else
            Update(member, memory)
        end
    end
end)
