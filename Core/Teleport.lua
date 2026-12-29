--[[----------------------------------------------------------------------------
    OMW? - Teleport
    Who is using their hearthstone or a teleport, and where it takes them.

    Of the player the game tells the spell when it begins, and the name of the
    place of their inn. The others say it themselves if they have the addon: see
    Share. A place goes between them as its number in the game, so that each one
    reads it in their own language.

    What a class can learn is here too, for whoever wants to know how somebody
    may travel: see Teleport.LEARNED.
------------------------------------------------------------------------------]]

local _, ns = ...

local Teleport = ns:NewModule("Teleport")

local HOME = "HOME" -- the place is the one of the inn of the player

--- The teleports that a class learns: { spell, area, class, level, faction, land, near }.
---   area     the number of the place in the game, from the table AreaTable of the client
---   level    the one to learn it, from the table SpellLevels
---   faction  "Alliance" or "Horde", or nil for both
---   land     the map where it takes them
---   near     what stops where they arrive, see World:FindStop, or nil for any place of the land that World knows. The
---            client does not say where that is, so it is a guess
--- The portals of the mages are not here: they take whoever walks into them.
Teleport.LEARNED = {
    -- Stormwind City
    { spell = 3561, area = 1519, class = "MAGE", level = 20, faction = "Alliance", land = 1453, near = "FLIGHT" },
    -- Ironforge
    { spell = 3562, area = 1537, class = "MAGE", level = 20, faction = "Alliance", land = 1455, near = "FLIGHT" },
    -- Undercity
    { spell = 3563, area = 1497, class = "MAGE", level = 20, faction = "Horde", land = 1458, near = "FLIGHT" },
    -- Darnassus
    { spell = 3565, area = 1657, class = "MAGE", level = 30, faction = "Alliance", land = 1457 },
    -- Thunder Bluff
    { spell = 3566, area = 1638, class = "MAGE", level = 30, faction = "Horde", land = 1456, near = "FLIGHT" },
    -- Orgrimmar
    { spell = 3567, area = 1637, class = "MAGE", level = 20, faction = "Horde", land = 1454, near = "FLIGHT" },
    -- Moonglade
    { spell = 18960, area = 493, class = "DRUID", level = 10, land = 1450, near = "FLIGHT" },
    -- Dalaran
    { spell = 1297659, area = 279, class = "MAGE", level = 50, land = 1416, near = "ZEPPELIN" },
}

-- The spells that take a player somewhere, from the table SpellEffect of the client. The learned ones are added below.
local SPELLS = {
    [8690] = { kind = "HEARTHSTONE", area = HOME },
    [419417] = { kind = "HEARTHSTONE", area = HOME }, -- A Place Very Homelike
    [1315212] = { kind = "HEARTHSTONE", area = HOME }, -- the scarlet one
    [556] = { kind = "TELEPORT", area = HOME }, -- Astral Recall
}

for _, learned in ipairs(Teleport.LEARNED) do
    SPELLS[learned.spell] = { kind = "TELEPORT", area = learned.area }
end

local LAST_AREA = 20000 -- above the highest number of the areas of the game, which is 17707
local LONGEST_SECONDS = 15 -- they take 10, and longer if somebody hits who is using it

local player -- the member of the group, or nil out of one
local started -- the one of SPELLS that the player is using, or nil
local startedAt -- as of GetTime
local homeName, homeArea -- the last inn that was looked for, and its number, or nil

--- The name of a place in the language of the game, or nil.
local function GetAreaName(area)
    if area and area <= LAST_AREA then
        return ns.Client:GetAreaName(area)
    end
end

--- The number of the place of the inn of the player, or nil. The game only gives its name.
local function GetHomeArea()
    local name = ns.Client:GetHome()
    if name ~= homeName then
        homeName, homeArea = name, nil
        for area = 1, name and LAST_AREA or 0 do
            if ns.Client:GetAreaName(area) == name then
                homeArea = area
                break
            end
        end
    end
    return homeArea
end

--- Tells if one that began then can still be going on.
local function IsRecent(moment)
    return GetTime() - moment < LONGEST_SECONDS
end

--- What the player is using now, or nil.
--- @return string|nil kind "HEARTHSTONE" or "TELEPORT"
--- @return number|nil area the number of the place in the game, if it is known
function Teleport:GetStarted()
    if started and IsRecent(startedAt) then
        local area = started.area
        if area == HOME then
            area = GetHomeArea()
        end
        return started.kind, area
    end
end

--- What a member is using now, or nil if they are not or nobody knows.
--- @return string|nil kind "HEARTHSTONE" or "TELEPORT"
--- @return string|nil name of the place where it takes them, in the language of the game
function Teleport:Get(member)
    if member.isPlayer then
        local kind, area = self:GetStarted()
        return kind, GetAreaName(area)
    end
    local kind, area, toldAt = ns.Share:GetTeleport(member)
    if kind and IsRecent(toldAt) and (ns.Sampler:GetJumpTime(member) or 0) <= toldAt then
        return kind, GetAreaName(area)
    end
end

--------------------------------------------------------------------------------
-- What the player casts
--------------------------------------------------------------------------------

ns:RegisterMessage(ns.MESSAGES.MEMBER_JOINED, function(_, member)
    player = member.isPlayer and member or player
end)

ns:RegisterMessage(ns.MESSAGES.MEMBER_LEFT, function(_, member)
    if member.isPlayer then
        player = nil
    end
end)

ns:RegisterEvent("UNIT_SPELLCAST_START", function(_, unit, _, spell)
    if ns.IsSecret(unit) or unit ~= "player" or ns.IsSecret(spell) or not SPELLS[spell] then
        return
    end
    started, startedAt = SPELLS[spell], GetTime()
    ns:SendMessage(ns.MESSAGES.TELEPORT_CHANGED, player)
end)

--- Forgets it when it is over, whether it took them there or not. One that is secret may be it.
local function OnEnd(_, unit, _, spell)
    if not started or ns.IsSecret(unit) or unit ~= "player" then
        return
    elseif ns.IsSecret(spell) or SPELLS[spell] == started then
        started = nil
        ns:SendMessage(ns.MESSAGES.TELEPORT_CHANGED, player)
    end
end

ns:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED", OnEnd)
ns:RegisterEvent("UNIT_SPELLCAST_INTERRUPTED", OnEnd)
ns:RegisterEvent("UNIT_SPELLCAST_STOP", OnEnd)
