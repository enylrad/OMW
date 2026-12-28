-- OMW? - English texts, the base of every other language.
local _, ns = ...

ns.Locales = ns.Locales or {}
ns.Locales.enUS = {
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

    STATE_OFFLINE = "offline",
    STATE_DEAD = "dead",
    STATE_INSIDE = "inside (not confirmed)",
    STATE_MAYBE_INSIDE = "maybe inside",
    STATE_FLYING = "flying",
    STATE_FLYING_TO = "flying to %s",
    STATE_HEARTHSTONE = "using the hearthstone",
    STATE_HEARTHSTONE_TO = "hearthstone to %s",
    STATE_TELEPORTING = "teleporting",
    STATE_TELEPORTING_TO = "teleporting to %s",
    STATE_AT_DOOR = "at the door",
    STATE_NO_DATA = "no data",
    STATE_STOPPED = "stopped",
    STATE_AT_DOCK = "at the dock",
    STATE_AT_ZEPPELIN = "zeppelin tower",
    STATE_AT_FLIGHT_MASTER = "flight master",
    STATE_ON_BOAT = "on the boat",
    STATE_ON_ZEPPELIN = "on the zeppelin",
    STATE_FOR_MINUTES = "%s %d min",
    STATE_MOVING = "moving",
    STATE_ON_THE_WAY = "on the way",
    STATE_ELSEWHERE = "not coming this way",
    STATE_WITH_ZONE = "%s, %s",
    STATE_IN_ZONE = "in %s",
    STATE_WAITING = "...",

    HELP_STATE = "Status",
    HELP_ZONE = "Zone",
    HELP_TO_DOOR = "To the entrance",
    HELP_TO_PLAYER = "To you",
    HELP_GUESS = "The game does not tell who is inside. It is a guess, from where they were last seen.",
    HELP_OVERDUE = "They have been there longer than it takes to leave.",
    HELP_LANDING = "The game does not tell where they are going, so the time can be much longer.",
    HELP_AT_LEAST = "It can take them much longer, for example without the flights.",
    HELP_LINK = "They have OMW? too. You tell each other where you fly or teleport to.",
    HELP_LINK_UNHEARD = "They have OMW? too, and tell you where they fly or teleport to. What yours says does not reach them, as with a trial account.",
    HELP_RANGE = "We do not know if they have a mount, which flights they know or where their hearthstone is. That is why the time is a range.",

    HELP_ITS_DUNGEON = "They are in the dungeon already.",
    HELP_OTHER_DUNGEON = "They are in another dungeon, and nobody knows for how long.",
    HELP_LISTING = "The zone is the one of your last search: they may have moved. We do not know their mount, their flights or their hearthstone.",

    FINDER_ITS_ZONE = "dungeon zone",
    FINDER_YOUR_ZONE = "your zone",
    FINDER_ITS_DUNGEON = "in the dungeon",
    FINDER_OTHER_DUNGEON = "in another dungeon",

    WHISPER_TITLE = "Whispered you",
    WHISPER_WHERE = "Where?",
    WHISPER_ASKING = "asking...",
    WHISPER_NOW = "just now",
    WHISPER_MINUTES_AGO = "%d min ago",

    HELP_SEEN = "Seen",
    HELP_ASK = "A whisper does not say where they are. The button asks the game, as a /who does.",
    HELP_ASK_AGAIN = "Click to ask the game again where they are.",

    TIME_RANGE = "%d-%d min",
    TIME_AT_LEAST = "%d+ min",

    DEBUG_ON = "The debug log is on. It keeps no names. /omwparty debug turns it off, and /omwparty log shows it.",
    DEBUG_OFF = "The debug log is off. /omwparty log clear forgets what it holds.",
    LOG_COUNT = "Entries in the debug log: %d",
    LOG_CLEARED = "The debug log is empty.",
}
