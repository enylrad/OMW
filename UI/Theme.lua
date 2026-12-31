--[[----------------------------------------------------------------------------
    OMW? - Theme
    The looks that the interface shares. The art is the one of the windows of the
    game, asked for by the same names, so it is the one that WoW: Forever draws.
------------------------------------------------------------------------------]]

local _, ns = ...

ns.Theme = {
    -- Pieces of the game.
    WINDOW = "DefaultPanelBaseTemplate", -- the frame and the bar with the title
    CLOSE_BUTTON = "UIPanelCloseButtonNoScripts",
    SIZE_BUTTON = "MaximizeMinimizeButtonFrameTemplate", -- two buttons in one place, to make a window bigger or smaller
    TAB = "LargeSideTabButtonTemplate", -- at the right of a window
    BUTTON = "UIPanelButtonTemplate", -- the red one
    LEATHER = "UI-Character-Info-General-BG", -- what is behind a window
    PLAQUE = "UI-Character-Info-Title", -- the heading of a part of a window
    STRIPE = "UI-Character-Info-Line-Bounce", -- behind one of every two lines
    DIVIDER = "UI-Character-Info-ScrollLine",
    ARROW = "common-dropdown-c-button-hover-arrow", -- of what opens a list
    CHECK = "common-dropdown-icon-checkmark-yellow",

    ICON = [[Interface\AddOns\OMW\Media\Icon]], -- of the addon

    -- What the button of the pin has inside, out and in, one beside the other. It covers the X of a close button.
    PIN = [[Interface\AddOns\OMW\Media\Pin]],
    PIN_WIDTH = 24,
    PIN_HEIGHT = 21,

    -- What each one is doing, in one image of so many icons by so many: the row and the column of each state.
    STATE_ICONS = [[Interface\AddOns\OMW\Media\States]],
    STATE_ICONS_SIDE = 4,
    STATE_ICON_CELLS = {
        ON_THE_WAY = { 1, 1 },
        MOVING = { 1, 2 },
        STOPPED = { 1, 3 },
        ELSEWHERE = { 1, 4 },
        FLYING = { 2, 1 },
        AT_FLIGHT_MASTER = { 2, 2 },
        ON_BOAT = { 2, 3 },
        AT_DOCK = { 2, 4 },
        ON_ZEPPELIN = { 3, 1 },
        AT_ZEPPELIN = { 3, 2 },
        AT_DOOR = { 3, 3 },
        AT_STONE = { 3, 3 },
        INSIDE = { 3, 4 },
        MAYBE_INSIDE = { 3, 4 },
        DEAD = { 4, 1 },
        OFFLINE = { 4, 2 },
        NO_DATA = { 4, 3 },
        TELEPORTING = { 4, 4 },
    },

    -- The arrow of the way, in amber and in green, one beside the other. It points up. The game shrinks it badly,
    -- so it is about as big as it is drawn.
    GUIDE_ARROW = [[Interface\AddOns\OMW\Media\Arrow]],
    GUIDE_ARROW_BIG = [[Interface\AddOns\OMW\Media\ArrowBig]],

    -- What the destination is, in white and one beside the other, in an image as wide as so many.
    KINDS = [[Interface\AddOns\OMW\Media\Kinds]],
    KINDS_WIDTH = 8,
    KIND_CELLS = { DUNGEON = 1, CITY = 2, TOWN = 3, PLAYER = 4, NONE = 5 },

    -- What lets the arrow loose, in white.
    LOOSE = [[Interface\AddOns\OMW\Media\Loose]],

    -- Two arrows, down and up, one beside the other and in white: what is received and what is sent.
    LINK = [[Interface\AddOns\OMW\Media\Link]],
    LINK_ON = { 0.44, 0.88, 0.54 },
    LINK_OFF = { 0.42, 0.39, 0.34 },

    -- The sign of the gear in white, whole and broken, one beside the other.
    GEAR = [[Interface\AddOns\OMW\Media\Gear]],
    GEAR_WARNINGS = {
        WORN = { cell = 1, color = { 1, 0.7, 0.28 } },
        BROKEN = { cell = 2, color = { 1, 0.42, 0.37 } },
    },

    HEARTHSTONE = [[Interface\Icons\INV_Misc_Rune_01]], -- of the game, as in the bags
    HEARTHSTONE_COLOR = { 0.49, 0.79, 1 }, -- of the time with it, as of whoever is using one

    -- What the frame of a window leaves for the rest, in from each side.
    WINDOW_LEFT = 6,
    WINDOW_RIGHT = 2,
    WINDOW_TOP = 21,
    WINDOW_BOTTOM = 2,

    PLAQUE_HEIGHT = 44, -- two lines, and what its edges take
    BORDER_WIDTH = 1, -- of what has no frame of the game

    -- Where the windows of the game have their close button, and how big.
    CLOSE_BUTTON_SIZE = 28,
    CLOSE_BUTTON_RISE = 3,

    -- Colors: red, green and blue.
    WHITE = { 1, 1, 1 },
    BLACK = { 0, 0, 0 },
    BRONZE = { 0.54, 0.39, 0.22 }, -- of a border, as the frame of a window
    OLD_GOLD = { 0.79, 0.6, 0.3 }, -- of a button without a frame, as the light edge of the window
    GOLD = { 1, 0.82, 0 },
    MUTED = { 0.63, 0.62, 0.58 }, -- what is not of now, or not known
    PLACE = { 0.49, 0.79, 1 }, -- the name of a zone, where it is alone
    NEARNESS = { -- of who is still to be invited: see Estimate:GetNearness
        SAME_ZONE = { 0.3, 1, 0.42 },
        NEAR = { 0.3, 1, 0.42 },
        FAR = { 1, 0.82, 0 },
        OTHER_CONTINENT = { 1, 0.6, 0.28 },
        ITS_DUNGEON = { 0.3, 1, 0.42 }, -- in the one of their listing
        OTHER_DUNGEON = { 1, 0.6, 0.28 }, -- nobody knows when they will leave
    },
    STATES = {
        OFFLINE = { 0.71, 0.69, 0.65 },
        DEAD = { 1, 0.5, 0.5 },
        INSIDE = { 0.3, 1, 0.42 },
        MAYBE_INSIDE = { 0.3, 1, 0.42 },
        FLYING = { 0.49, 0.79, 1 },
        AT_DOOR = { 0.3, 1, 0.42 },
        AT_STONE = { 0.3, 1, 0.42 },
        NO_DATA = { 0.71, 0.69, 0.65 },
        STOPPED = { 1, 0.7, 0.28 },
        MOVING = { 1, 1, 1 },
        ON_THE_WAY = { 0.55, 0.91, 0.55 },
        ELSEWHERE = { 1, 0.6, 0.48 },
        AT_DOCK = { 0.49, 0.79, 1 },
        AT_ZEPPELIN = { 0.49, 0.79, 1 },
        AT_FLIGHT_MASTER = { 0.49, 0.79, 1 },
        ON_BOAT = { 0.49, 0.79, 1 },
        ON_ZEPPELIN = { 0.49, 0.79, 1 },
        TELEPORTING = { 0.49, 0.79, 1 },
    },
}
