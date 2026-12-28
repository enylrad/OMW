-- OMW? - Spanish texts, also used for esMX.
local _, ns = ...

ns.Locales = ns.Locales or {}
ns.Locales.esES = {
    LANGUAGE_NAME = "Español",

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

    STATE_OFFLINE = "Desconectado",
    STATE_DEAD = "Muerto",
    STATE_INSIDE = "Dentro (sin confirmar)",
    STATE_MAYBE_INSIDE = "Quizá dentro",
    STATE_FLYING = "Volando",
    STATE_FLYING_TO = "Volando hacia %s",
    STATE_HEARTHSTONE = "Usando la piedra de hogar",
    STATE_HEARTHSTONE_TO = "Piedra de hogar a %s",
    STATE_TELEPORTING = "Usando un teletransporte",
    STATE_TELEPORTING_TO = "Teletransporte a %s",
    STATE_AT_DOOR = "En la puerta",
    STATE_NO_DATA = "Sin datos",
    STATE_STOPPED = "Parado",
    STATE_AT_DOCK = "En el muelle",
    STATE_AT_ZEPPELIN = "Torre del zepelín",
    STATE_AT_FLIGHT_MASTER = "Maestro de vuelo",
    STATE_ON_BOAT = "En el barco",
    STATE_ON_ZEPPELIN = "En el zepelín",
    STATE_FOR_MINUTES = "%s %d min",
    STATE_MOVING = "En movimiento",
    STATE_ON_THE_WAY = "De camino",
    STATE_ELSEWHERE = "No viene hacia aquí",
    STATE_WITH_ZONE = "%s, %s",
    STATE_IN_ZONE = "En %s",
    STATE_WAITING = "...",

    HELP_STATE = "Estado",
    HELP_ZONE = "Zona",
    HELP_TO_DOOR = "A la entrada",
    HELP_TO_PLAYER = "Hasta ti",
    HELP_IF_THEY_COME = "Si viene ya",
    HELP_IF_YOU_GO = "Si vas ya",
    HELP_GEAR = "Equipo",
    PANEL_GEAR = "Equipo %d %%",
    GEAR_LEFT = "%d %%",
    GEAR_BROKEN_ONE = "%s, %d pieza rota",
    GEAR_BROKEN_MANY = "%s, %d piezas rotas",

    FINDER_ITS_ZONE = "Zona de la mazmorra",
    FINDER_YOUR_ZONE = "Tu zona",
    FINDER_ITS_DUNGEON = "En la mazmorra",
    FINDER_OTHER_DUNGEON = "En otra mazmorra",

    WHISPER_TITLE = "Te han susurrado",
    WHISPER_WHERE = "¿Dónde?",
    WHISPER_ASKING = "Preguntando...",
    WHISPER_NOW = "Ahora mismo",
    WHISPER_MINUTES_AGO = "Hace %d min",

    HELP_SEEN = "Visto",

    TIME_RANGE = "%d-%d min",
    TIME_AT_LEAST = "%d+ min",

    OPTIONS_LANGUAGE = "Idioma",
    OPTION_LANGUAGE = "Idioma (tras un /reload)",
    OPTION_LANGUAGE_GAME = "El del juego",

    OPTIONS_PANEL = "El panel",
    OPTION_OPENS_FOR_DUNGEON = "Abrirlo solo al ir a una mazmorra",
    OPTION_OPENS_WITH_FINDER = "Abrirlo con el buscador",
    OPTION_CLOSES_WHEN_ARRIVED = "Cerrarlo solo cuando estéis los cinco",
    OPTION_SCALE = "Tamaño",
    OPTION_PERCENT = "%d %%",

    OPTIONS_INVITE = "Antes de invitar",
    OPTION_SHOWS_IN_FINDER = "Tiempo y zona en cada fila del buscador",
    OPTION_SHOWS_WHISPERS = "Lista de quien te susurra",
    OPTION_ASK = "Preguntar dónde está quien susurra",
    OPTION_ASK_BUTTON = "Solo con «¿Dónde?»",
    OPTION_ASK_CLICK = "Con cualquier clic en el panel",

    OPTIONS_GROUP = "Tu grupo",
    OPTION_SHARES = "Decirle al grupo a dónde voy y mi equipo",
    OPTION_GEAR = "Avisar del equipo gastado",
    OPTION_GEAR_FROM = "Desde el %d %%",
    OPTION_GEAR_BROKEN = "Solo si hay algo roto",

    OPTIONS_HELP = "Ayuda",
    OPTION_DEBUG = "Registro para encontrar fallos",

    DEBUG_ON = "Registro de depuración encendido. No guarda nombres. /omwparty debug lo apaga y /omwparty log lo enseña.",
    DEBUG_OFF = "Registro de depuración apagado. /omwparty log clear borra lo que contiene.",
    LOG_COUNT = "Entradas en el registro de depuración: %d",
    LOG_CLEARED = "El registro de depuración está vacío.",
}
