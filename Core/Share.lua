--[[----------------------------------------------------------------------------
    OMW? - Share
    What the addons of a group tell each other: where each one flies or teleports
    to, which flight masters they have, where their hearthstone goes and how worn
    their gear is, and where the leader chose to go. And so, who has the addon.

    The game does not say it of the others, so whoever has the addon tells it to
    their group, in messages that nobody sees in the chat:
      "1 HELLO"               who arrives asks the others to tell theirs, and all
                              of them answer, also who does not fly
      "1 FLIGHT 27 26 35"     flies to 27 from 26 since 35 seconds ago. The
                              numbers are the ones of the flight masters in the
                              game, and 0 is nobody knows, or no flight at all
      "1 TELEPORT 1 87"       uses the hearthstone, which takes them to the area
                              87 of the game. A 2 is a teleport, and a 0 is that
                              it is over. The area 0 is nobody knows
      "1 STONE 87 240"        their hearthstone goes to the area 87, and is ready
                              in 240 seconds. The area 0 is no hearthstone
      "1 GEAR 60 2"           60 % is left of their gear, and two pieces are
                              broken
      "1 MASTERS -5 2 6"      they have the flight masters 2 and 6, and not the 5.
                              Of the others they do not know it
      "1 LEADS 1 799"         who leads the group chose by hand to go to the
                              dungeon 799 of the finder. A 2 is a town or a city,
                              by its area, and a 0 is that they chose none
      "1 BYE"                 they do not want to tell anything any more
    The 1 is the version. Another one is not understood, so it is ignored.

    Not everybody can send them: the trial accounts cannot, and the game does not
    tell it. Whoever says nothing counts as somebody without the addon. They still
    hear, but after a /reload they cannot ask again, so while there is somebody
    like that in the group the gear, the hearthstone, the flight masters and what
    the leader chose are told again now and then. The game gives back to the player what reaches the
    group, so it is known if theirs does.
------------------------------------------------------------------------------]]

local _, ns = ...

local Share = ns:NewModule("Share")

local PREFIX = "OMWParty" -- what tells these messages from the ones of other addons
local CHANNEL = "PARTY"
local SENT = 0 -- Enum.SendAddonMessageResult.Success. It is said to the ones who cannot send too
local HELLO = "1 HELLO"
local BYE = "1 BYE"
local FLIGHT, FLIGHT_PATTERN = "1 FLIGHT %d %d %d", "^1 FLIGHT (%d+) (%d+) (%d+)$"
local TELEPORT, TELEPORT_PATTERN = "1 TELEPORT %d %d", "^1 TELEPORT (%d) (%d+)$"
local TELEPORT_KINDS = { "HEARTHSTONE", "TELEPORT" }
local TELEPORT_NUMBERS = { HEARTHSTONE = 1, TELEPORT = 2 }
local TELEPORT_OVER = 0
local STONE, STONE_PATTERN = "1 STONE %d %d", "^1 STONE (%d+) (%d+)$"
local GEAR, GEAR_PATTERN = "1 GEAR %d %d", "^1 GEAR (%d+) (%d+)$"
local MASTERS, MASTERS_PATTERN, MASTER_PATTERN = "1 MASTERS %s", "^1 MASTERS ([%d %-]+)$", "^%-?%d+$"
local CHOICE, CHOICE_PATTERN = "1 LEADS %d %d", "^1 LEADS (%d) (%d+)$"
local NO_CHOICE, DUNGEON_CHOICE, TOWN_CHOICE = 0, 1, 2
local LAST_NUMBER = 99999 -- of a dungeon or of an area, and more than the game has
local WHOLE_GEAR = 100 -- percent
local KNOWN_VERSION = "^1 "
local UNKNOWN = 0
local MAX_LENGTH = 40 -- of a message, and more than any of them needs but the one of the flight masters
local LONGEST_MASTERS = 255 -- the longest message that the game sends. The ones of a whole faction need some 150
local LONGEST_FLIGHT = 3600 -- seconds, and far more than any takes
local LONGEST_STONE_WAIT = 3600 -- seconds: what a hearthstone takes to be ready again
local REPEAT_SECONDS = 60 -- seldom: it is only for who cannot ask, and most of them do not have the addon
local SEND_SECONDS = 2 -- between what there is to say and saying it, so that many reasons are one message

local flights = {} -- { [member] = { to, from, startedAt } }, what the others said
local teleports = {} -- { [member] = { kind, area, toldAt } }, the same
local stones = {} -- { [member] = { area, readyAt } }, the same
local gears = {} -- { [member] = { percent, broken } }, the same
local masters = {} -- { [member] = what Flight:NewMasters gives }, the same
local choices = {} -- { [member] = { activity, town } }, the same, and only of who leads or has led the group
local talkers = {} -- { [key] = true }, who said anything, which can be before the game tells that they joined
local isHeard = false -- whether what the player says reaches the group
local isGreeting, hasNews, hasTeleportNews = false, false, false -- what the next messages will say
local hasStoneNews, hasGearNews, hasMastersNews, hasChoiceNews = false, false, false, false -- the same
local isStoneTold = false -- whether the group knows where the hearthstone of the player goes
local ticker
local sentAt = -math.huge -- the last time that something was said, as of GetTime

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

--- What a member said that they are using to go somewhere, or nil. It may be over since.
--- @param member table one of the others, see Roster
--- @return string|nil kind see Teleport:GetStarted
--- @return number|nil area where it takes them, if they know it
--- @return number|nil toldAt as of GetTime
function Share:GetTeleport(member)
    local teleport = teleports[member]
    if teleport then
        return teleport.kind, teleport.area, teleport.toldAt
    end
end

--- The hearthstone of a member, as they said, or nil.
--- @param member table one of the others, see Roster
--- @return number|nil area, number|nil readyAt see Teleport:GetOwnStone
function Share:GetStone(member)
    local stone = stones[member]
    if stone then
        return stone.area, stone.readyAt
    end
end

--- How much is left of the gear of a member, as they said, or nil.
--- @param member table one of the others, see Roster
--- @return number|nil percent, number|nil broken see Gear:Get
function Share:GetGear(member)
    local gear = gears[member]
    if gear then
        return gear.percent, gear.broken
    end
end

--- The flight masters of a member, as they said, or nil.
--- @param member table one of the others, see Roster
--- @return table|nil masters see Flight:NewMasters
function Share:GetMasters(member)
    return masters[member]
end

--- What the leader of the group chose by hand, as they said, or nil. Also nil when it is the player. It can be any
--- number, so whoever uses it looks first if the game has it.
--- @return number|nil activity
--- @return number|nil town its area
function Share:GetLeaderChoice()
    local choice = choices[ns.Roster.leader or false]
    if choice then
        return choice.activity, choice.town
    end
end

--- Returns whether a member has the addon, as far as they have said anything.
--- @param member table one of the others, see Roster
--- @return boolean
function Share:HasAddon(member)
    return talkers[member.key] == true
end

--- Returns whether anybody else in the group has the addon, as far as they have said anything.
--- @return boolean
function Share:HearsAnybody()
    for _, member in ipairs(ns.Roster.members) do
        if self:HasAddon(member) then
            return true
        end
    end
    return false
end

--- Returns whether what the player says reaches the others who have the addon.
--- @return boolean
function Share:IsHeard()
    return isHeard and ns.Options:Get("sharesWithGroup")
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

--- Says what the player chose, also when it is nothing: the others may remember something from before.
local function SayChoice()
    local activity, town = ns.Destination:GetChosen()
    if town then
        Say(CHOICE:format(TOWN_CHOICE, town))
    else
        Say(CHOICE:format(activity and DUNGEON_CHOICE or NO_CHOICE, activity or UNKNOWN))
    end
end

local function IsLeading()
    local leader = ns.Roster.leader
    return leader ~= nil and leader.isPlayer
end

local function Send()
    local to, from, startedAt = ns.Flight:GetTaken()
    local kind, area = ns.Teleport:GetStarted()
    local stoneArea, stoneReadyAt = ns.Teleport:GetOwnStone()
    local percent, broken = ns.Gear:GetOwn()
    if ns.Roster:GetGroupSize() > 0 and ns.Options:Get("sharesWithGroup") then
        if isGreeting then
            Say(HELLO)
        end
        if to then
            Say(FLIGHT:format(to, from or UNKNOWN, math.floor(GetTime() - startedAt)))
        elseif hasNews then
            Say(FLIGHT:format(UNKNOWN, UNKNOWN, 0))
        end
        if kind then
            Say(TELEPORT:format(TELEPORT_NUMBERS[kind], area or UNKNOWN))
        elseif hasTeleportNews then
            Say(TELEPORT:format(TELEPORT_OVER, UNKNOWN))
        end
        if stoneArea and (hasStoneNews or isGreeting) then
            Say(STONE:format(stoneArea, math.ceil(stoneReadyAt - GetTime())))
        elseif isStoneTold and hasStoneNews then
            Say(STONE:format(UNKNOWN, 0))
        end
        isStoneTold = stoneArea ~= nil
        if percent and (hasGearNews or isGreeting) then
            Say(GEAR:format(percent, broken))
        end
        local ownMasters = ns.Flight:GetMasters(ns.Roster.members[1])
        if ownMasters and (hasMastersNews or isGreeting) then
            Say(MASTERS:format(ownMasters.key))
        end
        if IsLeading() and (hasChoiceNews or isGreeting) then
            SayChoice()
        end
    end
    isGreeting, hasNews, hasTeleportNews = false, false, false
    hasStoneNews, hasGearNews, hasMastersNews, hasChoiceNews = false, false, false, false
    sentAt = GetTime()
    if ticker then
        ticker:Cancel()
        ticker = nil
    end
end

local function SendSoon()
    ticker = ticker or C_Timer.NewTicker(SEND_SECONDS, Send, 1)
end

--- For what the player begins or ends, which the others see at once. It waits only if something was said just before.
local function SendNow()
    if GetTime() - sentAt >= SEND_SECONDS then
        Send()
    else
        SendSoon()
    end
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
    else
        return
    end
    ns:SendMessage(ns.MESSAGES.FLIGHT_CHANGED, member)
end

--- Notes what a member says that they are using to go somewhere, or that it is over.
local function ReadTeleport(member, text)
    local number, area = text:match(TELEPORT_PATTERN)
    number, area = tonumber(number), tonumber(area)
    if number == TELEPORT_OVER then
        teleports[member] = nil
    elseif TELEPORT_KINDS[number] then
        teleports[member] =
            { kind = TELEPORT_KINDS[number], area = area ~= UNKNOWN and area or nil, toldAt = GetTime() }
        ns.Trace:WriteMember("TOLD_TELEPORT", member, area)
    else
        return
    end
    ns:SendMessage(ns.MESSAGES.TELEPORT_CHANGED, member)
end

--- Notes where a member says that their hearthstone goes, unless it cannot be true.
local function ReadStone(member, text)
    local area, wait = text:match(STONE_PATTERN)
    area, wait = tonumber(area), tonumber(wait)
    if area == UNKNOWN then
        stones[member] = nil
    elseif area and wait <= LONGEST_STONE_WAIT then
        stones[member] = { area = area, readyAt = GetTime() + wait }
        ns.Trace:WriteMember("TOLD_STONE", member, area, wait)
    end
end

--- Notes how worn a member says that their gear is, unless it cannot be true.
local function ReadGear(member, text)
    local percent, broken = text:match(GEAR_PATTERN)
    percent, broken = tonumber(percent), tonumber(broken)
    if percent and percent <= WHOLE_GEAR and broken <= INVSLOT_LAST_EQUIPPED then
        gears[member] = { percent = percent, broken = broken }
        ns.Trace:WriteMember("TOLD_GEAR", member, percent)
    end
end

--- Notes the flight masters that a member says that they have, unless one of them makes no sense. The same ones again
--- are the same list, so that nothing has to be calculated again.
local function ReadMasters(member, text)
    local states, known = {}, masters[member]
    for word in (text:match(MASTERS_PATTERN) or ""):gmatch("%S+") do
        if not word:find(MASTER_PATTERN) then
            return
        end
        local number = tonumber(word)
        states[math.abs(number)] = number > 0
    end
    local told = ns.Flight:NewMasters(states)
    if told and (not known or known.key ~= told.key) then
        masters[member] = told
        ns.Trace:WriteMember("TOLD_MASTERS", member, told.count)
    end
end

--- Notes where a member says that they chose to go, unless it cannot be true. It counts only while they lead the group.
local function ReadChoice(member, text)
    local kind, number = text:match(CHOICE_PATTERN)
    kind, number = tonumber(kind), tonumber(number)
    if not kind or kind > TOWN_CHOICE or number > LAST_NUMBER then
        return
    end
    choices[member] = {
        activity = kind == DUNGEON_CHOICE and number or nil,
        town = kind == TOWN_CHOICE and number or nil,
    }
    ns.Trace:WriteMember("TOLD_CHOICE", member, kind, number)
    ns:SendMessage(ns.MESSAGES.LEADER_CHOICE_CHANGED)
end

--- Forgets what a member said, but not what they chose: who disconnects still leads the group for a while.
local function ForgetMember(member)
    flights[member], teleports[member], stones[member], gears[member], masters[member] = nil, nil, nil, nil, nil
    talkers[member.key] = nil
end

ns:RegisterEvent("CHAT_MSG_ADDON", function(_, prefix, text, channel, sender)
    if ns.IsSecret(prefix) or prefix ~= PREFIX or ns.IsSecret(channel) or channel ~= CHANNEL then
        return
    elseif ns.IsSecret(text) or #text > (text:find(MASTERS_PATTERN) and LONGEST_MASTERS or MAX_LENGTH) then
        return
    end
    local key = ns.Names:GetKey(sender)
    local member = key and FindMember(key)
    if member and member.isPlayer then
        isHeard = true
        return
    end
    if member and text == BYE then
        ForgetMember(member)
        choices[member] = nil
        ns:SendMessage(ns.MESSAGES.LEADER_CHOICE_CHANGED)
        return
    end
    if key and text:find(KNOWN_VERSION) then
        talkers[key] = true
    end
    if text == HELLO then
        hasNews, hasStoneNews, hasGearNews, hasMastersNews, hasChoiceNews = true, true, true, true, true
        SendSoon()
    elseif member then
        ReadFlight(member, text)
        ReadTeleport(member, text)
        ReadStone(member, text)
        ReadGear(member, text)
        ReadMasters(member, text)
        ReadChoice(member, text)
    end
end)

ns:RegisterMessage(ns.MESSAGES.GROUP_STARTED, function()
    isGreeting = true
    SendSoon()
end)

ns:RegisterMessage(ns.MESSAGES.MEMBER_LEFT, function(_, member)
    ForgetMember(member)
    choices[member] = nil
end)

ns:RegisterMessage(ns.MESSAGES.GROUP_ENDED, function()
    talkers = {} -- also whoever never got to be in the group
end)

-- Whoever comes back says hello again, if they still have the addon.
ns:RegisterMessage(ns.MESSAGES.STATUS_CHANGED, function(_, member, state)
    if state == "OFFLINE" and not member.isPlayer then
        ForgetMember(member)
    end
end)

ns:RegisterMessage(ns.MESSAGES.FLIGHT_CHANGED, function(_, member)
    if member and member.isPlayer then
        hasNews = true
        SendNow()
    end
end)

ns:RegisterMessage(ns.MESSAGES.TELEPORT_CHANGED, function(_, member)
    if member and member.isPlayer then
        hasTeleportNews = true
        SendNow()
    end
end)

ns:RegisterMessage(ns.MESSAGES.STONE_CHANGED, function()
    hasStoneNews = true
    SendSoon()
end)

ns:RegisterMessage(ns.MESSAGES.GEAR_CHANGED, function()
    hasGearNews = true
    SendSoon()
end)

ns:RegisterMessage(ns.MESSAGES.MASTERS_CHANGED, function()
    hasMastersNews = true
    SendSoon()
end)

local function TellChoice()
    if IsLeading() then
        hasChoiceNews = true
        SendSoon()
    end
end

ns:RegisterMessage(ns.MESSAGES.CHOICE_CHANGED, TellChoice)
ns:RegisterMessage(ns.MESSAGES.LEADER_CHANGED, TellChoice)

ns:RegisterMessage(ns.MESSAGES.OPTION_CHANGED, function(_, name)
    if name ~= "sharesWithGroup" or ns.Roster:GetGroupSize() == 0 then
        return
    elseif ns.Options:Get(name) then
        isGreeting = true
        SendSoon()
    else
        Say(BYE)
    end
end)

--- Tells the hearthstone, the gear, the flight masters and what the player chose as the leader again, if there is
--- somebody who never said anything. A flight that is not over goes along.
local function RepeatForSilent()
    for _, member in ipairs(ns.Roster.members) do
        if not member.isPlayer and not Share:HasAddon(member) then
            hasStoneNews, hasGearNews, hasMastersNews, hasChoiceNews = true, true, true, true
            SendSoon()
            return
        end
    end
end

function Share:OnInitialize()
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
end

function Share:OnLogin()
    C_Timer.NewTicker(REPEAT_SECONDS, RepeatForSilent)
end
