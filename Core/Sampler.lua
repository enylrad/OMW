--[[----------------------------------------------------------------------------
    OMW? - Sampler
    Where each member of the group has been, and how fast they go.

    It looks every SAMPLE_SECONDS while there is a group, and keeps a point only
    when somebody is in another place: the game tells of those who are far only
    now and then, and says nothing of their speed or of their flight.

    While the game does not say where the player is, as inside a dungeon, nothing
    is concluded about anybody, and everything is measured anew afterwards.

    Looking runs all the time, so it creates no table and no closure.
------------------------------------------------------------------------------]]

local _, ns = ...

local Sampler = ns:NewModule("Sampler")

local SAMPLE_SECONDS = 2
local MAX_POINTS = 100 -- a bit more than three minutes of somebody near who never stops

-- How long the game takes, at most, to tell that somebody far has moved. It was 5 to 6 seconds with the probe.
local UPDATE_SECONDS = 6

-- Nobody travels this fast, in yards per second: a flight goes at 30, and at 36 with the perk that speeds it up.
local JUMP_SPEED = 60

local STILL_DISTANCE = 5 -- yards. Whoever has moved less is where they were
local DOUBT_SECONDS = 180 -- the game was wrong for two minutes the only time that it was timed. A guess
local NOTE_SECONDS = 10 -- between two places of the player in the debug log: some 70 yards on foot

Sampler.isBlind = false -- true while the game does not say where the player is

local tracks = {} -- { [member] = track }, see NewTrack
local ticker

--------------------------------------------------------------------------------
-- Points
--------------------------------------------------------------------------------

--- What is known of the movement of a member. The points are a ring in lists that go together, to reuse them.
local function NewTrack()
    return {
        north = {},
        west = {},
        at = {}, -- when they were there
        newest = 0, -- place in the lists
        count = 0,
        continent = nil, -- of all the points
        seenAt = nil, -- the last time that the game told where they are
        lostAt = nil, -- since when it does not, or nil
        jumpedAt = nil, -- the last time they appeared somewhere else
        notedAt = nil, -- the last time that the debug log got where they are. Only of the player
        isStale = false, -- the next point begins a new measure
        zone = nil, -- the map where they are, see SettleZone
        zoneNorth = nil, -- where they were when the game told it, and zoneWest too
        zoneWest = nil,
        zoneAt = nil, -- the last time that nothing said that they are not there
    }
end

--- The place in the lists of the newest point, or of the one so many points before it. Nil if there is none.
local function GetPlace(track, back)
    if back < track.count then
        return (track.newest - 1 - back) % MAX_POINTS + 1
    end
end

local function AddPoint(track, north, west, now)
    local last = GetPlace(track, 0)
    if last then
        -- Whoever stood still left a moment ago, and not when they arrived.
        track.at[last] = math.max(track.at[last], now - UPDATE_SECONDS)
    end
    local place = track.newest % MAX_POINTS + 1
    track.north[place], track.west[place], track.at[place] = north, west, now
    track.newest, track.count = place, math.min(track.count + 1, MAX_POINTS)
end

--- Yards from a point to a position of the same continent.
local function GetDistance(track, place, north, west)
    return math.sqrt((north - track.north[place]) ^ 2 + (west - track.west[place]) ^ 2)
end

--------------------------------------------------------------------------------
-- Looking
--------------------------------------------------------------------------------

--- Returns whether a member can have left their zone, as far as it is known, to be in a wider one.
local function CanHaveLeft(track, zone, north, west, now)
    if not ns.World:IsInZone(zone, north, west) then
        return true
    end
    return not ns.World:IsCapital(zone)
        or ns.World:IsNearPass(zone, north, west)
        or ns.World:IsNearPass(zone, track.zoneNorth, track.zoneWest)
        or now - track.zoneAt > DOUBT_SECONDS
end

--- Notes the zone of a member who has a place. When the player leaves a city, the game says for a while that whoever
--- stays there is in the zone around it, and then only in the continent: it is always a wider map. So the smallest one
--- that was told of who stands still is the good one, and who moves is still there if they cannot have left.
local function SettleZone(member, track, now, north, west, continent)
    local zone = track.zone
    local told = ns.World:KeepZone(zone, ns.Client:GetZone(member.unit), north, west, continent)
    if zone and not member.isPlayer and ns.World:GetZoneSize(told) > ns.World:GetZoneSize(zone) then
        if math.sqrt((north - track.zoneNorth) ^ 2 + (west - track.zoneWest) ^ 2) <= STILL_DISTANCE then
            track.zoneAt = now
            return
        elseif not CanHaveLeft(track, zone, north, west, now) then
            return
        end
    end
    track.zone, track.zoneNorth, track.zoneWest, track.zoneAt = told, north, west, now
end

--- Notes in the debug log the way of the player, to try another way of calculating on a journey that was already made.
--- Never the one of somebody else.
local function NoteWay(track, now, north, west, continent)
    if not track.notedAt or now - track.notedAt >= NOTE_SECONDS then
        track.notedAt = now
        ns.Trace:Write("WAY", "player", math.floor(north), math.floor(west), continent, ns.Client:GetZone("player"))
    end
end

local function Look(member, track, now)
    local north, west, continent = ns.Client:GetPosition(member.unit)
    if not north then
        if not track.lostAt then
            track.lostAt = now
            ns.Trace:WriteMember("LOST", member)
        end
        return
    end

    local last = GetPlace(track, 0)
    local isElsewhere = continent ~= track.continent
    local moved = last and not isElsewhere and GetDistance(track, last, north, west) or 0
    if last and (isElsewhere or moved > JUMP_SPEED * math.max(now - track.seenAt, UPDATE_SECONDS)) then
        track.jumpedAt, track.isStale = now, true
        track.notedAt = nil -- where they appear is worth more than any other place
        ns.Trace:WriteMember("JUMPED", member, continent)
    end
    if track.lostAt then
        ns.Trace:WriteMember("FOUND", member, now - track.lostAt)
        track.lostAt, track.isStale = nil, true
    end
    if track.isStale then
        track.count, track.isStale = 0, false
    end
    track.seenAt, track.continent = now, continent
    SettleZone(member, track, now, north, west, continent)
    if track.count == 0 or moved > 0 then
        AddPoint(track, north, west, now)
        if member.isPlayer then
            NoteWay(track, now, north, west, continent)
        end
    end
end

--- Notes whether the player can be placed. When that stops, what was measured of everybody is not continued later.
local function CheckSight()
    local isBlind = ns.Client:GetPosition("player") == nil
    if isBlind ~= Sampler.isBlind then
        Sampler.isBlind = isBlind
        ns.Trace:Write(isBlind and "BLIND" or "SIGHT", "player")
        for _, track in pairs(tracks) do
            track.isStale, track.lostAt = true, nil
        end
    end
end

--- Looks once at where everybody is.
function Sampler:Sample()
    CheckSight()
    if self.isBlind then
        return
    end
    local now = GetTime()
    for member, track in pairs(tracks) do
        Look(member, track, now)
    end
end

ns:RegisterMessage(ns.MESSAGES.DESTINATION_CHANGED, function() -- so that nobody waits to see what changes
    Sampler:Sample()
end)

local function OnTick()
    Sampler:Sample()
    ns:SendMessage(ns.MESSAGES.SAMPLED)
end

--------------------------------------------------------------------------------
-- What the others ask
--------------------------------------------------------------------------------

--- Where a member was the last time the game told it. Nil if it never did.
--- @return number|nil north, number|nil west, number|nil continent
function Sampler:GetPosition(member)
    local track = tracks[member]
    local last = track and GetPlace(track, 0)
    if last then
        return track.north[last], track.west[last], track.continent
    end
end

--- Yards per second of a member in a straight line, measured over so many seconds or a bit more. The longer, the closer
--- to the truth. Zero if they stand still, and nil if there is not enough to tell.
--- @param seconds number
--- @return number|nil
function Sampler:GetSpeed(member, seconds)
    local track = tracks[member]
    local last = track and GetPlace(track, 0)
    if not last or track.isStale or track.lostAt then
        return nil
    end
    if track.seenAt - track.at[last] > UPDATE_SECONDS + SAMPLE_SECONDS then
        return 0
    end
    for back = 1, track.count - 1 do
        local place = GetPlace(track, back)
        local elapsed = track.at[last] - track.at[place]
        if elapsed >= seconds then
            return GetDistance(track, place, track.north[last], track.west[last]) / elapsed
        end
    end
end

--- How much ground a member has covered since a moment, with all its turns, and where they were then. Nil while the
--- game does not say where they are.
--- @param since number as of GetTime. What was before they appeared somewhere else does not count
--- @return number|nil yards, number|nil north, number|nil west
function Sampler:GetPath(member, since)
    local track = tracks[member]
    local place = track and GetPlace(track, 0)
    if not place or track.isStale or track.lostAt then
        return nil
    end
    local yards = 0
    for back = 1, track.count - 1 do
        if track.at[place] <= since then
            break
        end
        local before = GetPlace(track, back)
        yards = yards + GetDistance(track, before, track.north[place], track.west[place])
        place = before
    end
    return yards, track.north[place], track.west[place]
end

--- The map of the zone where a member is, or nil. Without their place it is the one that the game says now.
--- @return number|nil uiMapID
function Sampler:GetZone(member)
    local track = tracks[member]
    if track and track.zone and not track.lostAt then
        return track.zone
    end
    return ns.Client:GetZone(member.unit)
end

--- Since when the game does not say where a member is, or nil if it does.
--- @return number|nil time as of GetTime
function Sampler:GetLostTime(member)
    return tracks[member] and tracks[member].lostAt
end

--- The last time that a member appeared somewhere else at once, such as with a hearthstone. Nil if it never happened.
--- @return number|nil time as of GetTime
function Sampler:GetJumpTime(member)
    return tracks[member] and tracks[member].jumpedAt
end

--------------------------------------------------------------------------------
-- The group
--------------------------------------------------------------------------------

ns:RegisterMessage(ns.MESSAGES.MEMBER_JOINED, function(_, member)
    tracks[member] = NewTrack()
    ticker = ticker or C_Timer.NewTicker(SAMPLE_SECONDS, OnTick)
end)

ns:RegisterMessage(ns.MESSAGES.MEMBER_LEFT, function(_, member)
    tracks[member] = nil
    if ticker and not next(tracks) then
        ticker:Cancel()
        ticker = nil
    end
end)
