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

SLASH_OMW1 = "/omwparty" -- not /omw, which is the command of OnMyWay GPS
SlashCmdList.OMW = function(input)
    local word, rest = input:match("^%s*(%S*)%s*(.-)%s*$")
    local command = ns.commands[word]
    if command then
        command(rest)
    else
        ns:Print(ns.L["COMMAND_HELP"])
    end
end
