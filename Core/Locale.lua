--[[----------------------------------------------------------------------------
    OMW? - Localization
    Gives the texts in the language of the client, or in the one that the player
    chose, and in English when there is no translation.

    Locale files register their tables in ns.Locales[<code>] before this file
    runs (see the TOC order).
------------------------------------------------------------------------------]]

local _, ns = ...

local BASE_LOCALE = "enUS"

-- Client locales that are served by another table.
local LOCALE_ALIASES = { esMX = "esES" }

local baseTexts = ns.Locales[BASE_LOCALE]
local texts

--- Changes the language of the texts that are asked for from now on. Who has some on the screen writes them again.
--- @param locale string|nil one of ns.Locales, or nil for the one of the client
function ns:UseLanguage(locale)
    locale = locale or GetLocale()
    texts = ns.Locales[LOCALE_ALIASES[locale] or locale] or baseTexts
end

ns:UseLanguage() -- until the options are loaded

--- String lookup table. Missing keys fall back to English, then to the key
--- itself so that a missing translation is visible but never breaks the UI.
ns.L = setmetatable({}, {
    __index = function(_, key)
        return texts[key] or baseTexts[key] or key
    end,
    __newindex = function()
        error("OMW?: the localization table is read-only", 2)
    end,
})
