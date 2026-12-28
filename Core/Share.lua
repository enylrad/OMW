--[[----------------------------------------------------------------------------
    OMW? - Share
    What the addons of a group tell each other: where each one flies to. And so,
    who has the addon.

    The game does not say it of the others, so whoever has the addon tells it to
    their group, in messages that nobody sees in the chat:
      "1 HELLO"               who arrives asks the others to tell theirs, and all
                              of them answer, also who does not fly
      "1 FLIGHT 27 26 35"     flies to 27 from 26 since 35 seconds ago. The
                              numbers are the ones of the flight masters in the
                              game, and 0 is nobody knows, or no flight at all
    The 1 is the version. Another one is not understood, so it is ignored.

    Not everybody can send them: the trial accounts cannot, and the game does not
    tell it. Whoever says nothing counts as somebody without the addon. The game
    gives back to the player what reaches the group, so it is known if theirs does.
------------------------------------------------------------------------------]]

local _, ns = ...

local Share = ns:NewModule("Share")

local PREFIX = "OMWParty" -- what tells these messages from the ones of other addons
local CHANNEL = "PARTY"
local SENT = 0 -- Enum.SendAddonMessageResult.Success. It is said to the ones who cannot send too
local HELLO = "1 HELLO"
local FLIGHT, FLIGHT_PATTERN = "1 FLIGHT %d %d %d", "^1 FLIGHT (%d+) (%d+) (%d+)$"
local KNOWN_VERSION = "^1 "
local UNKNOWN = 0
local MAX_LENGTH = 40 -- of a message, and more than any of them needs
local LONGEST_FLIGHT = 3600 -- seconds, and far more than any takes
local SEND_SECONDS = 2 -- between what there is to say and saying it, so that many reasons are one message

local flights = {} -- { [member] = { to, from, startedAt } }, what the others said
local talkers = {} -- { [key] = true }, who said anything, which can be before the game tells that they joined
local isHeard = false -- whether what the player says reaches the group
local isGreeting, hasNews = false, false -- what the next messages will say
local ticker

--- Where a member said that they fly to, or nil. They may have landed since.
--- @param member table one of the others, see Roster
--- @return number|nil to the number of the flight master in the game
--- @return number|nil from the one where they took off
--- @return number|nil startedAt as of GetTime
function Share:GetFlight(member)
    local flight = flights[member]
    if flight then
        return flight.to, flight.from, flight.startedAt
    end
end

--- Returns whether a member has the addon, as far as they have said anything.
--- @param member table one of the others, see Roster
--- @return boolean
function Share:HasAddon(member)
    return talkers[member.key] == true
end

--- Returns whether what the player says reaches the others who have the addon.
--- @return boolean
function Share:IsHeard()
    return isHeard
end

--------------------------------------------------------------------------------
-- Talking
--------------------------------------------------------------------------------

--- The game may refuse it, as in some fights. Then the others know as much as without the addon.
local function Say(text)
    if C_ChatInfo.SendAddonMessage(PREFIX, text, CHANNEL) ~= SENT then
        isHeard = false
    end
end

local function Send()
    local to, from, startedAt = ns.Flight:GetTaken()
    if #ns.Roster.members > 0 then
        if isGreeting then
            Say(HELLO)
        end
        if to then
            Say(FLIGHT:format(to, from or UNKNOWN, math.floor(GetTime() - startedAt)))
        elseif hasNews then
            Say(FLIGHT:format(UNKNOWN, UNKNOWN, 0))
        end
    end
    isGreeting, hasNews, ticker = false, false, nil
end

local function SendSoon()
    ticker = ticker or C_Timer.NewTicker(SEND_SECONDS, Send, 1)
end

--------------------------------------------------------------------------------
-- Listening
--------------------------------------------------------------------------------

local function FindMember(key)
    for _, member in ipairs(ns.Roster.members) do
        if member.key == key then
            return member
        end
    end
end

--- Notes the flight that a member says, unless it cannot be true.
local function ReadFlight(member, text)
    local to, from, elapsed = text:match(FLIGHT_PATTERN)
    to, from, elapsed = tonumber(to), tonumber(from), tonumber(elapsed)
    if to == UNKNOWN then
        flights[member] = nil
    elseif to and elapsed <= LONGEST_FLIGHT and ns.World:GetFlightMaster(to) then
        flights[member] = { to = to, from = from ~= UNKNOWN and from or nil, startedAt = GetTime() - elapsed }
        ns.Trace:WriteMember("TOLD", member, to)
    end
end

ns:RegisterEvent("CHAT_MSG_ADDON", function(_, prefix, text, channel, sender)
    if ns.IsSecret(prefix) or prefix ~= PREFIX or ns.IsSecret(channel) or channel ~= CHANNEL then
        return
    elseif ns.IsSecret(text) or #text > MAX_LENGTH then
        return
    end
    local key = ns.Names:GetKey(sender)
    local member = key and FindMember(key)
    if member and member.isPlayer then
        isHeard = true
        return
    end
    if key and text:find(KNOWN_VERSION) then
        talkers[key] = true
    end
    if text == HELLO then
        hasNews = true
        SendSoon()
    elseif member then
        ReadFlight(member, text)
    end
end)

ns:RegisterMessage(ns.MESSAGES.MEMBER_JOINED, function(_, member)
    if member.isPlayer then
        isGreeting = true
        SendSoon()
    end
end)

local function ForgetMember(member)
    flights[member], talkers[member.key] = nil, nil
end

ns:RegisterMessage(ns.MESSAGES.MEMBER_LEFT, function(_, member)
    if member.isPlayer then -- with them goes also whoever never got to be in the group
        talkers = {}
    else
        ForgetMember(member)
    end
end)

-- Whoever comes back says hello again, if they still have the addon.
ns:RegisterMessage(ns.MESSAGES.STATUS_CHANGED, function(_, member, state)
    if state == "OFFLINE" and not member.isPlayer then
        ForgetMember(member)
    end
end)

ns:RegisterMessage(ns.MESSAGES.FLIGHT_CHANGED, function()
    hasNews = true
    SendSoon()
end)

function Share:OnInitialize()
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
end
