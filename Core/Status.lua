--[[----------------------------------------------------------------------------
    OMW? - Status
    What each member of the group is doing. The first of these that is true:
      OFFLINE       disconnected
      DEAD          dead, or a ghost
      INSIDE        the game lost them beside the door of the dungeon
      MAYBE_INSIDE  the game never said where they are, although they are online
      TELEPORTING   using the hearthstone or a teleport, see Teleport
      FLYING        on a flight path
      ON_BOAT, ON_ZEPPELIN  carried away from where one stops. Who was waiting there
                    is believed sooner than who only passed by
      AT_DOOR       waiting at the door of the dungeon
      AT_STONE      waiting at its stone, which can be hundreds of yards from it
      NO_DATA       the game says neither the place nor the zone
      AT_DOCK, AT_ZEPPELIN, AT_FLIGHT_MASTER  stopped where a boat, a zeppelin or a
                    flight leaves. See Status:IsOverdue
      STOPPED       in the same place for a while, anywhere else
      ON_THE_WAY    moving, and closer to the door or to what takes them there
      ELSEWHERE     moving for some minutes, and no closer
      MOVING        moving, and it is too soon to tell which of both
    None of them is no state: it is too soon to tell.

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
local TAKE_OFF_SECONDS = 15 -- who says that they fly is believed until their speed can tell it, seen every few seconds
local AT_DOOR_SECONDS = 6
local GONE_SECONDS = 10 -- more than most loading screens
local NEVER_PLACED_SECONDS = 20
local STOPPED_SECONDS = 20 -- three or four changes of place of somebody far. With 45 it seemed not to notice
local BOARD_SECONDS = 60 -- from the dock until a boat is fast enough to be noticed, seen every few seconds
local STAY_SECONDS = 8 -- longer than one change of place of somebody far lasts, with the time between two looks
local TAKE_FLIGHT_SECONDS = 180 -- to choose a flight. Whoever is there for longer is doing something else
local LATE_SECONDS = 60 -- beyond the longest wait for a boat
local SAIL_SECONDS = 25 -- from the place where it waits until a boat is told by its speed: 19 the time it was seen
local SAILING_SECONDS = 3 -- there is no time to be sure: the loading screen can come 29 seconds after it leaves

local SECONDS_PER_MINUTE = 60

-- Yards per second. The fastest mount goes at 14, and a flight at 30.
local FLYING_SPEED = 20
local LANDED_SPEED = 17
local SAILING_SPEED = 12 -- of who leaves a dock where they waited: more than a common mount. Only the fast one, at 14
local DOCKING_SPEED = 10 -- a boat that has just left is slow, but not as much as who has got off
local SPEED_SECONDS = 4 -- the time a speed is measured over: here it matters more to be soon than to be exact

-- Yards.
local STONE_RADIUS = 40 -- around the stone of a dungeon, as around a door
local LEAVE_DOOR_MARGIN = 40 -- beyond the radius of the door, for who walks around while waiting
local ENTER_DOOR_DISTANCE = 150 -- from the door to the last place of who went in, seen every few seconds
local STEP_DISTANCE = 15 -- less than this is the same place
local SET_OFF_DISTANCE = 25 -- and for who has stopped, who may wander around

-- Which way somebody goes is told from the part of their path that takes them closer. No road is straight, so half of
-- it is enough. It is easier to believe that they come than that they do not.
local COMING_SHARE = 0.5
local COMING_SECONDS, COMING_DISTANCE = 60, 100 -- the path that is looked at, and the shortest one that says anything
local RETURN_SECONDS = 120 -- the same for who was going elsewhere: going around in circles is not coming
local ELSEWHERE_SHARE = 0.2
local ELSEWHERE_SECONDS, ELSEWHERE_DISTANCE = 180, 150

-- The stops that carry who waits there away slowly at first.
local SETS_SAIL = { BOAT = true, ZEPPELIN = true }

-- What each stop of World is for who waits there, and for who left from it.
local WAITING_STATES = { BOAT = "AT_DOCK", ZEPPELIN = "AT_ZEPPELIN", FLIGHT = "AT_FLIGHT_MASTER" }
local RIDING_STATES = { BOAT = "ON_BOAT", ZEPPELIN = "ON_ZEPPELIN", FLIGHT = "FLYING" }

local doors = {} -- see Status:SetDoors
local stone -- the same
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
        isAtDoor = false, -- or at the stone
        isAtStone = false, -- of the two, the stone is the nearest one
        isOnTaxi = false, -- the game says that they fly, and it is not a guess
        isToldToFly = false, -- they said it, see Share
        toldToFlyAt = false,
        isGone = false, -- the game does not say where they are
        isNeverPlaced = false,
        isStopped = false,
        isMoving = false,
        north = false, -- the place where they were when they last moved
        west = false,
        stillSince = false, -- when they got there, or false if it is to be looked at again
        stoppedMinutes = false,
        heading = false, -- "ON_THE_WAY", "ELSEWHERE" or false. A pause does not change it
        headingSince = false, -- since when their path tells where they go
        elsewhereSince = false,
        jumpedAt = false,
        stop = false, -- the last one where they were on the ground: see World:FindStop
        stopSeenAt = false,
        waitingFor = false, -- the stop where they are waiting
        waitingSince = false,
        waitedAt = false, -- the last time that they were there
        isSettingSail = false, -- they were waiting for a boat or a zeppelin, and are not at its stop any more
        isSailingSlowly = false, -- it was told that they are aboard before it was as fast as a flight
        isOverdue = false, -- they have been there for longer than it can take to leave
        vehicle = false, -- the stop where they left from
        place = false, -- the one of World where they were seen last, before they were carried anywhere
        placeSeenAt = false,
        nearPlace = false, -- the one that is near now, where they may only be passing
        nearSince = false,
        from = false, -- the one where they left from, or false if nobody saw it
        leftAt = false,
        wasUnseen = false, -- the player could not see anybody for a while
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

--- Yards from the last known place of a member to the edge of the nearest door, or of the stone, less than zero inside
--- of its radius, and to the nearest door whose place was measured in the game. Nil for what there is not. The last one
--- says if the nearest one is the stone.
local function GetDoorDistances(member)
    local north, west, continent = ns.Sampler:GetPosition(member)
    local toEdge, toMeasured, toStone
    if north and stone and stone.continent == continent then
        toStone = math.sqrt((north - stone.north) ^ 2 + (west - stone.west) ^ 2) - STONE_RADIUS
        toEdge = toStone
    end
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
    return toEdge, toMeasured, toStone ~= nil and toStone <= toEdge
end

--- Tells who is carried from how fast they go. Who was waiting for a boat or a zeppelin needs less to be believed: it
--- leaves slowly, and what comes next is a loading screen.
local function UpdateCarried(memory, member, speed)
    if memory.isSettingSail and (ns.Sampler:GetJumpTime(member) or false) ~= memory.jumpedAt then
        memory.isFlying, memory.isSailingSlowly, memory.since.isFlying = true, true, false
        return
    end
    local isFastest = speed and speed >= FLYING_SPEED
    local isFast = isFastest or memory.isSettingSail and speed and speed >= SAILING_SPEED
    local isSlow = speed and speed < (memory.isSailingSlowly and DOCKING_SPEED or LANDED_SPEED)
    local wasFlying = memory.isFlying
    Settle(
        memory,
        "isFlying",
        isFast,
        memory.isSettingSail and SAILING_SECONDS or FLYING_SECONDS,
        isSlow,
        LANDED_SECONDS
    )
    memory.isSailingSlowly = memory.isFlying and not isFastest and (memory.isSailingSlowly or not wasFlying)
end

--- Notes from which stop somebody leaves. It is kept through a loading screen, as in a boat between two continents.
local function UpdateVehicle(memory, wasFlying)
    local now = GetTime()
    if memory.isFlying and not wasFlying then
        if memory.stop and now - memory.stopSeenAt <= BOARD_SECONDS then
            memory.vehicle = memory.stop
        end
        if memory.place and now - memory.placeSeenAt <= BOARD_SECONDS then
            memory.from, memory.leftAt = memory.place, memory.placeSeenAt
        end
    elseif wasFlying and not memory.isFlying then
        memory.vehicle, memory.from, memory.leftAt = false, false, false
        memory.isMoving = false -- until they take a step on the ground
    end
end

--- Returns whether a member has just said that they took off.
local function HasJustLeft(memory, member)
    local isTold = ns.Share:GetFlight(member) ~= nil
    if isTold and not memory.isToldToFly then
        memory.toldToFlyAt = GetTime()
    end
    memory.isToldToFly = isTold
    return isTold and GetTime() - memory.toldToFlyAt <= TAKE_OFF_SECONDS
end

local function UpdateMovement(memory, member, toEdge)
    local speed, wasFlying = ns.Sampler:GetSpeed(member, SPEED_SECONDS), memory.isFlying
    local wasOnTaxi = memory.isOnTaxi
    memory.isOnTaxi = ns.Client:IsOnTaxi(member.unit) == true
    if HasJustLeft(memory, member) or memory.isOnTaxi then -- the game says it only of who is near
        memory.isFlying, memory.since.isFlying, memory.stop = true, false, "FLIGHT"
        memory.stopSeenAt = GetTime()
    elseif wasOnTaxi and member.isPlayer then -- anybody else may have only gone away
        memory.isFlying = false
    else
        UpdateCarried(memory, member, speed)
    end
    UpdateVehicle(memory, wasFlying)
    local isWaiting = toEdge and toEdge <= 0 and not (speed and speed >= LANDED_SPEED)
    Settle(memory, "isAtDoor", isWaiting, AT_DOOR_SECONDS, not toEdge or toEdge > LEAVE_DOOR_MARGIN, 0)
end

--- Forgets where somebody was, so that whether they move is told only from what is seen from now on.
local function ForgetSteps(memory)
    memory.stillSince, memory.isStopped, memory.isMoving, memory.stoppedMinutes = false, false, false, false
    memory.waitingFor, memory.isOverdue, memory.isSettingSail = false, false, false
    memory.heading, memory.headingSince, memory.elsewhereSince = false, false, false
end

--- Returns whether somebody is at a place, and not only passing over it. A flight goes over docks and other flight
--- masters, and its first seconds can look like walking. So who was at another place a moment ago has to stay at this.
local function IsStaying(memory, member, place, now)
    if place ~= memory.nearPlace then
        memory.nearPlace, memory.nearSince = place, now
    end
    local speed = ns.Sampler:GetSpeed(member, SPEED_SECONDS)
    if speed and speed >= LANDED_SPEED then
        return false
    end
    local wasElsewhere = memory.place and memory.place ~= place and now - memory.placeSeenAt <= BOARD_SECONDS
    return not wasElsewhere or now - memory.nearSince >= STAY_SECONDS
end

--- Notes who waits at a stop, and whether they have been there for too long. It begins when they stop, and walking
--- around the dock, or going aboard, does not end it.
local function UpdateWait(memory, stop, wait, now)
    if stop and (memory.isStopped or memory.waitingFor == stop) then
        if memory.waitingFor ~= stop then
            memory.waitingFor, memory.waitingSince = stop, memory.stillSince
        end
        local patience = stop == "FLIGHT" and TAKE_FLIGHT_SECONDS or (wait or 0) + LATE_SECONDS
        memory.waitedAt, memory.isOverdue = now, now - memory.waitingSince > patience
    elseif not SETS_SAIL[memory.waitingFor] or now - memory.waitedAt > SAIL_SECONDS then
        memory.waitingFor, memory.isOverdue = false, false
    end
    memory.isSettingSail = not stop and SETS_SAIL[memory.waitingFor] == true
end

--- Notes the stop where somebody is.
local function UpdateStop(memory, member, now)
    local north, west = ns.Sampler:GetPosition(member)
    local land = ns.World:GetLand(ns.Sampler:GetZone(member), north, west)
    local faction = ns.Client:GetFaction(member.unit) or ns.Client:GetFaction("player")
    local stop, wait, place = ns.World:FindStop(land, north, west, faction)
    if IsStaying(memory, member, place or false, now) and stop then
        memory.stop, memory.stopSeenAt = stop, now
        if not memory.isFlying then
            memory.place, memory.placeSeenAt = place, now
        end
    end
    UpdateWait(memory, stop, wait, now)
end

--- Tells who has stopped from who moves. A short pause does not end a movement, and appearing somewhere else, as with a
--- hearthstone, is not one.
local function UpdateSteps(memory, member)
    local now, north, west = GetTime(), ns.Sampler:GetPosition(member)
    local jumpedAt = ns.Sampler:GetJumpTime(member) or false
    local steps = memory.stillSince and math.sqrt((north - memory.north) ^ 2 + (west - memory.west) ^ 2) or 0
    if jumpedAt ~= memory.jumpedAt or memory.wasUnseen and steps > STEP_DISTANCE then
        ForgetSteps(memory)
    end
    memory.jumpedAt, memory.wasUnseen = jumpedAt, false

    if not memory.stillSince then
        memory.north, memory.west, memory.stillSince = north, west, now
    elseif steps > (memory.isStopped and SET_OFF_DISTANCE or STEP_DISTANCE) then
        memory.north, memory.west, memory.stillSince = north, west, now
        memory.isStopped, memory.isMoving = false, true
    elseif now - memory.stillSince >= STOPPED_SECONDS then
        memory.isStopped, memory.isMoving = true, false
    end
    UpdateStop(memory, member, now)
    local since = memory.waitingFor and memory.waitingSince or memory.isStopped and memory.stillSince
    memory.stoppedMinutes = since and math.floor((now - since) / SECONDS_PER_MINUTE)
end

--- The part of the path of a member since a moment that took them closer to the door, from 1 for all of it to less than
--- zero. Nil if the path is too short, or if nobody knows the way.
local function GetShare(member, since, shortest)
    local yards, north, west = ns.Sampler:GetPath(member, since)
    if not yards or yards < shortest then
        return nil
    end
    local approach = ns.Estimate:GetApproach(member, north, west, ns.Sampler:GetPosition(member))
    return approach and approach / yards
end

--- Tells who comes from who goes somewhere else. What they did before they stopped, or on a flight, says nothing.
local function UpdateHeading(memory, member)
    local now = GetTime()
    if memory.isStopped or memory.isFlying or not memory.headingSince then
        memory.headingSince = now
        return
    end
    local seconds = memory.heading == "ELSEWHERE" and RETURN_SECONDS or COMING_SECONDS
    local share = GetShare(member, math.max(now - seconds, memory.headingSince), COMING_DISTANCE)
    if share and share >= COMING_SHARE then
        memory.heading, memory.elsewhereSince = "ON_THE_WAY", false
        return
    end
    local start = now - ELSEWHERE_SECONDS
    share = start >= memory.headingSince and GetShare(member, start, ELSEWHERE_DISTANCE)
    if share and share < ELSEWHERE_SHARE then
        memory.heading, memory.elsewhereSince = "ELSEWHERE", memory.elsewhereSince or start
    end
end

--- Guesses who is inside, from how the game stopped placing them.
local function UpdateInside(memory, member, isLost, hasZone, toMeasured)
    local hasInside = doors[1] and not doors[1].isTown
    local isNeverPlaced = isLost and not hasZone and hasInside and not ns.Sampler:GetPosition(member)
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

local function ChooseState(member, memory, hasZone)
    return memory.isOffline and "OFFLINE"
        or memory.isDead and "DEAD"
        or memory.inside
        or ns.Teleport:Get(member) and "TELEPORTING"
        or memory.isFlying and RIDING_STATES[memory.vehicle or "FLIGHT"]
        or memory.isAtDoor and (memory.isAtStone and "AT_STONE" or "AT_DOOR")
        or memory.isGone and not hasZone and "NO_DATA"
        or memory.waitingFor and WAITING_STATES[memory.waitingFor]
        or memory.isStopped and "STOPPED"
        or memory.isMoving and (memory.heading or "MOVING")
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
        local toEdge, toMeasured, isNearStone = GetDoorDistances(member)
        memory.isAtStone = isNearStone
        Settle(memory, "isGone", isLost, GONE_SECONDS, not isLost, 0)
        if memory.isGone then
            memory.isFlying, memory.isAtDoor = false, false
            ForgetSteps(memory)
        elseif not isLost and ns.Sampler:GetPosition(member) then -- not before the first look at them
            UpdateMovement(memory, member, toEdge)
            UpdateSteps(memory, member)
            UpdateHeading(memory, member)
        end
        UpdateInside(memory, member, isLost, hasZone, toMeasured)
    elseif memory.isOffline then
        ForgetSteps(memory)
    end

    local state, previous = ChooseState(member, memory, hasZone), memory.state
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

--- Where a member who is carried left from, and how long ago. Nil if nobody saw it.
--- @return number|nil place of World
--- @return number|nil seconds
function Status:GetRide(member)
    local memory = memories[member]
    if memory and memory.from then
        return memory.from, GetTime() - memory.leftAt
    end
end

--- For how many whole minutes a member has not moved, or has been waiting at a dock or a flight master. Nil unless they
--- are.
--- @return number|nil
function Status:GetStoppedMinutes(member)
    return memories[member] and memories[member].stoppedMinutes or nil
end

--- Returns whether a member is still where a boat, a zeppelin or a flight leaves when they had to be gone.
--- @return boolean
function Status:IsOverdue(member)
    return memories[member] ~= nil and memories[member].isOverdue
end

--- For how many whole minutes a member has been going somewhere else. Nil unless they are.
--- @return number|nil
function Status:GetElsewhereMinutes(member)
    local since = memories[member] and memories[member].elsewhereSince
    return since and math.floor((GetTime() - since) / SECONDS_PER_MINUTE) or nil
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

--- Says which doors the group goes to. Who was at another one, or inside, is looked at again. Who has been standing at
--- the new one for a while does not have to wait there again.
--- @param newDoors table[] { north, west, continent, radius, isMeasured, isTown }, in yards. isMeasured is true when
---   somebody stood there: the place that comes with the game can be off, and is not enough to guess who went in.
---   isTown is true when there is nothing to go into
--- @param newStone table|nil { north, west, continent }, the stone where the group may wait instead. It can be hundreds
---   of yards from the door
function Status:SetDoors(newDoors, newStone)
    doors, stone = newDoors, newStone
    for member, memory in pairs(memories) do
        local toEdge, _, isNearStone = GetDoorDistances(member)
        memory.isAtStone = isNearStone
        local isWaiting = memory.stillSince and GetTime() - memory.stillSince >= AT_DOOR_SECONDS
        memory.isAtDoor = toEdge ~= nil and toEdge <= 0 and isWaiting
        memory.isNeverPlaced, memory.inside = false, false
        memory.since.isAtDoor, memory.since.isNeverPlaced = false, false
        memory.heading, memory.headingSince, memory.elsewhereSince = false, false, false
    end
end

ns:RegisterMessage(ns.MESSAGES.MEMBER_JOINED, function(_, member)
    memories[member] = NewMemory()
end)

ns:RegisterMessage(ns.MESSAGES.MEMBER_LEFT, function(_, member)
    memories[member] = nil
end)

local function UpdateIfSeen(member, memory)
    if ns.Sampler.isBlind then
        ForgetDoubts(memory)
        memory.wasUnseen = true
    else
        Update(member, memory)
    end
end

local function UpdateAll()
    for member, memory in pairs(memories) do
        UpdateIfSeen(member, memory)
    end
end

ns:RegisterMessage(ns.MESSAGES.SAMPLED, UpdateAll)
ns:RegisterMessage(ns.MESSAGES.DESTINATION_CHANGED, UpdateAll)

-- Whoever begins something sees it at once in the game, so waiting to look again would be to tell it late.
local function LookNow(_, member)
    if memories[member] then
        UpdateIfSeen(member, memories[member])
    end
end

ns:RegisterMessage(ns.MESSAGES.FLIGHT_CHANGED, LookNow)
ns:RegisterMessage(ns.MESSAGES.TELEPORT_CHANGED, LookNow)
