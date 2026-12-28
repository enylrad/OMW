local suite = ...
local test, equal, game = suite.test, suite.equal, suite.game

--- Loads the addon with a module that writes down each of its hooks in `calls`.
local function LoadWithWitness(prepare)
    local ns, calls = suite.load(), {}
    if prepare then
        prepare(ns)
    end
    local witness = ns:NewModule("Witness")
    function witness:OnInitialize()
        calls[#calls + 1] = "initialize"
    end
    function witness:OnLogin()
        calls[#calls + 1] = "login"
    end
    return ns, calls
end

local function LogIn()
    game.fire("ADDON_LOADED", "OMW")
    game.fire("PLAYER_LOGIN")
end

test("a module starts with its own addon, and then with the character", function()
    local _, calls = LoadWithWitness()
    game.fire("ADDON_LOADED", "SomethingElse")
    equal(calls, {})
    game.fire("ADDON_LOADED", "OMW")
    equal(calls, { "initialize" })
    game.fire("PLAYER_LOGIN")
    equal(calls, { "initialize", "login" })
end)

test("a module that fails is told to the game and does not stop the next one", function()
    local _, calls = LoadWithWitness(function(ns)
        ns:NewModule("Faulty").OnInitialize = function()
            error("on purpose")
        end
    end)
    LogIn()
    equal(calls, { "initialize", "login" })
    equal(#game.takeErrors(), 1)
end)

test("nothing else starts when a module that the rest needs fails", function()
    local _, calls = LoadWithWitness(function(ns)
        local essential = ns:NewModule("Essential")
        essential.isEssential = true
        essential.OnInitialize = function()
            error("on purpose")
        end
    end)
    LogIn()
    equal(calls, {})
    equal(#game.takeErrors(), 1)
end)

test("every handler of an event hears it with its values, also after one that fails", function()
    local ns, heard = suite.load(), nil
    ns:RegisterEvent("GROUP_JOINED", function()
        error("on purpose")
    end)
    local isRegistered = ns:RegisterEvent("GROUP_JOINED", function(event, category, id)
        heard = { event, category, id }
    end)
    game.fire("GROUP_JOINED", 1, "Party-1")
    equal(isRegistered, true)
    equal(heard, { "GROUP_JOINED", 1, "Party-1" })
    equal(#game.takeErrors(), 1)
end)

test("an event that the client does not know is skipped", function()
    game.unknownEvents.FUTURE_EVENT = true
    local ns = suite.load()
    equal(ns:RegisterEvent("FUTURE_EVENT", function() end), false)
end)

test("the texts follow the language of the game, and English where there is none", function()
    local answers = {
        enUS = "|cff4fc3f7OMW?|r /omwparty opens and closes the panel with your group.",
        esES = "|cff4fc3f7OMW?|r /omwparty abre y cierra el panel con tu grupo.",
        esMX = "|cff4fc3f7OMW?|r /omwparty abre y cierra el panel con tu grupo.",
        frFR = "|cff4fc3f7OMW?|r /omwparty ouvre et ferme le panneau de votre groupe.",
        deDE = "|cff4fc3f7OMW?|r /omwparty öffnet und schließt das Fenster mit Eurer Gruppe.",
        ptBR = "|cff4fc3f7OMW?|r /omwparty abre e fecha o painel com o seu grupo.",
        itIT = "|cff4fc3f7OMW?|r /omwparty apre e chiude il pannello con il tuo gruppo.",
        koKR = "|cff4fc3f7OMW?|r /omwparty opens and closes the panel with your group.",
    }
    for locale, answer in pairs(answers) do
        game.locale, game.chat = locale, {}
        suite.login()
        _G.SlashCmdList.OMW("help")
        equal(game.chat, { answer }, locale)
    end
end)

test("a text that nobody wrote shows its name", function()
    equal(suite.load().L["NOT_WRITTEN"], "NOT_WRITTEN")
end)

test("a message reaches every subscriber with what goes along, also when one fails", function()
    local ns, heard = suite.load(), {}
    local mira = { key = "Mira Sol", isPlayer = false }
    ns:SendMessage(ns.MESSAGES.MEMBER_LEFT, mira) -- nobody of this test listens yet
    ns:RegisterMessage(ns.MESSAGES.MEMBER_LEFT, function()
        error("on purpose")
    end)
    ns:RegisterMessage(ns.MESSAGES.MEMBER_LEFT, function(message, member)
        heard[#heard + 1] = { message, member }
    end)
    ns:SendMessage(ns.MESSAGES.MEMBER_JOINED, mira)
    ns:SendMessage(ns.MESSAGES.MEMBER_LEFT, mira)
    equal(heard, { { "OMW_MEMBER_LEFT", mira } })
    equal(#game.takeErrors(), 1)
end)

test("a message that does not exist is an error", function()
    local ns = suite.load()
    equal(
        pcall(function()
            return ns.MESSAGES.MEMBER_GONE
        end),
        false
    )
end)
