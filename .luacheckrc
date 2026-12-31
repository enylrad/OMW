-- luacheck configuration: https://luacheck.readthedocs.io/en/stable/config.html
-- Run it with tools/bin/luacheck.exe (installed by tools/setup.ps1) or `npm run lint`.
std = "lua51"
max_line_length = 120

exclude_files = { ".release/", "node_modules/" }

ignore = {
    -- A method that does not use its object still takes it, so that it is called like the others.
    "212/self",
}

-- Globals the addon defines or changes: the slash command and the tables of the game it adds entries to.
globals = {
    "SLASH_OMW1",
    "SlashCmdList",
}

-- What the addon reads from the game. A name that is not here is a typo or a global by accident: add an API to
-- this list in the commit that starts using it, in alphabetical order.
read_globals = {
    "C_AddOnProfiler", "C_ChatInfo", "C_Container", "C_EventUtils", "C_FriendList", "C_Item", "C_LFGList", "C_Map", "C_NameUtil", "C_SpellBook", "C_TaxiMap", "C_Timer", "CreateColor",
    "CreateFrame", "CreateSettingsListSectionHeaderInitializer",
    "DEFAULT_CHAT_FRAME", "DropdownButtonMixin", "Enum", "GameFontHighlight", "GameTooltip", "GetAddOnMemoryUsage", "GetBindLocation", "GetInstanceInfo",
    "GetInventoryItemDurability", "INVSLOT_FIRST_EQUIPPED", "INVSLOT_LAST_EQUIPPED",
    "GetLocale",
    "GetNumGroupMembers", "GetPlayerFacing", "GetPlayerInfoByGUID", "GetRealZoneText", "GetTaxiMapID", "GetTime", "HIGHLIGHT_FONT_COLOR",
    "IsInRaid", "IsMounted", "LFGBrowseFrame", "LFGBrowseSearchEntryTooltip", "LFGParentFrame",
    "MenuUtil", "MinimalSliderWithSteppersMixin", "PixelUtil", "RAID_CLASS_COLORS", "ReloadUI", "Settings",
    "StaticPopup_AddDefinition",
    "StaticPopup_Hide", "StaticPopup_Show", "UIParent",
    "UNKNOWNOBJECT",
    "UnitClass", "UnitExists", "UnitFactionGroup", "UnitGUID", "UnitIsConnected", "UnitIsDeadOrGhost", "UnitIsGroupLeader",
    "UnitLevel", "UnitName", "UnitOnTaxi", "UnitPosition", "UnitRace", "UpdateAddOnMemoryUsage", "WHO_LIST_FORMAT", "WHO_LIST_GUILD_FORMAT", "WHO_TAG_EXACT",
    "geterrorhandler", "hooksecurefunc", "issecretvalue", "tContains", "time",
}

-- Translated texts are one string per line, however long.
files["Locales/"] = { max_line_length = false }

-- Generated, one record per line.
files["Data/"] = { max_line_length = false }
