--[[----------------------------------------------------------------------------
    OMW? - Motion
    Moves the pieces of the interface that go from one way to another in a moment.
    It starts fast and ends slowly.
------------------------------------------------------------------------------]]

local _, ns = ...

local Motion = {}
ns.Motion = Motion

--- Draws a motion on each frame of the game until it ends. Another one on the same frame takes its place.
--- @param frame table what counts the time, and only while it can be seen
--- @param seconds number
--- @param draw function draws it. It gets how much of the way is done, from 0, which is at once, to 1, and how much of
---   the time
function Motion.Play(frame, seconds, draw)
    local passed = 0
    frame:SetScript("OnUpdate", function(_, elapsed)
        passed = math.min(passed + elapsed, seconds)
        if passed == seconds then
            frame:SetScript("OnUpdate", nil)
        end
        local time = passed / seconds
        draw(1 - (1 - time) ^ 3, time)
    end)
    draw(0, 0)
end
