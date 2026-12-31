--[[----------------------------------------------------------------------------
    The interface of the game, made up: widgets that draw nothing, and keep what
    a player would read or could touch. A test gets it with suite.useInterface().

    A method that is not here is an error, as in the game. When UI/ starts using
    another one, it is added after reading in the source of the client that it
    exists. How anything looks is only seen in the game.
------------------------------------------------------------------------------]]

local game = ...

local FRAMES_PER_SECOND = 60
local TITLE_BUTTONS = { UIPanelCloseButtonNoScripts = true, MaximizeMinimizeButtonFrameTemplate = true }

local interface = {}
local widgets = {} -- in the order they were created

--- Gives a frame what LargeSideTabButtonTemplate brings with it.
local function AddTabPieces(tab)
    tab.Icon = tab:CreateTexture()
    function tab.SetFillToInterior() end
    function tab.SetCustomOnMouseUpHandler(_, handler)
        tab.scripts.OnMouseUp = handler
    end
    function tab.SetChecked(_, isChecked)
        assert(type(isChecked) == "boolean", "SetChecked takes true or false")
        tab.isChecked = isChecked
    end
    tab.scripts.OnLeave = function()
        _G.GameTooltip:Hide()
    end
end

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

--- Gives a frame what MaximizeMinimizeButtonFrameTemplate brings with it: two buttons, and only one is there.
local function AddSizePieces(frame)
    local callbacks = {}
    frame.MaximizeButton, frame.MinimizeButton =
        _G.CreateFrame("Button", nil, frame), _G.CreateFrame("Button", nil, frame)
    local function AddSide(name, button, other)
        frame["SetOn" .. name .. "dCallback"] = function(_, callback)
            callbacks[name] = callback
        end
        frame[name] = function()
            if callbacks[name] then
                callbacks[name](frame)
            end
            button:Hide()
            other:Show()
        end
        button.scripts.OnClick = frame[name]
    end
    AddSide("Maximize", frame.MaximizeButton, frame.MinimizeButton)
    AddSide("Minimize", frame.MinimizeButton, frame.MaximizeButton)
    frame.MaximizeButton:Hide()
end

local function NewWidget(kind, parent)
    local widget = setmetatable({ kind = kind, parent = parent, isShown = true, scripts = {} }, metatable)
    widgets[#widgets + 1] = widget
    return widget
end

-- What only changes how something looks.
for _, name in ipairs({
    "EnableMouse",
    "RegisterForClicks",
    "SetClampRectInsets",
    "CloseMenu",
    "RegisterForDrag",
    "SetAllPoints",
    "SetClampedToScreen",
    "SetColorTexture",
    "SetDesaturated",
    "SetDrawLayer",
    "SetFontObject",
    "SetHeight",
    "SetJustifyH",
    "SetMovable",
    "SetRoundLayoutToNearestPixel",
    "SetWordWrap",
}) do
    methods[name] = function() end
end

local moving -- the window that follows the mouse

function methods.StartMoving(self)
    moving = self
end

function methods.StopMovingOrSizing()
    moving = nil
end

function methods.GetScript(self, script)
    return self.scripts[script]
end

function methods.CreateTexture(self)
    return NewWidget("Texture", self)
end

--- Moves a corner of a texture from where it would be. The game counts them so: top left, bottom left, top right and
--- bottom right.
function methods.SetVertexOffset(self, index, x, y)
    self.corners = self.corners or {}
    self.corners[index] = { x, y }
end

function methods.CreateFontString(self)
    return NewWidget("FontString", self)
end

-- The pieces of a menu are attached, and not created.
methods.AttachTexture = methods.CreateTexture
methods.AttachFontString = methods.CreateFontString

function methods.AttachFrame(self, kind)
    return NewWidget(kind, self)
end

function methods.SetTexture(self, path)
    self.path = path
end

function methods.SetTexCoord(self, ...)
    self.piece = { ... }
end

function methods.SetVertexColor(self, red, green, blue)
    self.color = { red, green, blue }
end

function methods.SetAtlas(self, atlas)
    self.atlas = atlas
end

function methods.SetText(self, text)
    self.text = text
end

methods.SetTextToFit = methods.SetText

function methods.GetEffectiveScale(self)
    return self.scale or 1
end

function methods.SetScale(self, scale)
    self.scale = scale
end

function methods.SetAlpha(self, alpha)
    self.alpha = alpha
end

function methods.SetSize(self, width, height)
    self.size = { width, height }
end

function methods.GetSize(self)
    return unpack(self.size)
end

function methods.SetClipsChildren(self, isClipping)
    self.isClipping = isClipping
end

--- Turns a texture around its middle, so many radians to the left.
function methods.SetRotation(self, angle)
    self.angle = angle
end

function methods.SetWidth(self, width)
    self.width = width
end

function methods.GetWidth()
    return 0
end
methods.GetHeight = methods.GetWidth
methods.GetStringWidth = methods.GetWidth

local LETTER_WIDTH = 8 -- of every one, before it is made smaller

function methods.SetTextScale(self, scale)
    self.textScale = scale
end

function methods.GetUnboundedStringWidth(self)
    return #self.text * LETTER_WIDTH
end

--- Where the middle of something would be if it were as big as a point, which is enough to tell two places apart.
function methods.GetCenter(self)
    local x, y = 0, 0
    while self do
        local numbers = {}
        for _, value in ipairs(self.place or {}) do
            numbers[#numbers + 1] = type(value) == "number" and value or nil
        end
        x, y, self = x + (numbers[1] or 0), y + (numbers[2] or 0), self.parent
    end
    return x, y
end

-- Where anything is on the screen, from its bottom left corner.
function methods.GetLeft()
    return 555
end

function methods.GetTop()
    return 310
end

function methods.SetTextColor(self, red, green, blue)
    self.color = { red, green, blue }
end

function methods.SetPoint(self, ...)
    self.place = { ... }
end

function methods.ClearAllPoints(self)
    self.place = nil
end

function methods.GetPoint(self)
    return unpack(self.place, 1, 5)
end

function methods.SetScript(self, script, handler)
    self.scripts[script] = handler
end

--- Runs a function after the one that the game has there.
function methods.HookScript(self, script, hook)
    local original = self.scripts[script]
    self.scripts[script] = function(...)
        if original then
            original(...)
        end
        hook(...)
    end
end

local function IsVisible(widget)
    while widget do
        if not widget.isShown then
            return false
        end
        widget = widget.parent
    end
    return true
end

methods.IsVisible = IsVisible

function methods.SetEnabled(self, isEnabled)
    assert(type(isEnabled) == "boolean", "SetEnabled takes true or false")
    self.isEnabled = isEnabled
end

function methods.IsShown(self)
    return self.isShown
end

--- Hiding something hides what is inside, and the game tells it to all of them. Showing is only told to itself here.
function methods.SetShown(self, isShown)
    assert(type(isShown) == "boolean", "SetShown takes true or false")
    local hidden = {}
    for _, widget in ipairs(isShown and {} or widgets) do
        if widget.scripts.OnHide and IsVisible(widget) then
            hidden[#hidden + 1] = widget
        end
    end
    local wasShown = self.isShown
    self.isShown = isShown
    if isShown and not wasShown and self.scripts.OnShow then
        self.scripts.OnShow(self)
    end
    for _, widget in ipairs(hidden) do
        if not IsVisible(widget) then
            widget.scripts.OnHide(widget)
        end
    end
end

function methods.Show(self)
    self:SetShown(true)
end

function methods.Hide(self)
    self:SetShown(false)
end

--------------------------------------------------------------------------------
-- Menus: a button of the game that opens a list
--------------------------------------------------------------------------------

--- A menu, or a line with one of its own, that adds its lines to a table.
local function NewMenu(lines)
    local list = { SetMinimumWidth = function() end, SetScrollMode = function() end }
    function list.CreateTitle(_, text)
        lines[#lines + 1] = { text = text }
    end
    function list.CreateButton(_, text, respond, data)
        local line = { text = text, respond = respond, data = data, lines = {} }
        lines[#lines + 1] = line
        local menu = NewMenu(line.lines)
        function menu.AddInitializer(_, initializer)
            local frame = NewWidget("Button")
            frame.highlight, frame.fontString = frame:AttachTexture(), frame:AttachFontString()
            frame.fontString:SetTextToFit(text)
            line.first = #widgets + 1
            initializer(frame)
            line.last = #widgets
            frame:Hide()
        end
        return menu
    end
    return list
end

--- Makes the menu again, as the game does each time that it opens.
local function BuildMenu(button)
    local lines = {}
    button.generator(button, NewMenu(lines))
    return lines
end

function methods.SetupMenu(self, generator)
    self.generator = generator
    BuildMenu(self)
end

_G.DropdownButtonMixin = { Event = { OnMenuOpen = "OnMenuOpen", OnMenuClose = "OnMenuClose" } }

function methods.RegisterCallback(self, event, callback, owner)
    self.callbacks = self.callbacks or {}
    self.callbacks[event] = function()
        callback(owner)
    end
end

--- What a menu of the game is told: the button that opened it, or nil if it is beside a line of another one.
function methods.GetOwnerRegion(self)
    return self.owner
end

local contextMenu = {} -- the lines of the one that the right button opened

--- What MinimalSliderWithSteppersTemplate does, in a menu. The game tells the owner first, and then the value.
local function NewSlider()
    local slider, callbacks = {}, {}
    function slider.Init(_, value, min, max, steps, formatters)
        slider.min, slider.max, slider.step = min, max, (max - min) / steps
        slider.text = formatters[_G.MinimalSliderWithSteppersMixin.Label.Top](value)
        slider.describe = formatters[_G.MinimalSliderWithSteppersMixin.Label.Top]
    end
    function slider.RegisterCallback(_, event, callback, owner)
        callbacks[event] = function(value)
            callback(owner, value)
        end
    end
    function slider.UnregisterCallback(_, event)
        callbacks[event] = nil
    end
    function slider.Release() end
    function slider.drag(value)
        assert(value >= slider.min and value <= slider.max and value % slider.step == 0, "the slider has no such value")
        slider.text = slider.describe(value)
        callbacks[_G.MinimalSliderWithSteppersMixin.Event.OnValueChanged](value)
    end
    return slider
end

_G.MenuUtil = {
    CreateContextMenu = function(owner, generator)
        assert(IsVisible(owner), "a menu belongs to something on the screen")
        contextMenu = {}
        generator(owner, {
            CreateCheckbox = function(_, text, isSelected, setSelected)
                contextMenu[#contextMenu + 1] = { text = text, isSelected = isSelected, respond = setSelected }
            end,
            CreateButton = function(_, text, respond)
                contextMenu[#contextMenu + 1] = { text = text, respond = respond }
            end,
            CreateTemplate = function(_, template)
                assert(template == "MinimalSliderWithSteppersTemplate", "the menu knows no other")
                local slider = NewSlider()
                contextMenu[#contextMenu + 1] = slider
                return {
                    AddInitializer = function(_, initializer)
                        initializer(slider)
                    end,
                    AddResetter = function(_, resetter)
                        assert(type(resetter) == "function")
                    end,
                }
            end,
        })
    end,
}

--- What the menu of the right button says, a text for each line. "*" is the one with the check.
function interface.readMenu()
    local texts = {}
    for i, line in ipairs(contextMenu) do
        texts[i] = (line.isSelected and line.isSelected() and "* " or "") .. line.text
    end
    return texts
end

--- Drags the slider of that menu to a value.
function interface.dragMenuSlider(value)
    for _, line in ipairs(contextMenu) do
        if line.drag then
            line.drag(value)
            return
        end
    end
    error("the menu has no slider")
end

--- Clicks the line of that menu that says this.
function interface.clickMenu(text)
    for _, line in ipairs(contextMenu) do
        if line.text == text then
            line.respond()
            return
        end
    end
    error("the menu has no " .. text)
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
    frame.template = template
    local holder = frame
    for _, name in ipairs(TEMPLATE_TEXTS[template] or {}) do
        holder[name] = NewWidget("FontString", holder)
        holder = holder[name]
    end
    if template == "LargeSideTabButtonTemplate" then
        AddTabPieces(frame)
        interface.finderTab = frame
    elseif template == "MaximizeMinimizeButtonFrameTemplate" then
        AddSizePieces(frame)
        interface.sizeButton = frame
    end
    return frame
end

_G.UIParent = NewWidget("Frame")
_G.GameFontHighlight = {}

interface.unitsPerPixel = 1 -- as the screen of the player has it
_G.PixelUtil = {
    SetRoundLayoutToNearestPixelRecursively = function() end,
    GetPixelToUIUnitFactor = function()
        return interface.unitsPerPixel
    end,
}

local function NewColor(red, green, blue)
    return {
        GetRGB = function()
            return red, green, blue
        end,
        WrapTextInColorCode = function(_, text)
            local function ToByte(value)
                return math.floor(value * 255 + 0.5)
            end
            return ("|cff%02x%02x%02x%s|r"):format(ToByte(red), ToByte(green), ToByte(blue), text)
        end,
    }
end
_G.CreateColor = NewColor
_G.HIGHLIGHT_FONT_COLOR = NewColor(1, 1, 1)
_G.RAID_CLASS_COLORS = { MAGE = NewColor(0.25, 0.78, 0.92) }

-- The help that the game shows beside what the mouse points at.
local help = {}
_G.GameTooltip = {
    SetOwner = function(_, owner, anchor)
        assert(IsVisible(owner) and anchor, "the help goes beside something on the screen")
        help = { isShown = false, owner = owner }
    end,
    IsOwned = function(_, frame)
        return help.owner == frame
    end,
    SetPoint = function(_, _, frame)
        assert(frame == help.owner, "the help goes beside its owner")
    end,
    SetText = function(_, text)
        help[1] = text
    end,
    AddLine = function(_, text)
        help[#help + 1] = text
    end,
    AddDoubleLine = function(_, left, right)
        help[#help + 1] = left .. " | " .. right
    end,
    Show = function()
        help.isShown = true
    end,
    Hide = function()
        help = {}
    end,
}

--------------------------------------------------------------------------------
-- The player
--------------------------------------------------------------------------------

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

--- How wide a text of the destination is on the screen, once it was made smaller to fit.
function interface.getTextWidth(text)
    for _, widget in ipairs(widgets) do
        if widget.text == text and IsVisible(widget) then
            return widget:GetUnboundedStringWidth() * widget.textScale
        end
    end
end

--- The color of the first visible text that says this.
function interface.getColor(text)
    for _, widget in ipairs(widgets) do
        if widget.text == text and IsVisible(widget) then
            return widget.color
        end
    end
end

--- The piece of the image that is beside this text, from 0 to 1: left, right, top and bottom. Nil without an icon.
function interface.getIcon(text)
    for _, widget in ipairs(widgets) do
        if widget.text == text and IsVisible(widget) then
            local icon = widget.parent.icon
            return icon and icon.isShown and icon.piece or nil
        end
    end
    error("nothing on the screen says " .. text)
end

--- The button of the pin, on the screen.
local function FindPin()
    for _, widget in ipairs(widgets) do
        if widget.path and widget.path:find("Pin$") and IsVisible(widget) then
            return widget.parent, widget
        end
    end
    error("there is no pin on the screen")
end

--- The last copy of the arrow of the way, which is over the others. Nil without it.
local function FindArrow()
    local face
    for _, widget in ipairs(widgets) do
        if widget.path and (widget.path:find("Arrow$") or widget.path:find("ArrowBig$")) and IsVisible(widget) then
            face = widget
        end
    end
    return face
end

--- The button that lets the arrow loose.
local function FindArrowButton()
    for _, widget in ipairs(widgets) do
        if widget.path and widget.path:find("Loose$") and IsVisible(widget) then
            return widget.parent
        end
    end
    error("there is no button for the arrow on the screen")
end

function interface.clickArrowButton()
    local button = FindArrowButton()
    button.scripts.OnClick(button, "LeftButton")
end

--- Returns whether the arrow of the way has a black copy under it.
function interface.hasArrowShadow()
    local arrow = FindArrow().parent
    for _, widget in ipairs(widgets) do
        if widget.parent == arrow and widget.isShown and widget.color and widget.color[1] == 0 then
            return true
        end
    end
    return false
end

--- Takes the mouse over that button.
function interface.pointAtArrowButton()
    local button = FindArrowButton()
    button.scripts.OnEnter(button)
end

--- Clicks the arrow with the right button.
function interface.rightClickArrow()
    local arrow = assert(FindArrow(), "there is no arrow on the screen").parent.parent.parent
    arrow.scripts.OnClick(arrow, "RightButton")
end

--- How big the arrow of the way is, its image, and how far it is from its place while it flies there.
--- @return number size
--- @return string image
--- @return number distance
function interface.measureArrow()
    local face = FindArrow()
    local art = face.parent.parent
    local x, y = unpack(art.place, 4, 5)
    return face.parent.size[1] * art:GetEffectiveScale(), face.path:match("%a+$"), math.abs(x or 0) + math.abs(y or 0)
end

--- Where the arrow of the way points to on the screen, and whether it is the green one. Nil without it.
--- @return string|nil side "up", "left", "down" or "right"
--- @return boolean|nil isGreen
function interface.getArrow()
    local face = FindArrow()
    if not face then
        return nil
    end
    local width, height = unpack(face.parent.size)
    local topLeft, bottomLeft, topRight, bottomRight = unpack(face.corners, 1, 4)
    local x = (topLeft[1] + topRight[1] - bottomLeft[1] - bottomRight[1]) / 2
    local y = height + (topLeft[2] + topRight[2] - bottomLeft[2] - bottomRight[2]) / 2
    assert(math.abs(x) <= width, "the arrow is not bigger than its place")
    local isUpright = math.abs(y) > math.abs(x)
    return isUpright and (y > 0 and "up" or "down") or (x > 0 and "right" or "left"), face.piece[1] == 0.5
end

--- The colors of the arrows beside this name: what is received and what is sent. Nil without them.
function interface.getLink(text)
    for _, widget in ipairs(widgets) do
        if widget.text == text and IsVisible(widget) then
            local received, sent = widget.parent.received, widget.parent.sent
            return received.isShown and sent.isShown and { received.color, sent.color } or nil
        end
    end
end

--- The sign of the worn gear beside this name: where its piece of the image begins, from 0 to 1, and its color. Nil
--- without it.
function interface.getGear(text)
    for _, widget in ipairs(widgets) do
        if widget.text == text and IsVisible(widget) then
            local gear = widget.parent.gear
            return gear.isShown and { gear.piece[1], gear.color } or nil
        end
    end
end

--- Returns whether the icon of the hearthstone is in the line that says this.
function interface.hasStone(text)
    for _, widget in ipairs(widgets) do
        if widget.text == text and IsVisible(widget) then
            return widget.parent.stone.isShown == true
        end
    end
end

function interface.clickPin()
    local button = FindPin()
    button.scripts.OnClick(button, "LeftButton")
end

--- Returns whether the pin looks as if it were in.
function interface.isPinned()
    local _, texture = FindPin()
    return texture.piece[1] > 0
end

--- Takes the mouse over the pin, and gives a function that takes it away.
function interface.pointAtPin()
    local button = FindPin()
    button.scripts.OnEnter(button)
    return function()
        button.scripts.OnLeave(button)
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

--- The line with this text. In the game, what answers to the mouse also keeps its clicks from the window behind.
--- @param script string what it answers to
local function FindLine(text, script)
    for _, widget in ipairs(widgets) do
        local line = widget.text == text and IsVisible(widget) and widget.parent
        if line and line.scripts[script] then
            return line
        end
    end
    error("nothing answers to the mouse at " .. text)
end

--- Takes the mouse over the line with this text, and gives a function that takes it away.
function interface.pointAt(text)
    local line = FindLine(text, "OnEnter")
    line.scripts.OnEnter(line)
    return function()
        line.scripts.OnLeave(line)
    end
end

--- What the help beside the mouse says, a text for each line.
function interface.readHelp()
    return help.isShown and { unpack(help) } or {}
end

--- Clicks the button or the line with this text, if the game lets the player.
function interface.clickOn(text)
    for _, widget in ipairs(widgets) do
        local target = widget.text == text
            and IsVisible(widget)
            and (widget.scripts.OnClick and widget or widget.parent)
        if target and target.scripts.OnClick then
            if target.isEnabled ~= false then
                target.scripts.OnClick(target, "LeftButton")
            end
            return
        end
    end
    error("nothing answers to a click at " .. text)
end

function interface.click()
    local button = FindVisible("OnClick")
    button.scripts.OnClick(button, "LeftButton")
end

local function Drag(widget, ...)
    assert(widget.scripts.OnDragStart, "nothing answers to a drag there")(widget, "LeftButton")
    if moving then
        moving:SetPoint(...)
    end
    widget.scripts.OnDragStop(widget)
end

--- Drags what can be dragged, so that the game places it there.
function interface.drag(...)
    Drag(FindVisible("OnDragStart"), ...)
end

--- The same, with the mouse on the line with this text.
function interface.dragFrom(text, ...)
    Drag(FindLine(text, "OnDragStart"), ...)
end

--- Where the thing that can be dragged is.
function interface.getPlace()
    return FindVisible("OnDragStart").place
end

--- What opens a menu when it is clicked.
local function FindMenuButton()
    for _, widget in ipairs(widgets) do
        if widget.generator and IsVisible(widget) then
            return widget
        end
    end
    error("nothing on the screen opens a menu")
end

local function OpenList()
    local button = FindMenuButton()
    assert(button.menuMixin:GetInset().left and button.menuMixin:GetChildExtentPadding().width)
    return BuildMenu(button)
end

--- Opens the first menu, or the one beside a line of it. As in the game, it takes its looks before its size.
--- @return table menu with a function that measures it, and another one that closes it
function interface.openMenu(isBeside)
    local button, menu = FindMenuButton(), NewWidget("Frame")
    button.menuMixin.Generate(menu)
    menu.owner = not isBeside and button or nil
    menu:SetSize(200, 100)
    button.callbacks.OnMenuOpen()
    return {
        measure = function()
            return { menu.size[1], menu.size[2], menu.alpha, menu.isClipping or false }
        end,
        close = function()
            menu:Hide()
            button.callbacks.OnMenuClose()
        end,
    }
end

--- How much the arrow of what opens the menu is turned, in radians.
function interface.getMenuArrow()
    for _, widget in ipairs(widgets) do
        if widget.angle and widget.parent == FindMenuButton() then
            return widget.angle
        end
    end
end

--- Where a text is over its place, and how much of it is seen, while it comes in.
function interface.measureText(text)
    for _, widget in ipairs(widgets) do
        if widget.text == text and IsVisible(widget) then
            return { widget.parent.place[3] or 0, widget.parent.alpha or 1 }
        end
    end
end

--- The lines of the menu that the player opens, or of the one beside the line that says this.
local function GetLines(menu)
    local lines = OpenList()
    for _, line in ipairs(menu and lines or {}) do
        if line.text == menu then
            return line.lines
        end
    end
    return menu and error("the menu has no " .. menu) or lines
end

--- What the menu that the player opens says, a text for each line. "*" is the one with the check, and ">" one with a
--- menu of its own.
--- @param menu string|nil the line whose menu is read instead
function interface.readList(menu)
    local texts = {}
    for i, line in ipairs(GetLines(menu)) do
        texts[i] = line.text
        for j = line.first or 1, line.last or 0 do
            local piece = widgets[j]
            if piece.text and piece.text ~= "" then
                texts[i] = texts[i] .. " | " .. piece.text
            elseif piece.atlas then
                texts[i] = "* " .. texts[i]
            end
        end
        texts[i] = texts[i] .. (line.lines and #line.lines > 0 and " >" or "")
    end
    return texts
end

--- Opens the menu and clicks the line that says this.
--- @param menu string|nil the line whose menu has it, if it is not in the first one
function interface.choose(text, menu)
    for _, line in ipairs(GetLines(menu)) do
        if line.text == text and line.respond then
            line.respond(line.data)
            return
        end
    end
    error("the list has no " .. text)
end

--------------------------------------------------------------------------------
-- The finder of the game
--------------------------------------------------------------------------------

--- Opens the finder for the first time, which is when the game loads it.
function interface.openFinder()
    local gameHelp = NewWidget("Frame", _G.UIParent)
    gameHelp:Hide()
    _G.LFGBrowseSearchEntryTooltip = gameHelp
    function _G.LFGBrowseSearchEntryTooltip_UpdateAndShow(frame)
        frame:Show()
    end
    function _G.LFGBrowseSearchEntry_Update() end
    _G.LFGParentFrame = NewWidget("Frame", _G.UIParent)
    _G.LFGParentFrame:Hide()
    _G.LFGParentFrame.WhoListingTab = NewWidget("Frame", _G.LFGParentFrame) -- the last one of the game
    game.fire("ADDON_LOADED", "Blizzard_GroupFinder_VanillaStyle")
    _G.LFGParentFrame:Show()
end

--- Clicks the tab of the addon in the finder, with the left button if no other is given.
function interface.clickTab(button)
    assert(IsVisible(interface.finderTab), "the tab is not on the screen")
    interface.finderTab.scripts.OnMouseUp(interface.finderTab, button or "LeftButton", true)
end

--- Shows a listing in a row of the finder, and gives the row. The game uses the same one again for another listing.
function interface.showListing(result, row)
    if not row then
        row = NewWidget("Button", _G.UIParent)
        row.PartyIcon = NewWidget("Texture", row) -- the crown of a group
    end
    row.resultID = result
    _G.LFGBrowseSearchEntry_Update(row)
    return row
end

--- Takes the mouse over a row of the finder, and gives a function that takes it away.
function interface.pointAtListing(row)
    _G.LFGBrowseSearchEntryTooltip_UpdateAndShow(_G.LFGBrowseSearchEntryTooltip, row.resultID)
    return function()
        _G.LFGBrowseSearchEntryTooltip:Hide()
    end
end

--------------------------------------------------------------------------------
-- The options of the game
--------------------------------------------------------------------------------

local page = {} -- the lines of the page of the addon: headers, and settings with the control that each one has
local isPageShown = false

local function AddControl(kind)
    return function(_, setting, options)
        page[#page + 1] = { kind = kind, setting = setting, options = options }
    end
end

function _G.CreateSettingsListSectionHeaderInitializer(text)
    return { text = text }
end

_G.MinimalSliderWithSteppersMixin = { Label = { Right = 2, Top = 3 }, Event = { OnValueChanged = "OnValueChanged" } }
_G.Settings = {
    RegisterVerticalLayoutCategory = function(name)
        return { name = name }, {
            AddInitializer = function(_, header)
                page[#page + 1] = header
            end,
        }
    end,
    RegisterProxySetting = function(_, variable, kind, text, default, get, set)
        assert(variable:find("^OMWParty_"), "the name of a setting is shared with every addon")
        assert(type(default) == kind and type(get()) == kind, "a setting has values of its type")
        return { text = text, default = default, get = get, set = set }
    end,
    RegisterAddOnCategory = function()
        isPageShown = true
    end,
    CreateCheckbox = AddControl("checkbox"),
    CreateSlider = AddControl("slider"),
    CreateDropdown = AddControl("dropdown"),
    CreateSliderOptions = function(min, max, step)
        return {
            min = min,
            max = max,
            step = step,
            SetLabelFormatter = function(options, _, describe)
                options.describe = describe
            end,
        }
    end,
    CreateControlTextContainer = function()
        local choices = {}
        return {
            Add = function(_, value, label)
                choices[#choices + 1] = { value = value, label = label }
            end,
            GetData = function()
                return choices
            end,
        }
    end,
}

local windows, shownWindow = {}, nil -- the small ones of the game, which ask something

function _G.StaticPopup_AddDefinition(name, definition)
    windows[name] = definition
end

function _G.StaticPopup_Show(name)
    shownWindow = assert(windows[name], "there is no window called " .. name)
end

function _G.StaticPopup_Hide(name)
    if shownWindow == windows[name] then
        shownWindow = nil
    end
end

function _G.ReloadUI()
    interface.reloads = (interface.reloads or 0) + 1
end

--- What the small window of the game says, with its buttons, or nil when there is none.
function interface.readWindow()
    return shownWindow and { shownWindow.text, shownWindow.button1, shownWindow.button2 }
end

--- Clicks a button of that window, which goes away.
function interface.clickWindow(text)
    local window = assert(shownWindow, "there is no window")
    shownWindow = nil
    if text == window.button1 then
        window.OnAccept()
    else
        assert(text == window.button2, "there is no button called " .. text)
    end
end

--- What a line of the page says that is chosen.
local function DescribeChoice(line)
    local value = line.setting.get()
    if line.kind == "slider" then
        return line.options.describe(value)
    elseif line.kind == "checkbox" then
        return value and "yes" or "no"
    end
    for _, choice in ipairs(line.options()) do
        if choice.value == value then
            return choice.label
        end
    end
    error("nothing in the list is chosen")
end

--- What the page of the addon says in the options of the game, a text for each line.
function interface.readOptions()
    assert(isPageShown, "the addon has no page in the options")
    local texts = {}
    for _, line in ipairs(page) do
        texts[#texts + 1] = line.setting and line.setting.text .. " | " .. DescribeChoice(line) or line.text
    end
    return texts
end

--- Changes an option there: with true or false, a number for the slider, or the text of what is chosen in a list.
function interface.setOption(text, wanted)
    for _, line in ipairs(page) do
        if line.setting and line.setting.text == text then
            for _, choice in ipairs(line.kind == "dropdown" and line.options() or {}) do
                if choice.label == wanted then
                    wanted = choice.value
                end
            end
            line.setting.set(wanted)
            return
        end
    end
    error("there is no option called " .. text)
end

--- Clicks a line, or the window where nothing answers to a click.
function interface.clickPanel(text)
    local target = text and FindLine(text, "OnMouseUp") or FindVisible("OnDragStart")
    assert(target.scripts.OnMouseUp, "nothing answers to a click there")(target, "LeftButton")
end

--- How many pixels each button of the title takes, and how many the last one sticks out over the window.
function interface.measureTitleButtons()
    local sizes, rise = {}, nil
    for _, widget in ipairs(widgets) do
        if TITLE_BUTTONS[widget.template] then
            sizes[#sizes + 1] = widget.size[1] / interface.unitsPerPixel
            rise = rise or widget.place[3] / interface.unitsPerPixel
        end
    end
    return sizes, rise
end

--- Clicks the button that makes the panel wide or narrow, whichever is there.
function interface.clickSize()
    local button = interface.sizeButton
    button = button.MaximizeButton.isShown and button.MaximizeButton or button.MinimizeButton
    assert(IsVisible(button), "the button is not on the screen")
    button.scripts.OnClick(button)
end

--- Lets the game draw for so long, frame by frame.
function interface.draw(seconds)
    for _ = 1, math.floor(seconds * FRAMES_PER_SECOND + 0.5) do
        for _, widget in ipairs(widgets) do
            if widget.scripts.OnUpdate and IsVisible(widget) then
                widget.scripts.OnUpdate(widget, 1 / FRAMES_PER_SECOND)
            end
        end
    end
end

--- How wide the thing that can be dragged is.
function interface.getWidth()
    return FindVisible("OnDragStart").width
end

--- How big the thing that can be dragged is, where 1 is as the game has it.
function interface.getScale()
    return FindVisible("OnDragStart").scale
end

--- Types a command in the chat.
function interface.type(words)
    game.chat = {}
    _G.SlashCmdList.OMW(words)
end

return interface
