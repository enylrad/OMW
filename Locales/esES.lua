-- OMW? - Spanish texts, also used for esMX.
local _, ns = ...

ns.Locales = ns.Locales or {}
ns.Locales.esES = {
    COMMAND_HELP = "/omwparty abre y cierra el panel con tu grupo.",

    PANEL_YOU = "Tú",
    PANEL_GROUP = "Grupo",
    PANEL_COUNT = "%d de %d en la puerta",
    PANEL_COUNT_INSIDE = "%s, %d quizá dentro",
    PANEL_BLIND = "Desde aquí no veo posiciones",
    PANEL_TO_PLAYER = "Puerta desconocida: tiempos hasta ti",
    PANEL_NO_DUNGEON = "Tiempos hasta ti",
    PANEL_WAITS = "El panel aparecerá cuando estés en un grupo de hasta cinco.",
    PANEL_EMPTY = "Aún no hay nadie. Aquí saldrán tu grupo y quien te susurre.",

    PIN_IN = "Clavar el panel",
    PIN_OUT = "Soltar el panel",
    PIN_HELP = "Clavado, se queda aquí al cerrar el buscador.",

    TAB_HELP = "Quién viene de camino y cuánto le falta.",
    TAB_CLICK = "Haz clic para abrir o cerrar el panel.",

    PICKER_AUTOMATIC = "Automático",
    PICKER_FINDER = "la del buscador",
    PICKER_BY_HAND = "Elegir a mano",
    PICKER_LEVELS = "%d-%d",

    STATE_OFFLINE = "desconectado",
    STATE_DEAD = "muerto",
    STATE_INSIDE = "dentro (sin confirmar)",
    STATE_MAYBE_INSIDE = "quizá dentro",
    STATE_FLYING = "volando",
    STATE_FLYING_TO = "volando hacia %s",
    STATE_HEARTHSTONE = "usando la piedra de hogar",
    STATE_HEARTHSTONE_TO = "piedra de hogar a %s",
    STATE_TELEPORTING = "usando un teletransporte",
    STATE_TELEPORTING_TO = "teletransporte a %s",
    STATE_AT_DOOR = "en la puerta",
    STATE_NO_DATA = "sin datos",
    STATE_STOPPED = "parado",
    STATE_AT_DOCK = "en el muelle",
    STATE_AT_ZEPPELIN = "torre del zepelín",
    STATE_AT_FLIGHT_MASTER = "maestro de vuelo",
    STATE_ON_BOAT = "en el barco",
    STATE_ON_ZEPPELIN = "en el zepelín",
    STATE_FOR_MINUTES = "%s %d min",
    STATE_MOVING = "en movimiento",
    STATE_ON_THE_WAY = "de camino",
    STATE_ELSEWHERE = "no viene hacia aquí",
    STATE_WITH_ZONE = "%s, %s",
    STATE_IN_ZONE = "en %s",
    STATE_WAITING = "...",

    HELP_STATE = "Estado",
    HELP_ZONE = "Zona",
    HELP_TO_DOOR = "A la entrada",
    HELP_TO_PLAYER = "Hasta ti",
    HELP_GUESS = "El juego no dice quién está dentro. Es una suposición, por dónde se le vio por última vez.",
    HELP_OVERDUE = "Lleva ahí más de lo que se tarda en salir.",
    HELP_LANDING = "El juego no dice a dónde va, así que puede tardar mucho más.",
    HELP_AT_LEAST = "Puede tardar mucho más, por ejemplo si no tiene los vuelos.",
    HELP_LINK = "También tiene OMW?. Os decís a dónde voláis o a dónde os teletransportáis.",
    HELP_LINK_UNHEARD = "También tiene OMW? y te dice a dónde vuela o se teletransporta. Lo que dice el tuyo no le llega, como pasa con una cuenta de prueba.",
    HELP_RANGE = "No sabemos si tiene montura, qué vuelos conoce ni dónde tiene la piedra de hogar. Por eso el tiempo es un rango.",

    HELP_ITS_DUNGEON = "Ya está en la mazmorra.",
    HELP_OTHER_DUNGEON = "Está en otra mazmorra, y no se sabe por cuánto tiempo.",
    HELP_LISTING = "La zona es la de tu última búsqueda: puede haberse movido. No sabemos su montura, sus vuelos ni su piedra de hogar.",

    FINDER_ITS_ZONE = "zona de la mazmorra",
    FINDER_YOUR_ZONE = "tu zona",
    FINDER_ITS_DUNGEON = "en la mazmorra",
    FINDER_OTHER_DUNGEON = "en otra mazmorra",

    WHISPER_TITLE = "Te han susurrado",
    WHISPER_WHERE = "¿Dónde?",
    WHISPER_ASKING = "preguntando...",
    WHISPER_NOW = "ahora mismo",
    WHISPER_MINUTES_AGO = "hace %d min",

    HELP_SEEN = "Visto",
    HELP_ASK = "Un susurro no dice dónde está. El botón se lo pregunta al juego, como hace un /who.",
    HELP_ASK_AGAIN = "Haz clic para volver a preguntar al juego dónde está.",

    TIME_RANGE = "%d-%d min",
    TIME_AT_LEAST = "%d+ min",

    DEBUG_ON = "Registro de depuración encendido. No guarda nombres. /omwparty debug lo apaga y /omwparty log lo enseña.",
    DEBUG_OFF = "Registro de depuración apagado. /omwparty log clear borra lo que contiene.",
    LOG_COUNT = "Entradas en el registro de depuración: %d",
    LOG_CLEARED = "El registro de depuración está vacío.",
}
