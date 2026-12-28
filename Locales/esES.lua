-- OMW? - Spanish texts, also used for esMX.
local _, ns = ...

ns.Locales = ns.Locales or {}
ns.Locales.esES = {
    COMMAND_HELP = "/omw abre y cierra el panel con tu grupo.",

    PANEL_YOU = "Tú",
    PANEL_COUNT = "%d de %d en la puerta",
    PANEL_COUNT_INSIDE = "%s, %d dentro (sin confirmar)",
    PANEL_BLIND = "Desde aquí no veo posiciones",
    PANEL_NO_DESTINATION = "Sin tiempos hasta que elijas la mazmorra",
    PANEL_TO_PLAYER = "No conozco su puerta: los tiempos son hasta ti",
    PANEL_WAITS = "El panel aparecerá cuando estés en un grupo de hasta cinco.",

    PICKER_CHOOSE = "Elige la mazmorra",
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
    STATE_AT_DOOR = "en la puerta",
    STATE_NO_DATA = "sin datos",
    STATE_STOPPED = "parado",
    STATE_AT_DOCK = "en el muelle",
    STATE_AT_ZEPPELIN = "en la torre del zepelín",
    STATE_AT_FLIGHT_MASTER = "en el maestro de vuelo",
    STATE_ON_BOAT = "en el barco",
    STATE_ON_ZEPPELIN = "en el zepelín",
    STATE_FOR_MINUTES = "%s %d min",
    STATE_MOVING = "en movimiento",
    STATE_WITH_ZONE = "%s, en %s",
    STATE_IN_ZONE = "en %s",
    STATE_WAITING = "...",

    TIME_RANGE = "%d-%d min",
    TIME_AT_LEAST = "%d+ min",

    DEBUG_ON = "Registro de depuración encendido. No guarda nombres. /omw debug lo apaga y /omw log lo enseña.",
    DEBUG_OFF = "Registro de depuración apagado. /omw log clear borra lo que contiene.",
    LOG_COUNT = "Entradas en el registro de depuración: %d",
    LOG_CLEARED = "El registro de depuración está vacío.",
}
