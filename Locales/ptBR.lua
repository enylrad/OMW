-- OMW? - Portuguese texts, the ones of Brazil: the client has no others.
local _, ns = ...

ns.Locales = ns.Locales or {}
ns.Locales.ptBR = {
    LANGUAGE_NAME = "Português",

    COMMAND_HELP = "/omwparty abre e fecha o painel com o seu grupo.",

    PANEL_YOU = "Você",
    PANEL_GROUP = "Grupo",
    PANEL_COUNT = "%d de %d na entrada",
    PANEL_COUNT_INSIDE = "%s, %d talvez dentro",
    PANEL_BLIND = "Daqui não vejo posições",
    PANEL_TO_PLAYER = "Entrada desconhecida: tempos até você",
    PANEL_NO_DUNGEON = "Tempos até você",
    PANEL_WAITS = "O painel aparecerá quando você estiver em um grupo de até cinco.",
    PANEL_EMPTY = "Ninguém ainda. Seu grupo e quem sussurrar para você aparecerão aqui.",

    PIN_IN = "Fixar o painel",
    PIN_OUT = "Desafixar o painel",
    PIN_HELP = "Fixado, ele fica aqui quando o localizador fecha.",

    TAB_HELP = "Quem está a caminho e quanto tempo falta.",
    TAB_CLICK = "Clique para abrir ou fechar o painel.",

    PICKER_AUTOMATIC = "Automático",
    PICKER_FINDER = "a do localizador",
    PICKER_BY_HAND = "Escolher à mão",
    PICKER_LEVELS = "%d-%d",

    STATE_OFFLINE = "Desconectado",
    STATE_DEAD = "Morto",
    STATE_INSIDE = "Dentro (não confirmado)",
    STATE_MAYBE_INSIDE = "Talvez dentro",
    STATE_FLYING = "Voando",
    STATE_FLYING_TO = "Voando para %s",
    STATE_HEARTHSTONE = "Usando a Pedra de Regresso",
    STATE_HEARTHSTONE_TO = "Pedra de Regresso para %s",
    STATE_TELEPORTING = "Usando um teleporte",
    STATE_TELEPORTING_TO = "Teleporte para %s",
    STATE_AT_DOOR = "Na entrada",
    STATE_NO_DATA = "Sem dados",
    STATE_STOPPED = "Parado",
    STATE_AT_DOCK = "No cais",
    STATE_AT_ZEPPELIN = "Torre do zepelim",
    STATE_AT_FLIGHT_MASTER = "Mestre de voo",
    STATE_ON_BOAT = "No barco",
    STATE_ON_ZEPPELIN = "No zepelim",
    STATE_FOR_MINUTES = "%s %d min",
    STATE_MOVING = "Em movimento",
    STATE_ON_THE_WAY = "A caminho",
    STATE_ELSEWHERE = "Não vem para cá",
    STATE_WITH_ZONE = "%s, %s",
    STATE_IN_ZONE = "Zona: %s",
    STATE_WAITING = "...",

    HELP_STATE = "Status",
    HELP_ZONE = "Zona",
    HELP_TO_DOOR = "Até a entrada",
    HELP_TO_PLAYER = "Até você",
    HELP_IF_THEY_COME = "Se vier agora",
    HELP_IF_YOU_GO = "Se você for agora",
    HELP_GEAR = "Equipamento",
    PANEL_GEAR = "Equip. %d%%",
    GEAR_LEFT = "%d%%",
    GEAR_BROKEN_ONE = "%s, %d peça quebrada",
    GEAR_BROKEN_MANY = "%s, %d peças quebradas",

    FINDER_ITS_ZONE = "Zona da masmorra",
    FINDER_YOUR_ZONE = "Sua zona",
    FINDER_ITS_DUNGEON = "Na masmorra",
    FINDER_OTHER_DUNGEON = "Em outra masmorra",

    WHISPER_TITLE = "Sussurraram para você",
    WHISPER_WHERE = "Onde?",
    WHISPER_ASKING = "Perguntando...",
    WHISPER_NOW = "Agora mesmo",
    WHISPER_MINUTES_AGO = "Há %d min",

    HELP_SEEN = "Visto",

    TIME_RANGE = "%d-%d min",
    TIME_AT_LEAST = "%d+ min",

    OPTIONS_LANGUAGE = "Idioma",
    OPTION_LANGUAGE = "Idioma (após um /reload)",
    OPTION_LANGUAGE_GAME = "O do jogo",

    OPTIONS_PANEL = "O painel",
    OPTION_OPENS_FOR_DUNGEON = "Abrir sozinho ao ir para uma masmorra",
    OPTION_OPENS_WITH_FINDER = "Abrir com o localizador",
    OPTION_CLOSES_WHEN_ARRIVED = "Fechar quando os cinco estiverem lá",
    OPTION_SCALE = "Tamanho",
    OPTION_PERCENT = "%d%%",

    OPTIONS_INVITE = "Antes de convidar",
    OPTION_SHOWS_IN_FINDER = "Tempo e zona em cada linha do localizador",
    OPTION_SHOWS_WHISPERS = "Lista de quem sussurra para você",
    OPTION_ASK = "Perguntar onde está quem sussurra",
    OPTION_ASK_BUTTON = 'Só com "Onde?"',
    OPTION_ASK_CLICK = "Com qualquer clique no painel",

    OPTIONS_GROUP = "Seu grupo",
    OPTION_SHARES = "Dizer ao grupo aonde vou e como está meu equipamento",
    OPTION_GEAR = "Avisar de equipamento gasto",
    OPTION_GEAR_FROM = "A partir de %d%%",
    OPTION_GEAR_BROKEN = "Só se houver algo quebrado",

    OPTIONS_HELP = "Ajuda",
    OPTION_DEBUG = "Registro para encontrar falhas",

    DEBUG_ON = "O registro de depuração está ligado. Não guarda nomes. /omwparty debug o desliga e /omwparty log o mostra.",
    DEBUG_OFF = "O registro de depuração está desligado. /omwparty log clear apaga o que ele contém.",
    LOG_COUNT = "Entradas no registro de depuração: %d",
    LOG_CLEARED = "O registro de depuração está vazio.",
}
