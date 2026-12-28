-- OMW? - English texts, the base of every other language.
local _, ns = ...

ns.Locales = ns.Locales or {}
ns.Locales.enUS = {
    COMMAND_HELP = "/omw opens and closes the panel with your group.",

    PANEL_YOU = "You",
    PANEL_COUNT = "%d of %d at the door",
    PANEL_COUNT_INSIDE = "%s, %d inside (not confirmed)",
    PANEL_BLIND = "From here I see no positions",
    PANEL_NO_DESTINATION = "No times until you choose the dungeon",
    PANEL_TO_PLAYER = "I do not know its door: the times are to you",
    PANEL_WAITS = "The panel will be here when you are in a group of up to five.",

    PICKER_CHOOSE = "Choose the dungeon",
    PICKER_AUTOMATIC = "Automatic",
    PICKER_FINDER = "as in the finder",
    PICKER_BY_HAND = "Choose by hand",
    PICKER_LEVELS = "%d-%d",

    STATE_OFFLINE = "offline",
    STATE_DEAD = "dead",
    STATE_INSIDE = "inside (not confirmed)",
    STATE_MAYBE_INSIDE = "maybe inside",
    STATE_FLYING = "flying",
    STATE_FLYING_TO = "flying to %s",
    STATE_AT_DOOR = "at the door",
    STATE_NO_DATA = "no data",
    STATE_STOPPED = "stopped",
    STATE_AT_DOCK = "at the dock",
    STATE_AT_ZEPPELIN = "at the zeppelin tower",
    STATE_AT_FLIGHT_MASTER = "at the flight master",
    STATE_ON_BOAT = "on the boat",
    STATE_ON_ZEPPELIN = "on the zeppelin",
    STATE_FOR_MINUTES = "%s for %d min",
    STATE_MOVING = "moving",
    STATE_WITH_ZONE = "%s, in %s",
    STATE_IN_ZONE = "in %s",
    STATE_WAITING = "...",

    TIME_RANGE = "%d-%d min",
    TIME_AT_LEAST = "%d+ min",

    DEBUG_ON = "The debug log is on. It keeps no names. /omw debug turns it off, and /omw log shows it.",
    DEBUG_OFF = "The debug log is off. /omw log clear forgets what it holds.",
    LOG_COUNT = "Entries in the debug log: %d",
    LOG_CLEARED = "The debug log is empty.",
}
