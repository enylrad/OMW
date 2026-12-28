-- OMW? - English texts, the base of every other language.
local _, ns = ...

ns.Locales = ns.Locales or {}
ns.Locales.enUS = {
    LANGUAGE_NAME = "English",

    COMMAND_HELP = "/omwparty opens and closes the panel with your group.",

    PANEL_YOU = "You",
    PANEL_GROUP = "Group",
    PANEL_COUNT = "%d of %d at the door",
    PANEL_COUNT_INSIDE = "%s, %d maybe inside",
    PANEL_BLIND = "From here I see no positions",
    PANEL_TO_PLAYER = "Door not known: times are to you",
    PANEL_NO_DUNGEON = "Times are to you",
    PANEL_WAITS = "The panel will be here when you are in a group of up to five.",
    PANEL_EMPTY = "Nobody yet. Your group and who whispers to you will be here.",

    PIN_IN = "Pin the panel",
    PIN_OUT = "Unpin the panel",
    PIN_HELP = "Pinned, it stays here when the finder closes.",

    TAB_HELP = "Who is on the way, and how long they need.",
    TAB_CLICK = "Click to open or close the panel.",

    PICKER_AUTOMATIC = "Automatic",
    PICKER_FINDER = "as in the finder",
    PICKER_BY_HAND = "Choose by hand",
    PICKER_LEVELS = "%d-%d",

    STATE_OFFLINE = "Offline",
    STATE_DEAD = "Dead",
    STATE_INSIDE = "Inside (not confirmed)",
    STATE_MAYBE_INSIDE = "Maybe inside",
    STATE_FLYING = "Flying",
    STATE_FLYING_TO = "Flying to %s",
    STATE_HEARTHSTONE = "Using the hearthstone",
    STATE_HEARTHSTONE_TO = "Hearthstone to %s",
    STATE_TELEPORTING = "Teleporting",
    STATE_TELEPORTING_TO = "Teleporting to %s",
    STATE_AT_DOOR = "At the door",
    STATE_NO_DATA = "No data",
    STATE_STOPPED = "Stopped",
    STATE_AT_DOCK = "At the dock",
    STATE_AT_ZEPPELIN = "Zeppelin tower",
    STATE_AT_FLIGHT_MASTER = "Flight master",
    STATE_ON_BOAT = "On the boat",
    STATE_ON_ZEPPELIN = "On the zeppelin",
    STATE_FOR_MINUTES = "%s %d min",
    STATE_MOVING = "Moving",
    STATE_ON_THE_WAY = "On the way",
    STATE_ELSEWHERE = "Not coming this way",
    STATE_WITH_ZONE = "%s, %s",
    STATE_IN_ZONE = "In %s",
    STATE_WAITING = "...",

    HELP_STATE = "Status",
    HELP_ZONE = "Zone",
    HELP_TO_DOOR = "To the entrance",
    HELP_TO_PLAYER = "To you",
    HELP_IF_THEY_COME = "If they come now",
    HELP_IF_YOU_GO = "If you go now",
    HELP_GEAR = "Gear",
    PANEL_GEAR = "Gear %d%%",
    GEAR_LEFT = "%d%%",
    GEAR_BROKEN_ONE = "%s, %d broken piece",
    GEAR_BROKEN_MANY = "%s, %d broken pieces",

    FINDER_ITS_ZONE = "Dungeon zone",
    FINDER_YOUR_ZONE = "Your zone",
    FINDER_ITS_DUNGEON = "In the dungeon",
    FINDER_OTHER_DUNGEON = "In another dungeon",

    WHISPER_TITLE = "Whispered you",
    WHISPER_WHERE = "Where?",
    WHISPER_ASKING = "Asking...",
    WHISPER_NOW = "Just now",
    WHISPER_MINUTES_AGO = "%d min ago",

    HELP_SEEN = "Seen",

    TIME_RANGE = "%d-%d min",
    TIME_AT_LEAST = "%d+ min",

    OPTIONS_LANGUAGE = "Language",
    OPTION_LANGUAGE = "Language (after a /reload)",
    OPTION_LANGUAGE_GAME = "The one of the game",

    OPTIONS_PANEL = "The panel",
    OPTION_OPENS_FOR_DUNGEON = "Open it by itself when going to a dungeon",
    OPTION_OPENS_WITH_FINDER = "Open it with the finder",
    OPTION_CLOSES_WHEN_ARRIVED = "Close it when the five of you are there",
    OPTION_SCALE = "Size",
    OPTION_PERCENT = "%d%%",

    OPTIONS_INVITE = "Before inviting",
    OPTION_SHOWS_IN_FINDER = "Time and zone in each row of the finder",
    OPTION_SHOWS_WHISPERS = "List of who whispers to you",
    OPTION_ASK = "Ask where who whispers is",
    OPTION_ASK_BUTTON = 'Only with "Where?"',
    OPTION_ASK_CLICK = "With any click on the panel",

    OPTIONS_GROUP = "Your group",
    OPTION_SHARES = "Tell the group where I go and my gear",
    OPTION_GEAR = "Warn of worn gear",
    OPTION_GEAR_FROM = "From %d%%",
    OPTION_GEAR_BROKEN = "Only if broken",

    OPTIONS_HELP = "Help",
    OPTION_DEBUG = "Log to find faults",

    DEBUG_ON = "The debug log is on. It keeps no names. /omwparty debug turns it off, and /omwparty log shows it.",
    DEBUG_OFF = "The debug log is off. /omwparty log clear forgets what it holds.",
    LOG_COUNT = "Entries in the debug log: %d",
    LOG_CLEARED = "The debug log is empty.",
}
