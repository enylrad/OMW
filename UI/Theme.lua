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
    LEATHER = "UI-Character-Info-General-BG", -- what is behind a window
    PLAQUE = "UI-Character-Info-Title", -- the heading of a part of a window

    -- What the frame of a window leaves for the rest, in from each side.
    WINDOW_LEFT = 6,
    WINDOW_RIGHT = 2,
    WINDOW_TOP = 21,
    WINDOW_BOTTOM = 2,

    PLAQUE_HEIGHT = 32,

    -- Where the windows of the game have their close button, and how big.
    CLOSE_BUTTON_SIZE = 28,
    CLOSE_BUTTON_RISE = 3,
}
