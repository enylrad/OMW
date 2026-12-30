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
local EDGE_COPIES = 6 -- what its thickness is made of. The game sorts sixteen layers at most
local EDGE_SHADE = 0.42 -- how light the edge is, from 0 to 1
local SHADOW_ALPHA = 0.5

local ALIGNED = 0.22 -- radians to each side that are still the right way: 13 degrees
local TURN_SPEED = 9 -- how fast it goes after the right angle: in a tenth of a second, more than half of what is left
local SMALLEST_TURN = 0.002 -- radians that nobody would see

-- The corners of a texture as the game numbers them, and where each one is from the center.
local CORNERS = { { -1, 1 }, { -1, -1 }, { 1, 1 }, { 1, -1 } }

local TILTED_HEIGHT, LIFT = math.cos(TILT), math.sin(TILT)

--- Adds a copy of the image.
--- @param level number the ones with more go over the others
--- @param height number how high it is over the middle of the arrow
local function AddCopy(arrow, level, height)
    local copy = arrow:CreateTexture(nil, "ARTWORK", nil, level)
    copy:SetTexture(Theme.GUIDE_ARROW)
    copy:SetTexCoord(0, 0.5, 0, 1)
    copy:SetAllPoints()
    copy.lift = height * LIFT
    arrow.copies[#arrow.copies + 1] = copy
    return copy
end

--- Creates an arrow without a place yet. It is drawn the first time that it is turned.
--- @param size number how wide and how high
function Arrow.Create(parent, size)
    local arrow = CreateFrame("Frame", nil, parent)
    local thickness = size * THICKNESS
    arrow:SetSize(size, size)
    arrow.half, arrow.copies = size / 2, {}
    local shadow = AddCopy(arrow, 0, -thickness)
    shadow:SetVertexColor(0, 0, 0)
    shadow:SetAlpha(SHADOW_ALPHA)
    for i = 1, EDGE_COPIES do
        AddCopy(arrow, i, thickness * (i - 1) / EDGE_COPIES):SetVertexColor(EDGE_SHADE, EDGE_SHADE, EDGE_SHADE)
    end
    arrow.face = AddCopy(arrow, EDGE_COPIES + 1, thickness)
    return arrow
end

--- The same angle, between half a turn to the right and half a turn to the left.
local function ToHalfTurn(angle)
    return math.atan2(math.sin(angle), math.cos(angle))
end

--- Draws it at an angle.
local function Draw(arrow, angle)
    local sin, cos, half = math.sin(angle), math.cos(angle), arrow.half
    for index, corner in ipairs(CORNERS) do
        local x, y = corner[1] * half, corner[2] * half
        local offsetX = x * cos - y * sin - x
        local offsetY = (x * sin + y * cos) * TILTED_HEIGHT - y
        for _, copy in ipairs(arrow.copies) do
            copy:SetVertexOffset(index, offsetX, offsetY + copy.lift)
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
