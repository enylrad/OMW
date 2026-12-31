--[[----------------------------------------------------------------------------
    OMW? - Flight
    Where somebody flies to and since when, and which flight masters they have.

    The game does not tell it while they fly. Of the player it is noted when they
    choose it in the flight map, and kept through a /reload. Whoever lands before,
    on demand, goes nobody knows where.

    The others say it themselves if they have the addon: see Share.

    There are flight masters with only one flight, such as the one of the druids,
    who has no map. Of whoever was seen leaving from there, it is that one.

    Which flight masters the player has is told only while the flight map is open,
    and only of that continent. It is kept for the character. "Not reachable" could
    also be one that they have and no flight goes to from there, so the ones that
    were theirs once are always theirs.
------------------------------------------------------------------------------]]

local _, ns = ...

local Flight = ns:NewModule("Flight")

-- Enum.FlightPathState: the flight master that the player talks to, the ones where they can fly to, and the others.
local CURRENT, REACHABLE, UNREACHABLE = 0, 1, 2
local NO_MAP = 0 -- the parent of the map of the whole world
local LOOK_SECONDS = 0.2 -- who takes off sees it at once
local TAKE_OFF_SECONDS = 10 -- what the game can take to put the player on the flight, also after a /reload

local saved -- { to, from, name, startedAt }, as in Flight:Get, or false in all of them
local savedMasters -- { [number of a flight master] = whether the player has it }, of the ones that the game told
local ownMasters -- the same as Flight:NewMasters gives it, or nil
local nodes = {} -- the flight masters of the map that is open, as the game gives them
local waitingSince = false -- since when the player should be flying and was not seen to, as of GetTime
local names = {} -- { [number of a flight master] = its name }, or false for the ones that the game does not know
local ticker -- it looks for the landing while there is a flight, also when the player is alone

--- Tells that the player took off, or that nobody knows of their flight any more.
local function Announce()
    ns:SendMessage(ns.MESSAGES.FLIGHT_CHANGED, ns.Roster.members[1])
end

local function Forget()
    local wasFlying = saved.to and not waitingSince
    saved.to, saved.from, saved.name, saved.startedAt = false, false, false, false
    waitingSince = false
    if ticker then
        ticker:Cancel()
        ticker = nil
    end
    if wasFlying then
        Announce()
    end
end

--- The name of a flight master in the language of the game, or nil. The maps of the zones do not have all of them, and
--- the one of the continent does.
function Flight:GetMasterName(taxiNode)
    local map = ns.World:GetZone(ns.World:GetFlightMaster(taxiNode))
    while names[taxiNode] == nil do
        for _, node in ipairs(C_TaxiMap.GetTaxiNodesForMap(map)) do
            names[node.nodeID] = node.name
        end
        local info = C_Map.GetMapInfo(map)
        map = info and info.parentMapID or NO_MAP
        if names[taxiNode] == nil and map == NO_MAP then
            names[taxiNode] = false
        end
    end
    return names[taxiNode] or nil
end

--- The flight that the player took in the flight map, once it has left. Nil without one.
--- @return number|nil to, number|nil from, number|nil startedAt as in Flight:Get
function Flight:GetTaken()
    if saved.to and not waitingSince then
        return saved.to, saved.from or nil, saved.startedAt
    end
end

--- Where a member flies to, or nil if they do not fly or nobody knows.
--- @return number|nil to the number of the flight master in the game
--- @return number|nil from the one where they took off
--- @return string|nil name of the place where they land, in the language of the game
--- @return number|nil startedAt as of GetTime
function Flight:Get(member)
    if member.isPlayer and saved.to and ns.Client:IsOnTaxi("player") then
        return saved.to, saved.from, saved.name, saved.startedAt
    end
    if ns.Status:Get(member) ~= "FLYING" then
        return nil
    end
    local told, origin, startedAt = ns.Share:GetFlight(member)
    if told then
        return told, origin, self:GetMasterName(told), startedAt
    end
    local place, elapsed = ns.Status:GetRide(member)
    if place then
        local to, from = ns.World:GetOnlyFlight(place)
        if to then
            return to, from, self:GetMasterName(to), GetTime() - elapsed
        end
    end
end

--- Makes the list of the flight masters that somebody has. It never changes: whoever learns another one has a new list.
--- @param states table { [number of a flight master] = whether they have it }. What is not of the data is left out
--- @return table|nil masters nil if it says nothing
---   count    how many they have
---   key      the numbers in a text, with the ones that they do not have as negative
---   places   { [place] = whether they have it }
---   flights  what World:GetFlightSeconds calculated with it
function Flight:NewMasters(states)
    local numbers, places, count = {}, {}, 0
    for number, isHad in pairs(states) do
        local place = ns.World:FindFlightMaster(number)
        if place and type(isHad) == "boolean" then
            numbers[#numbers + 1] = isHad and number or -number
            places[place], count = isHad, count + (isHad and 1 or 0)
        end
    end
    if #numbers > 0 then
        table.sort(numbers)
        return { count = count, key = table.concat(numbers, " "), places = places, flights = {} }
    end
end

--- The flight masters that a member has, as far as it is known: of the player, what the game told, and of the others
--- what their addon said. Nil if nothing is.
--- @return table|nil masters see Flight:NewMasters
function Flight:GetMasters(member)
    if member.isPlayer then
        return ownMasters
    end
    return ns.Share:GetMasters(member)
end

--------------------------------------------------------------------------------
-- The flight map
--------------------------------------------------------------------------------

--- Returns whether it matters that the player does not have a flight master: it is of the data and for them. The ones
--- of a class have a flight of their own and no map, so this one says nothing of them.
local function IsMissing(number)
    local _, _, _, details = ns.World:GetFlightMaster(number)
    return details ~= nil
        and not details.class
        and (not details.faction or details.faction == ns.Client:GetFaction("player"))
end

--- Notes which flight masters the player has, from the map that is open.
local function NoteMasters()
    local isNew = false
    for _, node in ipairs(nodes) do
        local number, isHad = node.nodeID, node.state == CURRENT or node.state == REACHABLE
        local isNews = isHad or node.state == UNREACHABLE and savedMasters[number] == nil and IsMissing(number)
        if isNews and savedMasters[number] ~= isHad then
            savedMasters[number], isNew = isHad, true
        end
    end
    if isNew then
        ownMasters = Flight:NewMasters(savedMasters)
        ns.Trace:Write("MASTERS", ownMasters and ownMasters.count)
        ns:SendMessage(ns.MESSAGES.MASTERS_CHANGED)
    end
end

--- The flight masters are read when the map opens: when the flight is taken, it may be closed already.
local function ReadNodes()
    local map = GetTaxiMapID()
    nodes = map and C_TaxiMap.GetAllTaxiNodes(map) or {}
    NoteMasters()
end

--- Tells when the flight leaves. Forgets it when it is over, and also the one that did not leave, as for who cannot pay
--- it.
local function CheckFlight()
    if ns.Client:IsOnTaxi("player") then
        if waitingSince then
            waitingSince = false
            Announce()
        end
    elseif not waitingSince or GetTime() - waitingSince > TAKE_OFF_SECONDS then
        Forget()
    end
end

local function FollowFlight()
    waitingSince = GetTime()
    ticker = ticker or C_Timer.NewTicker(LOOK_SECONDS, CheckFlight)
end

--- Notes the flight that the player takes.
--- @param slot number the place of the flight master in the map, which is not its number
local function OnTake(slot)
    Forget()
    for _, node in ipairs(nodes) do
        if node.slotIndex == slot then
            saved.to, saved.name = node.nodeID, node.name
        elseif node.state == CURRENT then
            saved.from = node.nodeID
        end
    end
    saved.startedAt = GetTime()
    if saved.to then
        FollowFlight()
    end
end

function Flight:OnInitialize()
    saved = ns.Database:CharacterSection("flight", { to = false, from = false, name = false, startedAt = false })
    savedMasters = ns.Database:CharacterSection("flightMasters", {})
    hooksecurefunc("TakeTaxiNode", OnTake)
    hooksecurefunc("TaxiRequestEarlyLanding", Forget)
end

function Flight:OnLogin()
    ownMasters = self:NewMasters(savedMasters)
    if saved.startedAt and saved.startedAt > GetTime() then -- the clock of the game starts again with the computer
        Forget()
    elseif saved.to then
        FollowFlight()
    end
end

ns:RegisterEvent("TAXIMAP_OPENED", ReadNodes)
