--[[----------------------------------------------------------------------------
    OMW? - Whispers
    Who wrote to the player while they look for people, and how far each one is.

    A whisper brings the name, the class and the level of who wrote it, and not
    where they are. That is known if they have a listing in the finder too. Of
    the rest there is no data until the player asks the game, with a click for
    each one: the addon never asks by itself.

    What they wrote is not read. Who wrote lives in the memory for some minutes,
    and nothing of it is saved.
------------------------------------------------------------------------------]]

local _, ns = ...

local Whispers = ns:NewModule("Whispers")

local KEEP_SECONDS = 600 -- after that they have found another group, or are somewhere else. A guess
local MAX_WHISPERS = 8 -- what fits under a group without hiding the game

local ANSWER_SECONDS = 5 -- what a /who can take. The game does not say when it will not answer. A guess

local NONE = {}

local whispers = {} -- { key, class, level, area, areaTime, writtenTime }, the last one who wrote first
local searchTime -- when the finder answered, as of GetTime
local asked -- the one that the player has asked for, until the game answers. Or nil
local answerTimer

--------------------------------------------------------------------------------
-- Who wrote
--------------------------------------------------------------------------------

local function Find(key)
    for i, whisper in ipairs(whispers) do
        if whisper.key == key then
            return i, whisper
        end
    end
end

local function Forget(key)
    local i = Find(key)
    if i then
        table.remove(whispers, i)
        ns:SendMessage(ns.MESSAGES.WHISPERS_CHANGED)
    end
end

--- Takes away who wrote too long ago. They are in order, so those are the last ones.
local function ForgetOld()
    local count = #whispers
    while whispers[1] and GetTime() - whispers[#whispers].writtenTime >= KEEP_SECONDS do
        table.remove(whispers)
    end
    if #whispers < count then
        ns:SendMessage(ns.MESSAGES.WHISPERS_CHANGED)
    end
end

local function SetArea(whisper, area, time)
    whisper.area, whisper.areaTime, whisper.place = area, time, nil
end

--- Notes where who wrote is, of the ones who have a listing in the finder.
local function ReadFinder()
    if not searchTime then
        return
    end
    for _, result in ipairs(ns.Client:GetListings()) do
        local _, whisper = Find(ns.Names:GetKey(ns.Client:GetListingLeader(result)))
        local leader = whisper and select(2, ns.Client:GetListing(result))
        if leader and leader.area then
            SetArea(whisper, leader.area, searchTime)
        end
    end
end

--- Returns whether the player looks for people for a dungeon, and wants the list: only then it matters who writes.
local function IsLooking()
    local count = ns.Roster:GetGroupSize()
    if not ns.Options:Get("showsWhispers") then
        return false
    elseif not ns.Destination:GetActivity() or count >= ns.Roster.GROUP_SIZE then
        return false
    end
    return C_LFGList.GetActiveEntryInfo() ~= nil or count > 0 and ns.Client:IsLeader("player")
end

local function IsInGroup(key)
    for _, member in ipairs(ns.Roster.members) do
        if member.key == key then
            return true
        end
    end
    return false
end

local function Hear(key, guid)
    local i, whisper = Find(key)
    if i then
        table.remove(whispers, i)
    end
    whisper = whisper or { key = key }
    local class, level = ns.Client:GetWriter(guid)
    whisper.class, whisper.level = class or whisper.class, level or whisper.level
    whisper.writtenTime, whisper.place = GetTime(), nil
    table.insert(whispers, 1, whisper)
    whispers[MAX_WHISPERS + 1] = nil
    ReadFinder()
    C_Timer.NewTicker(KEEP_SECONDS, ForgetOld, 1)
    ns:SendMessage(ns.MESSAGES.WHISPERS_CHANGED)
end

--------------------------------------------------------------------------------
-- Where they are
--------------------------------------------------------------------------------

local function StopWaiting()
    if asked then
        answerTimer:Cancel()
        asked = nil
        ns:SendMessage(ns.MESSAGES.WHISPERS_CHANGED)
    end
end

--- Asks the game where somebody who wrote is, with a /who. Nothing while another answer is on its way.
--- Only for a click of the player: the game refuses it out of one, and the addon promises it.
--- @param whisper table one of Whispers:GetAll
function Whispers:Ask(whisper)
    if asked then
        return
    end
    asked = whisper
    answerTimer = C_Timer.NewTicker(ANSWER_SECONDS, StopWaiting, 1)
    local name = C_NameUtil.ReplaceSurnameSeparatorWithLinkSeparator(whisper.key)
    C_FriendList.SendWho(WHO_TAG_EXACT .. name, Enum.SocialWhoOrigin.Item) -- as the game does for a name in the chat
    ns:SendMessage(ns.MESSAGES.WHISPERS_CHANGED)
end

--- The same for the first one who nobody knows where they are, if there is any. Also only for a click.
function Whispers:AskNext()
    for _, whisper in ipairs(self:GetAll()) do
        if not self:GetPlace(whisper) then
            self:Ask(whisper)
            return
        end
    end
end

--- The one that the player has asked for, while the game has not answered.
--- @return table|nil whisper
function Whispers:GetAsked()
    return asked
end

--- Notes what a /who says of somebody, whoever asked.
local function ReadAnswer(name, area)
    local _, whisper = Find(ns.Names:GetKey(name))
    if not whisper or not area then
        return
    end
    SetArea(whisper, area, GetTime())
    if whisper == asked then
        StopWaiting()
    else
        ns:SendMessage(ns.MESSAGES.WHISPERS_CHANGED)
    end
end

ns:RegisterEvent("CHAT_MSG_SYSTEM", function(_, text)
    if whispers[1] then
        ReadAnswer(ns.Client:ReadWhoLine(text))
    end
end)

ns:RegisterEvent("WHO_LIST_UPDATE", function()
    for _, player in ipairs(whispers[1] and ns.Client:GetWhoResults() or NONE) do
        ReadAnswer(player.name, player.area)
    end
end)

--------------------------------------------------------------------------------
-- What the others ask
--------------------------------------------------------------------------------

--- Who wrote to the player in the last minutes, the last one first. Nobody while they do not look for people.
--- @return table[] whispers { key, class, level, area, areaTime }: any but the key can be nil. The time is the one of
---   GetTime when the area was read
function Whispers:GetAll()
    return IsLooking() and whispers or NONE
end

--- Where somebody who wrote is, and how long they need to reach the dungeon of the player, or else the player.
--- @param whisper table one of Whispers:GetAll
--- @return table|nil place see Listings:Locate
function Whispers:GetPlace(whisper)
    local goal = ns.Destination.isToPlayer and ns.Estimate:GetPlayerGoal() or nil
    if not whisper.place or whisper.goal ~= goal then
        whisper.goal = goal
        whisper.place = ns.Listings:Locate(whisper, { ns.Destination:GetActivity() }, goal)
    end
    return whisper.place
end

--- How long somebody who wrote needs to reach the player. Nil if it is not known.
--- @param whisper table one of Whispers:GetAll
--- @return table|nil range see Listings:Locate
function Whispers:GetRangeToPlayer(whisper)
    return ns.Listings:GetRange(whisper, ns.Estimate:GetPlayerGoal())
end

ns:RegisterEvent("CHAT_MSG_WHISPER", function(_, _, sender, ...)
    local guid = select(10, ...)
    local key = ns.Names:GetKey(sender)
    if key and IsLooking() and not IsInGroup(key) then
        Hear(key, guid)
    end
end)

ns:RegisterEvent("LFG_LIST_SEARCH_RESULTS_RECEIVED", function()
    searchTime = GetTime()
    if whispers[1] then
        ReadFinder()
        ns:SendMessage(ns.MESSAGES.WHISPERS_CHANGED)
    end
end)

ns:RegisterEvent("LFG_LIST_ACTIVE_ENTRY_UPDATE", function() -- the list goes away with the listing, and comes back
    if whispers[1] then
        ns:SendMessage(ns.MESSAGES.WHISPERS_CHANGED)
    end
end)

ns:RegisterMessage(ns.MESSAGES.MEMBER_JOINED, function(_, member)
    Forget(member.key)
end)

ns:RegisterMessage(ns.MESSAGES.DESTINATION_CHANGED, function()
    for _, whisper in ipairs(whispers) do
        whisper.place = nil
    end
end)
