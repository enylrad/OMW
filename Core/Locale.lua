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

local clientLocale = GetLocale()
local baseTexts = ns.Locales[BASE_LOCALE]
local texts = ns.Locales[LOCALE_ALIASES[clientLocale] or clientLocale] or baseTexts

--- Changes the language of the texts that are asked for from now on. The ones that are on the screen stay.
--- @param locale string one of ns.Locales
function ns:UseLanguage(locale)
    texts = ns.Locales[locale]
end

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
