-- OMW? - English texts, the base of every other language.
local _, ns = ...

ns.Locales = ns.Locales or {}
ns.Locales.enUS = {
    COMMAND_HELP = "/omw opens and closes the panel with your group.",

    PANEL_GROUP = "Group",
    PANEL_WAITS = "The panel will be here when you are in a group of up to five.",

    DEBUG_ON = "The debug log is on. It keeps no names. /omw debug turns it off, and /omw log shows it.",
    DEBUG_OFF = "The debug log is off. /omw log clear forgets what it holds.",
    LOG_COUNT = "Entries in the debug log: %d",
    LOG_CLEARED = "The debug log is empty.",
}
