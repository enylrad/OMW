--[[----------------------------------------------------------------------------
    OMW? - Bootstrap
    Loaded last. Wires the module lifecycle and the slash command together.
------------------------------------------------------------------------------]]

local ADDON_NAME, ns = ...

ns:RegisterEvent("ADDON_LOADED", function(_, loadedName)
    if loadedName == ADDON_NAME then
        ns:CallModules("OnInitialize")
    end
end)

ns:RegisterEvent("PLAYER_LOGIN", function()
    ns:CallModules("OnLogin")
end)

SLASH_OMW1 = "/omw"
SlashCmdList.OMW = function()
    ns:Print(ns.L["COMMAND_NOTHING_YET"])
end
