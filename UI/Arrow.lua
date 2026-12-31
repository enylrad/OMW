--[[----------------------------------------------------------------------------
    OMW? - Arrow
    The arrow that points to where the player has to go, lying in front of them as
    if it had thickness. The game cannot draw it so: these are copies of one image,
    one over another, each with its corners where that view has them.
------------------------------------------------------------------------------]]

local _, ns = ...
local Theme = ns.Theme

local Arrow = {}
ns.Arrow = Arrow

local TILT = math.rad(58) -- how much it lies down. Standing up it would be 0
local THICKNESS = 0.13 -- of its size
local MIDDLE = 0.5 -- of its thickness, which is in the middle of its place
local EDGE_COPIES = 10 -- what its thickness is made of
local LOWEST_LEVEL = -8 -- of the sixteen that the game sorts
local EDGE_SHADE = 0.42 -- how light the edge is, from 0 to 1
local SHADOW_ALPHA = 0.5
local BIG_FROM = 90 -- the size from which it needs the bigger image

local ALIGNED = 0.22 -- radians to each side that are still the right way: 13 degrees
local TURN_SPEED = 9 -- how fast it goes after the right angle: in a tenth of a second, more than half of what is left
local SMALLEST_TURN = 0.002 -- radians that nobody would see

-- The corners of a texture as the game numbers them, and where each one is from the center.
local CORNERS = { { -1, 1 }, { -1, -1 }, { 1, 1 }, { 1, -1 } }

local TILTED_HEIGHT, LIFT = math.cos(TILT), math.sin(TILT)

--- Adds a copy of the image.
--- @param height number how high it is over the middle of the arrow, where 1 is its thickness
local function AddCopy(arrow, height)
    local copy = arrow:CreateTexture(nil, "ARTWORK", nil, LOWEST_LEVEL + #arrow.copies) -- each one over the last one
    copy:SetAllPoints()
    copy.height = height
    arrow.copies[#arrow.copies + 1] = copy
    return copy
end

--- Creates an arrow without a place nor a size yet. It is drawn the first time that it is turned.
function Arrow.Create(parent)
    local arrow = CreateFrame("Frame", nil, parent)
    arrow.copies = {}
    local shadow = AddCopy(arrow, -1)
    shadow:SetVertexColor(0, 0, 0)
    shadow:SetAlpha(SHADOW_ALPHA)
    arrow.shadow = shadow
    for i = 1, EDGE_COPIES do
        AddCopy(arrow, (i - 1) / EDGE_COPIES):SetVertexColor(EDGE_SHADE, EDGE_SHADE, EDGE_SHADE)
    end
    arrow.face = AddCopy(arrow, 1)
    return arrow
end

--- Takes its shadow away, for an arrow with nothing under it.
function Arrow.HideShadow(arrow)
    arrow.shadow:Hide()
end

--- @param size number how wide and how high
function Arrow.SetSize(arrow, size)
    arrow:SetSize(size, size)
    arrow.side, arrow.drawn = size, nil
    for _, copy in ipairs(arrow.copies) do
        copy:SetTexture(size > BIG_FROM and Theme.GUIDE_ARROW_BIG or Theme.GUIDE_ARROW)
        copy:SetTexCoord(0, 0.5, 0, 1)
    end
end

--- The same angle, between half a turn to the right and half a turn to the left.
local function ToHalfTurn(angle)
    return math.atan2(math.sin(angle), math.cos(angle))
end

--- Draws it at an angle.
local function Draw(arrow, angle)
    local sin, cos, half = math.sin(angle), math.cos(angle), arrow.side / 2
    local lift = arrow.side * THICKNESS * LIFT
    for index, corner in ipairs(CORNERS) do
        local x, y = corner[1] * half, corner[2] * half
        local offsetX = x * cos - y * sin - x
        local offsetY = (x * sin + y * cos) * TILTED_HEIGHT - y
        for _, copy in ipairs(arrow.copies) do
            copy:SetVertexOffset(index, offsetX, offsetY + (copy.height - MIDDLE) * lift)
        end
    end
    local left = math.abs(angle) < ALIGNED and 0.5 or 0
    arrow.face:SetTexCoord(left, left + 0.5, 0, 1)
    arrow.drawn = angle
end

--- Turns it to an angle, on each frame. It goes after it, and does not jump: the first time it is there at once.
--- @param angle number radians from straight ahead to the left
--- @param elapsed number seconds since the last frame
function Arrow.Turn(arrow, angle, elapsed)
    local before = arrow.angle or angle
    arrow.angle = ToHalfTurn(before + ToHalfTurn(angle - before) * (1 - math.exp(-elapsed * TURN_SPEED)))
    if not arrow.drawn or math.abs(ToHalfTurn(arrow.angle - arrow.drawn)) > SMALLEST_TURN then
        Draw(arrow, arrow.angle)
    end
end

--- Shows it or hides it. After it was hidden, it does not turn from where it was.
function Arrow.SetShown(arrow, isShown)
    arrow:SetShown(isShown)
    if not isShown then
        arrow.angle = nil
    end
end
