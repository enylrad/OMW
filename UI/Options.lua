--[[----------------------------------------------------------------------------
    OMW? - The page of the options
    In Options > AddOns of the game, which draws it with its own controls and
    gives it its button for the defaults. What each option does is in the module
    that asks for it: see Core/Options.lua.
------------------------------------------------------------------------------]]

local _, ns = ...
local L = ns.L

local Page = ns:NewModule("OptionsPage")

local TITLE = "OMW?"
local PREFIX = "OMWParty_" -- the game wants a name for each setting that no other addon has
local RELOAD = "OMWPARTY_RELOAD" -- and for each window

local function DescribePercent(value)
    return L["OPTION_PERCENT"]:format(value)
end

--- Each language says its own name, for who does not understand the one that is there.
local function ListLanguages()
    local list = Settings.CreateControlTextContainer()
    list:Add(ns.Options.GAME_LANGUAGE, L["OPTION_LANGUAGE_GAME"])
    for _, locale in ipairs(ns.Options.LANGUAGES) do
        list:Add(locale, ns.Locales[locale]["LANGUAGE_NAME"])
    end
    return list:GetData()
end

local function ListAsking()
    local list = Settings.CreateControlTextContainer()
    list:Add(false, L["OPTION_ASK_BUTTON"])
    list:Add(true, L["OPTION_ASK_CLICK"])
    return list:GetData()
end

local function ListArrowSizes()
    local list = Settings.CreateControlTextContainer()
    for _, size in ipairs(ns.Options.ARROW_SIZES) do
        list:Add(size, L["OPTION_ARROW_" .. size])
    end
    return list:GetData()
end

local function ListGearWarnings()
    local list = Settings.CreateControlTextContainer()
    for _, percent in ipairs(ns.Options.GEAR_WARNINGS) do
        local isOnlyBroken = percent == ns.Options.ONLY_BROKEN
        list:Add(percent, isOnlyBroken and L["OPTION_GEAR_BROKEN"] or L["OPTION_GEAR_FROM"]:format(percent))
    end
    return list:GetData()
end

--- Makes the setting of the game that reads and changes one of the addon.
local function Register(category, name, text, default, get, set)
    return Settings.RegisterProxySetting(category, PREFIX .. name, type(default), text, default, get, set)
end

local function RegisterOption(category, name, text)
    return Register(category, name, text, ns.Options.DEFAULTS[name], function()
        return ns.Options:Get(name)
    end, function(value)
        ns.Options:Set(name, value)
    end)
end

--- The panel changes its language at once, but the game keeps the names of the lines of this page as they were given.
--- To change them the interface has to load again: a window of the game offers it, and goes away if the player chooses
--- again the language that the page has.
local function OfferReload()
    if ns.Options:Get("language") == Page.language then
        StaticPopup_Hide(RELOAD)
        return
    end
    StaticPopup_AddDefinition(RELOAD, { -- each time, because its texts are in the language that was just chosen
        text = L["RELOAD_TEXT"],
        button1 = L["RELOAD_NOW"],
        button2 = L["RELOAD_LATER"],
        OnAccept = function()
            ReloadUI()
        end,
        timeout = 0, -- it does not go away by itself
        whileDead = true,
        hideOnEscape = true,
    })
    StaticPopup_Show(RELOAD)
end

ns:RegisterMessage(ns.MESSAGES.OPTION_CHANGED, function(_, name)
    if name == "language" then
        OfferReload()
    end
end)

function Page:OnLogin()
    self.language = ns.Options:Get("language")
    local category, layout = Settings.RegisterVerticalLayoutCategory(TITLE)
    local function AddHeader(text)
        layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(text))
    end
    local function AddCheckbox(name, text)
        Settings.CreateCheckbox(category, RegisterOption(category, name, text))
    end

    AddHeader(L["OPTIONS_LANGUAGE"])
    Settings.CreateDropdown(category, RegisterOption(category, "language", L["OPTION_LANGUAGE"]), ListLanguages)

    AddHeader(L["OPTIONS_PANEL"])
    AddCheckbox("opensForDungeon", L["OPTION_OPENS_FOR_DUNGEON"])
    AddCheckbox("opensWithFinder", L["OPTION_OPENS_WITH_FINDER"])
    AddCheckbox("closesWhenArrived", L["OPTION_CLOSES_WHEN_ARRIVED"])
    local size = Settings.CreateSliderOptions(ns.Options.MIN_SCALE, ns.Options.MAX_SCALE, ns.Options.SCALE_STEP)
    size:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, DescribePercent)
    Settings.CreateSlider(category, RegisterOption(category, "scale", L["OPTION_SCALE"]), size)

    AddHeader(L["OPTIONS_ARROW"])
    AddCheckbox("showsArrow", L["OPTION_ARROW"])
    Settings.CreateDropdown(category, RegisterOption(category, "arrowSize", L["OPTION_ARROW_SIZE"]), ListArrowSizes)

    AddHeader(L["OPTIONS_INVITE"])
    AddCheckbox("showsInFinder", L["OPTION_SHOWS_IN_FINDER"])
    AddCheckbox("showsWhispers", L["OPTION_SHOWS_WHISPERS"])
    Settings.CreateDropdown(category, RegisterOption(category, "asksWithAnyClick", L["OPTION_ASK"]), ListAsking)

    AddHeader(L["OPTIONS_GROUP"])
    AddCheckbox("sharesWithGroup", L["OPTION_SHARES"])
    Settings.CreateDropdown(category, RegisterOption(category, "gearWarning", L["OPTION_GEAR"]), ListGearWarnings)

    AddHeader(L["OPTIONS_HELP"])
    local log = Register(category, "debug", L["OPTION_DEBUG"], false, function()
        return ns.Trace:IsOn()
    end, function(isOn)
        ns.Trace:SetOn(isOn)
    end)
    Settings.CreateCheckbox(category, log)

    Settings.RegisterAddOnCategory(category)
end
