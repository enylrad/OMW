--[[----------------------------------------------------------------------------
    OMW? - Guide
    How the player gets to the dungeon of the group: the steps of the shortest way,
    in which one they are, and where it is.

    The way is the one that World finds for a usual day, see Estimate:GetOwnRoutes.
    It is looked at each time that the Sampler does, and only its beginning can
    change: what is ahead is always the same from the same place. So a new way that
    is the end of the one that is told is the same way with some steps done.

    The way that is told does not change for another one that is as good, nor until
    the other one is seen some times in a row: somebody who walks between two passes
    would be sent to one and to the other. What the player does is followed at once.

    Nothing here is about the others: they have their time.
------------------------------------------------------------------------------]]

local _, ns = ...

local Guide = ns:NewModule("Guide")

local KEPT_SECONDS = 30 -- another place to begin by has to save more than this
local SAMPLES_TO_CHANGE = 3 -- times in a row that another way is seen before it is told

-- Near a door that is only known roughly, a direction would be made up. The rough ones are some hundreds of yards off.
local ROUGH_DISTANCE = 200

local VEHICLES = { ON_BOAT = "BOAT", ON_ZEPPELIN = "ZEPPELIN" }

local steps = nil -- the way that is told, see World:AddSteps, or nil without any
local current = 1 -- the step where the player is. One more than there are at the door
local left = nil -- seconds until the current one is over, or nil if nobody knows
local toldAt = 0 -- when it was told

--- The last way that was found, and where it begins. It is only made again when one of these is another one.
local found = {
    routes = nil,
    start = nil, -- a place, a door, or a teleport of Teleport.LEARNED
    land = nil,
    vehicle = nil, -- what carries the player to the start, or nil on foot
    steps = nil,
}
local timesSeen = 0 -- in a row, while the one that was found is not the one that is told

--------------------------------------------------------------------------------
-- Looking for the way
--------------------------------------------------------------------------------

--- The best way with a teleport that the player has learned, if it is better than so many seconds.
--- @return number|nil seconds
--- @return table|nil teleport
local function FindTeleport(routes, best)
    local soonest, start = best or math.huge, nil
    for _, teleport in ipairs(ns.Teleport.LEARNED) do
        if ns.Client:KnowsSpell(teleport.spell) then
            local seconds = ns.World:GetSeconds(routes, teleport.land, teleport.north, teleport.west)
            if seconds and seconds + ns.Teleport.USE_SECONDS < soonest then
                soonest, start = seconds + ns.Teleport.USE_SECONDS, teleport
            end
        end
    end
    return start and soonest, start
end

--- Where the way begins from a point, and the seconds that all of it takes. The place of before stays while it is as
--- good.
local function FindStart(routes, land, north, west)
    local seconds, start = ns.World:GetSeconds(routes, land, north, west)
    local saved, teleport = FindTeleport(routes, seconds)
    if teleport and (not seconds or seconds - saved > KEPT_SECONDS) then
        return saved, teleport
    end
    if start and routes == found.routes and type(found.start) == "number" and not found.vehicle then
        local kept = ns.World:GetSecondsBy(routes, found.start, land, north, west)
        if kept and kept - seconds <= KEPT_SECONDS then
            return kept, found.start
        end
    end
    return seconds, start
end

--- What carries the player, the place where it does and the seconds until then. Only the first one if nobody knows
--- where to, and nothing on the ground.
--- @return string|nil vehicle
--- @return number|nil place
--- @return number|nil seconds
local function FindRide(member)
    if ns.Client:IsOnTaxi("player") then
        local to, from, _, startedAt = ns.Flight:Get(member)
        local seconds = ns.World:GetFlightSeconds(from, to, ns.Flight:GetMasters(member))
        return "FLIGHT",
            to and ns.World:FindFlightMaster(to),
            seconds and math.max(0, seconds - (GetTime() - startedAt))
    end
    local vehicle = VEHICLES[ns.Status:Get(member)]
    if vehicle then
        local from, elapsed = ns.Status:GetRide(member)
        local routes = from and ns.Estimate:GetOwnRoutes(member, nil, false)
        local to, seconds
        if routes then
            to, seconds = ns.World:GetRide(routes, from)
        end
        return vehicle, to, seconds and math.max(0, seconds - elapsed)
    end
end

--- Looks for the way from where the player is.
--- @return table|nil routes nil if there is none
--- @return number|table|nil start see found
--- @return number|nil land
--- @return string|nil vehicle
--- @return number|nil seconds that the whole way takes, or the ride of who is carried
local function Find(member, isHopeful)
    local vehicle, place, ride = FindRide(member)
    if vehicle then
        local routes = place and ns.Estimate:GetOwnRoutes(member, nil, isHopeful)
        if routes and routes.seconds[place] then
            return routes, place, nil, vehicle, ride
        end
        return nil
    end
    local north, west = ns.Sampler:GetPosition(member)
    local zone = ns.Sampler:GetZone(member)
    if not north or not zone then
        return nil
    end
    local land = ns.World:GetLand(zone, north, west)
    local routes = ns.Estimate:GetOwnRoutes(member, land, isHopeful)
    if routes then
        local seconds, start = FindStart(routes, land, north, west)
        if start then
            return routes, start, land, nil, seconds
        end
    end
end

--- Makes the list with the steps of the way that was found.
--- @param seconds number|nil see Find
local function MakeSteps(seconds)
    local routes, start, land, made = found.routes, found.start, found.land, {}
    if found.vehicle then
        local arrival, _, _, point = ns.World:GetPlace(start)
        made[1] = { kind = found.vehicle, point = point, land = arrival, seconds = seconds }
        land, seconds = nil, nil
    elseif type(start) == "table" and start.spell then
        made[1] = { kind = "TELEPORT", point = start, land = start.land, seconds = ns.Teleport.USE_SECONDS }
        land = start.land
        seconds, start = ns.World:GetSeconds(routes, land, start.north, start.west)
    end
    ns.World:AddSteps(made, routes, start, seconds, land)
    return made
end

--------------------------------------------------------------------------------
-- Telling it
--------------------------------------------------------------------------------

--- Where a way begins in the one that is told, or nil if it is not the end of it.
local function FindInTold(made)
    local done = steps and #steps - #made or -1
    if done < 0 then
        return nil
    end
    for i = 1, #made do
        local step, told = made[i], steps[done + i]
        if step.kind ~= told.kind or step.stop ~= told.stop or step.point ~= told.point then
            return nil
        end
    end
    return done + 1
end

--- Yards from the player to where a step ends.
local function GetYards(step, north, west)
    return math.sqrt((north - step.point.north) ^ 2 + (west - step.point.west) ^ 2)
end

--- Forgets the way.
local function Forget()
    steps, current, left, timesSeen = nil, 1, nil, 0
    found.routes, found.start, found.land, found.vehicle, found.steps = nil, nil, nil, nil, nil
end

--- Returns whether a change can be told now. What only goes back or somewhere else has to be seen some times.
local function CanTell(member)
    timesSeen = timesSeen + 1
    local hasJumped = (ns.Sampler:GetJumpTime(member) or 0) > toldAt
    return not steps or hasJumped or timesSeen >= SAMPLES_TO_CHANGE
end

--- Tells the way that was found, and the step of it where the player is.
--- @param seconds number|nil see Find
local function Tell(member, seconds)
    local made = found.steps
    local first = FindInTold(made)
    local step, now = made[1], first or 1
    local rest = 0 -- seconds of the steps after the first one
    for i = 2, #made do
        rest = rest + made[i].seconds
    end
    local ahead = found.vehicle and seconds or seconds and math.max(0, seconds - rest)
    if step.kind == "WALK" then
        local north, west = ns.Sampler:GetPosition(member)
        if GetYards(step, north, west) <= step.radius then
            now, ahead = now + 1, made[2] and made[2].seconds or 0
        end
    end
    if (not first or now < current) and not CanTell(member) then
        return
    end
    if not first then
        steps = made
    end
    current, left, toldAt, timesSeen = now, ahead, GetTime(), 0
end

--- The player, if they are to be guided: they go to a known door, and are alive.
local function GetPlayer()
    local member = ns.Roster.members[1]
    if member and not ns.Destination.isToPlayer and ns.Status:Get(member) ~= "DEAD" then
        return member
    end
end

local function Update()
    if ns.Sampler.isBlind then
        return
    end
    local member = GetPlayer()
    if not member then
        Forget()
        return
    end
    local routes, start, land, vehicle, seconds = Find(member, false)
    if not routes then
        routes, start, land, vehicle, seconds = Find(member, true)
    end
    if not routes then
        if CanTell(member) then
            Forget()
        end
        return
    end
    if routes ~= found.routes or start ~= found.start or land ~= found.land or vehicle ~= found.vehicle then
        found.routes, found.start, found.land, found.vehicle = routes, start, land, vehicle
        found.steps = MakeSteps(seconds)
    end
    Tell(member, seconds)
end

--------------------------------------------------------------------------------
-- What the others ask
--------------------------------------------------------------------------------

--- The way of the player to the dungeon of the group. Nil if there is none that the addon knows of, there is no
--- dungeon, or the game does not say where they are, as inside of one.
--- @return table[]|nil steps see World:AddSteps. There is one more kind, "TELEPORT", whose point is the one of
---   Teleport.LEARNED. The seconds are the ones of when it was told, or nil for a ride that nobody timed
--- @return number|nil current the step where they are. One more than there are when they are at the door
--- @return number|nil left seconds until that one is over, or nil if nobody knows
function Guide:GetWay()
    local isFollowed = #ns.Roster.members > 0 -- the steps are still there until the next look when they go nowhere
    if steps and isFollowed and not ns.Sampler.isBlind then
        return steps, current, left
    end
end

--- Where the current step is from where the player is now. It creates no table, so it can be asked on every frame.
--- @return number|nil bearing radians from the north to the left, as GetPlayerFacing. Nil if it is not a walk, or if
---   the door is close and nobody knows well where
--- @return number|nil yards in a straight line. Nil if it is not a walk
function Guide:GetDirection()
    local step = steps and steps[current]
    local north, west = ns.Client:GetPosition("player")
    if not step or step.kind ~= "WALK" or not north then
        return nil
    end
    local yards = GetYards(step, north, west)
    if step.radius == 0 and yards <= ROUGH_DISTANCE then
        return nil, yards
    end
    return math.atan2(step.point.west - west, step.point.north - north), yards
end

-- Status and Estimate load before, so they have already looked.
ns:RegisterMessage(ns.MESSAGES.SAMPLED, Update)
ns:RegisterMessage(ns.MESSAGES.DESTINATION_CHANGED, function()
    Forget()
    Update()
end)
