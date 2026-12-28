-- OMW? - German texts.
local _, ns = ...

ns.Locales = ns.Locales or {}
ns.Locales.deDE = {
    LANGUAGE_NAME = "Deutsch",

    COMMAND_HELP = "/omwparty öffnet und schließt das Fenster mit Eurer Gruppe.",

    PANEL_YOU = "Ihr",
    PANEL_GROUP = "Gruppe",
    PANEL_COUNT = "%d von %d am Eingang",
    PANEL_COUNT_INSIDE = "%s, %d vielleicht drinnen",
    PANEL_BLIND = "Von hier sehe ich keine Positionen",
    PANEL_TO_PLAYER = "Eingang unbekannt: Zeiten bis zu Euch",
    PANEL_NO_DUNGEON = "Zeiten bis zu Euch",
    PANEL_WAITS = "Das Fenster erscheint, sobald Ihr in einer Gruppe mit bis zu fünf Spielern seid.",
    PANEL_EMPTY = "Noch niemand da. Hier erscheinen Eure Gruppe und wer Euch anflüstert.",

    PIN_IN = "Fenster anheften",
    PIN_OUT = "Fenster lösen",
    PIN_HELP = "Angeheftet bleibt es hier, wenn der Dungeonbrowser geschlossen wird.",

    TAB_HELP = "Wer unterwegs ist und wie lange es noch dauert.",
    TAB_CLICK = "Klicken, um das Fenster zu öffnen oder zu schließen.",

    PICKER_AUTOMATIC = "Automatisch",
    PICKER_FINDER = "wie im Dungeonbrowser",
    PICKER_BY_HAND = "Selbst auswählen",
    PICKER_LEVELS = "%d-%d",

    STATE_OFFLINE = "Offline",
    STATE_DEAD = "Tot",
    STATE_INSIDE = "Drinnen (nicht bestätigt)",
    STATE_MAYBE_INSIDE = "Vielleicht drinnen",
    STATE_FLYING = "Fliegt",
    STATE_FLYING_TO = "Fliegt nach %s",
    STATE_HEARTHSTONE = "Benutzt den Ruhestein",
    STATE_HEARTHSTONE_TO = "Ruhestein nach %s",
    STATE_TELEPORTING = "Teleportation",
    STATE_TELEPORTING_TO = "Teleportation nach %s",
    STATE_AT_DOOR = "Am Eingang",
    STATE_NO_DATA = "Keine Daten",
    STATE_STOPPED = "Steht still",
    STATE_AT_DOCK = "Am Anleger",
    STATE_AT_ZEPPELIN = "Zeppelinturm",
    STATE_AT_FLIGHT_MASTER = "Flugmeister",
    STATE_ON_BOAT = "Auf dem Schiff",
    STATE_ON_ZEPPELIN = "Im Zeppelin",
    STATE_FOR_MINUTES = "%s %d Min.",
    STATE_MOVING = "In Bewegung",
    STATE_ON_THE_WAY = "Unterwegs",
    STATE_ELSEWHERE = "Kommt nicht hierher",
    STATE_WITH_ZONE = "%s, %s",
    STATE_IN_ZONE = "Zone: %s",
    STATE_WAITING = "...",

    HELP_STATE = "Status",
    HELP_ZONE = "Zone",
    HELP_TO_DOOR = "Bis zum Eingang",
    HELP_TO_PLAYER = "Bis zu Euch",
    HELP_IF_THEY_COME = "Bei sofortigem Aufbruch",
    HELP_IF_YOU_GO = "Bei sofortigem Aufbruch",
    HELP_GEAR = "Ausrüstung",
    PANEL_GEAR = "Ausr. %d %%",
    GEAR_LEFT = "%d %%",
    GEAR_BROKEN_ONE = "%s, %d Teil zerbrochen",
    GEAR_BROKEN_MANY = "%s, %d Teile zerbrochen",

    FINDER_ITS_ZONE = "Zone des Dungeons",
    FINDER_YOUR_ZONE = "Eure Zone",
    FINDER_ITS_DUNGEON = "Im Dungeon",
    FINDER_OTHER_DUNGEON = "In anderem Dungeon",

    WHISPER_TITLE = "Haben Euch angeflüstert",
    WHISPER_WHERE = "Wo?",
    WHISPER_ASKING = "Anfrage läuft...",
    WHISPER_NOW = "Gerade eben",
    WHISPER_MINUTES_AGO = "Vor %d Min.",

    HELP_SEEN = "Gesehen",

    TIME_RANGE = "%d-%d Min.",
    TIME_AT_LEAST = "%d+ Min.",

    OPTIONS_LANGUAGE = "Sprache",
    OPTION_LANGUAGE = "Sprache (nach einem /reload)",
    OPTION_LANGUAGE_GAME = "Die des Spiels",

    OPTIONS_PANEL = "Das Fenster",
    OPTION_OPENS_FOR_DUNGEON = "Von selbst öffnen, wenn es zu einem Dungeon geht",
    OPTION_OPENS_WITH_FINDER = "Mit dem Dungeonbrowser öffnen",
    OPTION_CLOSES_WHEN_ARRIVED = "Schließen, wenn alle fünf da sind",
    OPTION_SCALE = "Größe",
    OPTION_PERCENT = "%d %%",

    OPTIONS_INVITE = "Vor dem Einladen",
    OPTION_SHOWS_IN_FINDER = "Zeit und Zone in jeder Zeile des Dungeonbrowsers",
    OPTION_SHOWS_WHISPERS = "Liste derer, die Euch anflüstern",
    OPTION_ASK = "Nachfragen, wo jemand ist, der flüstert",
    OPTION_ASK_BUTTON = "Nur mit „Wo?“",
    OPTION_ASK_CLICK = "Mit jedem Klick auf das Fenster",

    OPTIONS_GROUP = "Eure Gruppe",
    OPTION_SHARES = "Der Gruppe mein Ziel und meine Ausrüstung mitteilen",
    OPTION_GEAR = "Vor abgenutzter Ausrüstung warnen",
    OPTION_GEAR_FROM = "Ab %d %%",
    OPTION_GEAR_BROKEN = "Nur wenn etwas zerbrochen ist",

    OPTIONS_HELP = "Hilfe",
    OPTION_DEBUG = "Protokoll zur Fehlersuche",

    DEBUG_ON = "Das Fehlerprotokoll ist an. Es enthält keine Namen. Aus: /omwparty debug. Anzeigen: /omwparty log.",
    DEBUG_OFF = "Das Fehlerprotokoll ist aus. /omwparty log clear löscht seinen Inhalt.",
    LOG_COUNT = "Einträge im Fehlerprotokoll: %d",
    LOG_CLEARED = "Das Fehlerprotokoll ist leer.",
}
