--[[----------------------------------------------------------------------------
    OMW? - Flight
    Where the player flies to, and since when.

    The game does not tell it while they fly, and of the others it never does. It
    is noted when the player chooses it in the flight map, and kept through a
    /reload. Whoever lands before, on demand, goes nobody knows where.
------------------------------------------------------------------------------]]

local _, ns = ...

local Flight = ns:NewModule("Flight")

local CURRENT = 0 -- Enum.FlightPathState.Current: the flight master that the player talks to
local LOOK_SECONDS = 2
local TAKE_OFF_SECONDS = 10 -- what the game can take to put the player on the flight, also after a /reload

local saved -- { to, from, name, startedAt }, as in Flight:Get, or false in all of them
local nodes = {} -- the flight masters of the map that is open, as the game gives them
local waitingSince = false -- since when the player should be flying and is not, as of GetTime
local ticker -- it looks for the landing while there is a flight, also when the player is alone

local function Forget()
    saved.to, saved.from, saved.name, saved.startedAt = false, false, false, false
    if ticker then
        ticker:Cancel()
        ticker = nil
    end
end

--- Where a member flies to, or nil if they do not fly or nobody knows. Only of the player it can be known.
--- @return number|nil to the number of the flight master in the game
--- @return number|nil from the one where they took off
--- @return string|nil name of the place where they land, in the language of the game
--- @return number|nil startedAt as of GetTime
function Flight:Get(member)
    if member.isPlayer and saved.to and ns.Client:IsOnTaxi("player") then
        return saved.to, saved.from, saved.name, saved.startedAt
    end
end

--------------------------------------------------------------------------------
-- The flight map
--------------------------------------------------------------------------------

--- The flight masters are read when the map opens: when the flight is taken, it may be closed already.
local function ReadNodes()
    local map = GetTaxiMapID()
    nodes = map and C_TaxiMap.GetAllTaxiNodes(map) or {}
end

--- Forgets the flight when it is over, and also the one that did not leave, as for who cannot pay it.
local function CheckLanding()
    if ns.Client:IsOnTaxi("player") then
        waitingSince = false
    elseif not waitingSince or GetTime() - waitingSince > TAKE_OFF_SECONDS then
        Forget()
    end
end

local function WaitForLanding()
    waitingSince = GetTime()
    ticker = ticker or C_Timer.NewTicker(LOOK_SECONDS, CheckLanding)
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
        WaitForLanding()
    end
end

function Flight:OnInitialize()
    saved = ns.Database:Section("flight", { to = false, from = false, name = false, startedAt = false })
    hooksecurefunc("TakeTaxiNode", OnTake)
    hooksecurefunc("TaxiRequestEarlyLanding", Forget)
end

function Flight:OnLogin()
    if saved.startedAt and saved.startedAt > GetTime() then -- the clock of the game starts again with the computer
        Forget()
    elseif saved.to then
        WaitForLanding()
    end
end

ns:RegisterEvent("TAXIMAP_OPENED", ReadNodes)
