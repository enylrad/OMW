-- OMW? - Italian texts. The words of the game are the ones of Retail: the client of Forever has none in Italian.
local _, ns = ...

ns.Locales = ns.Locales or {}
ns.Locales.itIT = {
    LANGUAGE_NAME = "Italiano",

    COMMAND_HELP = "/omwparty apre e chiude il pannello con il tuo gruppo.",

    PANEL_YOU = "Tu",
    PANEL_GROUP = "Gruppo",
    PANEL_COUNT = "%d di %d all'ingresso",
    PANEL_COUNT_INSIDE = "%s, %d forse dentro",
    PANEL_BLIND = "Da qui non vedo posizioni",
    PANEL_TO_PLAYER = "Ingresso sconosciuto: tempi fino a te",
    PANEL_NO_DUNGEON = "Tempi fino a te",
    PANEL_WAITS = "Il pannello apparirà quando sarai in un gruppo di massimo cinque.",
    PANEL_EMPTY = "Ancora nessuno. Qui appariranno il tuo gruppo e chi ti sussurra.",

    PIN_IN = "Fissa il pannello",
    PIN_OUT = "Sblocca il pannello",
    PIN_HELP = "Fissato, resta qui quando si chiude la ricerca gruppi.",

    TAB_HELP = "Chi è in arrivo e quanto tempo gli serve.",
    TAB_CLICK = "Clicca per aprire o chiudere il pannello.",

    PICKER_AUTOMATIC = "Automatico",
    PICKER_FINDER = "quella della ricerca gruppi",
    PICKER_BY_HAND = "Scegli a mano",
    PICKER_LEVELS = "%d-%d",

    STATE_OFFLINE = "Offline",
    STATE_DEAD = "Morto",
    STATE_INSIDE = "Dentro (non confermato)",
    STATE_MAYBE_INSIDE = "Forse dentro",
    STATE_FLYING = "In volo",
    STATE_FLYING_TO = "In volo verso %s",
    STATE_HEARTHSTONE = "Usa la Pietra del Ritorno",
    STATE_HEARTHSTONE_TO = "Pietra del Ritorno: %s",
    STATE_TELEPORTING = "Teletrasporto",
    STATE_TELEPORTING_TO = "Teletrasporto: %s",
    STATE_AT_DOOR = "All'ingresso",
    STATE_NO_DATA = "Nessun dato",
    STATE_STOPPED = "Fermo",
    STATE_AT_DOCK = "Al molo",
    STATE_AT_ZEPPELIN = "Torre dello zeppelin",
    STATE_AT_FLIGHT_MASTER = "Maestro di Volo",
    STATE_ON_BOAT = "Sulla nave",
    STATE_ON_ZEPPELIN = "Sullo zeppelin",
    STATE_FOR_MINUTES = "%s %d min",
    STATE_MOVING = "In movimento",
    STATE_ON_THE_WAY = "In arrivo",
    STATE_ELSEWHERE = "Non viene da questa parte",
    STATE_WITH_ZONE = "%s, %s",
    STATE_IN_ZONE = "Zona: %s",
    STATE_WAITING = "...",

    HELP_STATE = "Stato",
    HELP_ZONE = "Zona",
    HELP_TO_DOOR = "Fino all'ingresso",
    HELP_TO_PLAYER = "Fino a te",
    HELP_IF_THEY_COME = "Se viene ora",
    HELP_IF_YOU_GO = "Se vai ora",
    HELP_GEAR = "Equipaggiamento",
    PANEL_GEAR = "Equip. %d%%",
    GEAR_LEFT = "%d%%",
    GEAR_BROKEN_ONE = "%s, %d pezzo rotto",
    GEAR_BROKEN_MANY = "%s, %d pezzi rotti",

    FINDER_ITS_ZONE = "Zona della spedizione",
    FINDER_YOUR_ZONE = "La tua zona",
    FINDER_ITS_DUNGEON = "Nella spedizione",
    FINDER_OTHER_DUNGEON = "In un'altra spedizione",

    WHISPER_TITLE = "Ti hanno sussurrato",
    WHISPER_WHERE = "Dove?",
    WHISPER_ASKING = "Richiesta in corso...",
    WHISPER_NOW = "Proprio ora",
    WHISPER_MINUTES_AGO = "%d min fa",

    HELP_SEEN = "Visto",

    TIME_RANGE = "%d-%d min",
    TIME_AT_LEAST = "%d+ min",

    OPTIONS_LANGUAGE = "Lingua",
    OPTION_LANGUAGE = "Lingua (dopo un /reload)",
    OPTION_LANGUAGE_GAME = "Quella del gioco",

    OPTIONS_PANEL = "Il pannello",
    OPTION_OPENS_FOR_DUNGEON = "Aprilo da solo quando si va a una spedizione",
    OPTION_OPENS_WITH_FINDER = "Aprilo con la ricerca gruppi",
    OPTION_CLOSES_WHEN_ARRIVED = "Chiudilo quando siete arrivati tutti e cinque",
    OPTION_SCALE = "Dimensioni",
    OPTION_PERCENT = "%d%%",

    OPTIONS_INVITE = "Prima di invitare",
    OPTION_SHOWS_IN_FINDER = "Tempo e zona in ogni riga della ricerca gruppi",
    OPTION_SHOWS_WHISPERS = "Elenco di chi ti sussurra",
    OPTION_ASK = "Chiedi dov'è chi sussurra",
    OPTION_ASK_BUTTON = 'Solo con "Dove?"',
    OPTION_ASK_CLICK = "Con qualsiasi clic sul pannello",

    OPTIONS_GROUP = "Il tuo gruppo",
    OPTION_SHARES = "Di' al gruppo dove vado e com'è il mio equipaggiamento",
    OPTION_GEAR = "Avvisa dell'equipaggiamento usurato",
    OPTION_GEAR_FROM = "Dal %d%%",
    OPTION_GEAR_BROKEN = "Solo se c'è qualcosa di rotto",

    OPTIONS_HELP = "Aiuto",
    OPTION_DEBUG = "Registro per trovare errori",

    DEBUG_ON = "Il registro di debug è attivo. Non conserva nomi. /omwparty debug lo disattiva e /omwparty log lo mostra.",
    DEBUG_OFF = "Il registro di debug non è attivo. /omwparty log clear cancella quello che contiene.",
    LOG_COUNT = "Voci nel registro di debug: %d",
    LOG_CLEARED = "Il registro di debug è vuoto.",
}
