-- OMW? - French texts.
local _, ns = ...

ns.Locales = ns.Locales or {}
ns.Locales.frFR = {
    LANGUAGE_NAME = "Français",

    COMMAND_HELP = "/omwparty ouvre et ferme le panneau de votre groupe.",

    PANEL_YOU = "Vous",
    PANEL_GROUP = "Groupe",
    PANEL_COUNT = "%d sur %d à l'entrée",
    PANEL_COUNT_INSIDE = "%s, %d peut-être dedans",
    PANEL_BLIND = "D'ici, je ne vois aucune position",
    PANEL_TO_PLAYER = "Entrée inconnue : temps jusqu'à vous",
    PANEL_NO_DUNGEON = "Temps jusqu'à vous",
    PANEL_WAITS = "Le panneau s'affichera quand vous serez dans un groupe de cinq au plus.",
    PANEL_EMPTY = "Personne pour l'instant. Votre groupe et ceux qui vous chuchotent seront ici.",

    PIN_IN = "Épingler le panneau",
    PIN_OUT = "Désépingler le panneau",
    PIN_HELP = "Épinglé, il reste ici quand la recherche de groupe se ferme.",

    TAB_HELP = "Qui est en route, et combien de temps il lui faut.",
    TAB_CLICK = "Cliquez pour ouvrir ou fermer le panneau.",

    PICKER_AUTOMATIC = "Automatique",
    PICKER_FINDER = "celui de la recherche",
    PICKER_BY_HAND = "Choisir à la main",
    PICKER_LEVELS = "%d-%d",

    STATE_OFFLINE = "Hors ligne",
    STATE_DEAD = "Mort",
    STATE_INSIDE = "À l'intérieur (non confirmé)",
    STATE_MAYBE_INSIDE = "Peut-être à l'intérieur",
    STATE_FLYING = "En vol",
    STATE_FLYING_TO = "En vol vers %s",
    STATE_HEARTHSTONE = "Utilise la pierre de foyer",
    STATE_HEARTHSTONE_TO = "Pierre de foyer vers %s",
    STATE_TELEPORTING = "Téléportation",
    STATE_TELEPORTING_TO = "Téléportation vers %s",
    STATE_AT_DOOR = "À l'entrée",
    STATE_NO_DATA = "Aucune donnée",
    STATE_STOPPED = "À l'arrêt",
    STATE_AT_DOCK = "Au quai",
    STATE_AT_ZEPPELIN = "Tour de zeppelin",
    STATE_AT_FLIGHT_MASTER = "Maître de vol",
    STATE_ON_BOAT = "Sur le bateau",
    STATE_ON_ZEPPELIN = "Dans le zeppelin",
    STATE_FOR_MINUTES = "%s %d min",
    STATE_MOVING = "En mouvement",
    STATE_ON_THE_WAY = "En route",
    STATE_ELSEWHERE = "Ne vient pas par ici",
    STATE_WITH_ZONE = "%s, %s",
    STATE_IN_ZONE = "Zone : %s",
    STATE_WAITING = "...",

    HELP_STATE = "État",
    HELP_ZONE = "Zone",
    HELP_TO_DOOR = "Jusqu'à l'entrée",
    HELP_TO_PLAYER = "Jusqu'à vous",
    HELP_IF_THEY_COME = "En venant maintenant",
    HELP_IF_YOU_GO = "En partant maintenant",
    HELP_GEAR = "Équipement",
    PANEL_GEAR = "Équip. %d %%",
    GEAR_LEFT = "%d %%",
    GEAR_BROKEN_ONE = "%s, %d pièce brisée",
    GEAR_BROKEN_MANY = "%s, %d pièces brisées",

    FINDER_ITS_ZONE = "Zone du donjon",
    FINDER_YOUR_ZONE = "Votre zone",
    FINDER_ITS_DUNGEON = "Dans le donjon",
    FINDER_OTHER_DUNGEON = "Dans un autre donjon",

    WHISPER_TITLE = "Vous ont chuchoté",
    WHISPER_WHERE = "Où ?",
    WHISPER_ASKING = "Recherche...",
    WHISPER_NOW = "À l'instant",
    WHISPER_MINUTES_AGO = "Il y a %d min",

    HELP_SEEN = "Vu",

    TIME_RANGE = "%d-%d min",
    TIME_AT_LEAST = "%d+ min",

    OPTIONS_LANGUAGE = "Langue",
    OPTION_LANGUAGE = "Langue (après un /reload)",
    OPTION_LANGUAGE_GAME = "Celle du jeu",

    OPTIONS_PANEL = "Le panneau",
    OPTION_OPENS_FOR_DUNGEON = "L'ouvrir tout seul en allant à un donjon",
    OPTION_OPENS_WITH_FINDER = "L'ouvrir avec la recherche de groupe",
    OPTION_CLOSES_WHEN_ARRIVED = "Le fermer quand vous y êtes tous les cinq",
    OPTION_SCALE = "Taille",
    OPTION_PERCENT = "%d %%",

    OPTIONS_INVITE = "Avant d'inviter",
    OPTION_SHOWS_IN_FINDER = "Temps et zone sur chaque ligne de la recherche",
    OPTION_SHOWS_WHISPERS = "Liste de ceux qui vous chuchotent",
    OPTION_ASK = "Demander où est celui qui chuchote",
    OPTION_ASK_BUTTON = "Seulement avec « Où ? »",
    OPTION_ASK_CLICK = "Avec n'importe quel clic sur le panneau",

    OPTIONS_GROUP = "Votre groupe",
    OPTION_SHARES = "Dire au groupe où je vais et l'état de mon équipement",
    OPTION_GEAR = "Signaler l'équipement usé",
    OPTION_GEAR_FROM = "À partir de %d %%",
    OPTION_GEAR_BROKEN = "Seulement si une pièce est brisée",

    OPTIONS_HELP = "Aide",
    OPTION_DEBUG = "Journal pour trouver les erreurs",

    DEBUG_ON = "Le journal de débogage est activé. Il ne garde aucun nom. Désactiver : /omwparty debug. Afficher : /omwparty log.",
    DEBUG_OFF = "Le journal de débogage est désactivé. /omwparty log clear efface son contenu.",
    LOG_COUNT = "Entrées dans le journal de débogage : %d",
    LOG_CLEARED = "Le journal de débogage est vide.",
}
