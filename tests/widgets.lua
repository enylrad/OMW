--[[----------------------------------------------------------------------------
    The interface of the game, made up: widgets that draw nothing, and keep what
    a player would read or could touch. A test gets it with suite.useInterface().

    A method that is not here is an error, as in the game. When UI/ starts using
    another one, it is added after reading in the source of the client that it
    exists. How anything looks is only seen in the game.
------------------------------------------------------------------------------]]

local game = ...

local interface = {}
local widgets = {} -- in the order they were created

-- What a template of the game brings with it: the texts, by the path of their names.
local TEMPLATE_TEXTS = { DefaultPanelBaseTemplate = { "TitleContainer", "TitleText" } }

local methods = {}
local metatable = {
    __index = function(_, name)
        -- The addon starts its own fields in lower case, and asks if they are there.
        if type(name) == "string" and name:match("^%u") then
            return methods[name] or error("the game has no " .. name, 2)
        end
    end,
}

local function NewWidget(kind, parent)
    local widget = setmetatable({ kind = kind, parent = parent, isShown = true, scripts = {} }, metatable)
    widgets[#widgets + 1] = widget
    return widget
end

-- What only changes how something looks.
for _, name in ipairs({
    "EnableMouse",
    "RegisterForDrag",
    "SetAllPoints",
    "SetClampedToScreen",
    "SetFontObject",
    "SetHeight",
    "SetJustifyH",
    "SetMovable",
    "SetSize",
    "SetWidth",
    "SetWordWrap",
    "StartMoving",
    "StopMovingOrSizing",
}) do
    methods[name] = function() end
end

function methods.CreateTexture(self)
    return NewWidget("Texture", self)
end

function methods.CreateFontString(self)
    return NewWidget("FontString", self)
end

function methods.SetAtlas(self, atlas)
    self.atlas = atlas
end

function methods.SetText(self, text)
    self.text = text
end

function methods.SetTextColor(self, red, green, blue)
    self.color = { red, green, blue }
end

function methods.SetPoint(self, ...)
    self.place = { ... }
end

function methods.GetPoint(self)
    return unpack(self.place, 1, 5)
end

function methods.SetScript(self, script, handler)
    self.scripts[script] = handler
end

function methods.SetShown(self, isShown)
    assert(type(isShown) == "boolean", "SetShown takes true or false")
    self.isShown = isShown
end

function methods.Show(self)
    self.isShown = true
end

function methods.Hide(self)
    self.isShown = false
end

--------------------------------------------------------------------------------
-- Globals of the game
--------------------------------------------------------------------------------

local createEventFrame = _G.CreateFrame

function _G.CreateFrame(kind, _, parent, template)
    if not parent then
        return createEventFrame()
    end
    local frame = NewWidget(kind, parent)
    local holder = frame
    for _, name in ipairs(TEMPLATE_TEXTS[template] or {}) do
        holder[name] = NewWidget("FontString", holder)
        holder = holder[name]
    end
    return frame
end

_G.UIParent = NewWidget("Frame")
_G.GameFontHighlight = {}

local function NewColor(red, green, blue)
    return {
        GetRGB = function()
            return red, green, blue
        end,
    }
end
_G.HIGHLIGHT_FONT_COLOR = NewColor(1, 1, 1)
_G.RAID_CLASS_COLORS = { MAGE = NewColor(0.25, 0.78, 0.92) }

--------------------------------------------------------------------------------
-- The player
--------------------------------------------------------------------------------

local function IsVisible(widget)
    while widget do
        if not widget.isShown then
            return false
        end
        widget = widget.parent
    end
    return true
end

--- What can be read on the screen, in the order it was created.
function interface.read()
    local texts = {}
    for _, widget in ipairs(widgets) do
        if widget.text and widget.text ~= "" and IsVisible(widget) then
            texts[#texts + 1] = widget.text
        end
    end
    return texts
end

--- The color of the first visible text that says this.
function interface.getColor(text)
    for _, widget in ipairs(widgets) do
        if widget.text == text and IsVisible(widget) then
            return widget.color
        end
    end
end

--- Returns the first visible widget with a script, such as the button that answers to "OnClick".
local function FindVisible(script)
    for _, widget in ipairs(widgets) do
        if widget.scripts[script] and IsVisible(widget) then
            return widget
        end
    end
    error("nothing on the screen has " .. script)
end

function interface.click()
    local button = FindVisible("OnClick")
    button.scripts.OnClick(button, "LeftButton")
end

--- Drags what can be dragged, so that the game places it there.
function interface.drag(...)
    local frame = FindVisible("OnDragStart")
    frame.scripts.OnDragStart(frame, "LeftButton")
    frame:SetPoint(...)
    frame.scripts.OnDragStop(frame)
end

--- Where the thing that can be dragged is.
function interface.getPlace()
    return FindVisible("OnDragStart").place
end

--- Types a command in the chat.
function interface.type(words)
    game.chat = {}
    _G.SlashCmdList.OMW(words)
end

return interface
