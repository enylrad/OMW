--[[----------------------------------------------------------------------------
    OMW? - Cost
    How much of the processor and of the memory the addon takes, as the game
    measures it. It is the same share that the list of addons of the game tells.

    While the debug log is on it is written there now and then, so that it is
    known what it was with a real group. /omwparty log tells it at once.
------------------------------------------------------------------------------]]

local addonName, ns = ...

local Cost = ns:NewModule("Cost")

local WRITE_SECONDS = 300 -- twelve lines an hour, of the thousands that the log keeps

--- What the processor did for the addon since the game was opened, loading included.
--- @return number|nil share in percent, of what the game does without the other addons. Nil if it is not measured
--- @return number|nil peak milliseconds in the worst frame
--- @return number|nil slow frames where the addon took more than 5 milliseconds
--- @return number|nil frozen the same with more than 50
function Cost:GetProcessor()
    local profiler, metrics = C_AddOnProfiler, Enum.AddOnProfilerMetric
    if not profiler or not profiler.IsEnabled() then
        return nil
    end
    local own = profiler.GetAddOnMetric(addonName, metrics.SessionAverageTime)
    local others = profiler.GetOverallMetric(metrics.SessionAverageTime) - own
    local total = profiler.GetApplicationMetric(metrics.SessionAverageTime) - others
    return total > 0 and 100 * own / total or 0,
        profiler.GetAddOnMetric(addonName, metrics.PeakTime),
        profiler.GetAddOnMetric(addonName, metrics.CountTimeOver5Ms),
        profiler.GetAddOnMetric(addonName, metrics.CountTimeOver50Ms)
end

--- Kilobytes that the addon takes. The game counts the ones of every addon to know it, and that may stop it for a
--- moment: only for when the player asks.
--- @return number
function Cost:GetMemory()
    UpdateAddOnMemoryUsage()
    return GetAddOnMemoryUsage(addonName)
end

local function Write()
    if ns.Trace:IsOn() then
        ns.Trace:Write("COST", nil, Cost:GetProcessor())
    end
end

function Cost:OnLogin()
    C_Timer.NewTicker(WRITE_SECONDS, Write)
end
