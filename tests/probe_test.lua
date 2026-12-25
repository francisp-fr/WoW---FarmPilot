-- Lancer depuis la racine : lua5.1 tests/probe_test.lua
package.path = "tests/?.lua;" .. package.path
local mock = require("mock")
local passed, failed = 0, 0

local function test(name, fn)
    local ok, err = xpcall(fn, debug.traceback)
    if ok then
        passed = passed + 1
    else
        failed = failed + 1
        print("ECHEC  " .. name .. "\n" .. err)
    end
end

local function start(options)
    local env = mock.new(options)
    if options and options.setup then options.setup(env.G, env) end
    local ns = env.load("FarmPilotProbe")
    return env, ns, env.G
end

local function status(ns, id, expected)
    local r = ns.store.results[id]
    local actual = r and r.status
    assert(actual == expected, id .. " attendu " .. tostring(expected) .. ", obtenu "
        .. tostring(actual) .. " : " .. tostring(r and r.evidence))
end

local function clean(ns)
    assert(#ns.store.errors == 0, "erreur interne : " .. tostring(ns.store.errors[1]))
end

test("client nu : aucune erreur, rapport produit", function()
    local env, ns = start()
    env.fire("PLAYER_ENTERING_WORLD", true, false)
    env.runTimers()
    env.ticker()
    env.G.SlashCmdList.FARMPILOTPROBE("")
    env.G.SlashCmdList.FARMPILOTPROBE("rapport")
    local report = ns.Report()
    for i = 1, 32 do assert(report:find("H" .. i .. " ;", 1, true), "H" .. i) end
    clean(ns)
end)

test("événement inconnu : signalé, chargement poursuivi", function()
    local _, ns = start({ badEvents = { UNIT_DIED = true } })
    assert(ns.badEvents[1] == "UNIT_DIED")
    assert(ns.Report():find("UNIT_DIED"))
end)

test("H19 : première connexion, reconnexion, perte après reload", function()
    local env, ns, G = start()
    env.fire("PLAYER_ENTERING_WORLD", true, false)
    status(ns, "H19", "INDETERMINE")
    local saved, savedChar = G.FarmPilotProbeDB, G.FarmPilotProbeCharDB

    local env2, ns2 = start({ setup = function(g)
        g.FarmPilotProbeDB, g.FarmPilotProbeCharDB = saved, savedChar
    end })
    env2.fire("PLAYER_ENTERING_WORLD", true, false)
    status(ns2, "H19", "VRAIE")

    local env3, ns3 = start()
    env3.fire("PLAYER_ENTERING_WORLD", false, true)
    status(ns3, "H19", "FAUSSE")
end)

test("résultats séparés par build", function()
    local _, ns, G = start()
    ns.Set("H20", "VRAIE", "x")
    local saved = G.FarmPilotProbeDB
    local _, ns2 = start({ build = "71700", setup = function(g) g.FarmPilotProbeDB = saved end })
    status(ns2, "H20", nil)
end)

test("contradiction conservée, avis du joueur prioritaire", function()
    local _, ns = start()
    ns.Set("H1", "VRAIE", "a")
    ns.Set("H1", "INDETERMINE", "b")
    status(ns, "H1", "VRAIE")
    ns.Set("H1", "FAUSSE", "c")
    status(ns, "H1", "CONTRADICTOIRE")
    ns.SetManual("H1", true)
    ns.Set("H1", "FAUSSE", "d")
    status(ns, "H1", "VRAIE")
end)

test("H2 et H14 : créature secrète, joueur jamais relevé", function()
    local env, ns = start({ setup = function(g, env)
        g.UnitExists = function() return true end
        g.UnitIsPlayer = function() return env.targetIsPlayer end
        g.UnitName = function() return mock.secret() end
        g.UnitGUID = function() return mock.secret() end
    end })
    env.combat, env.targetIsPlayer = true, true
    env.fire("PLAYER_TARGET_CHANGED")
    status(ns, "H2", nil)
    env.targetIsPlayer, env.now = false, 1010
    env.fire("PLAYER_TARGET_CHANGED")
    status(ns, "H2", "VRAIE")
    env.instance, env.combat, env.now = "party", false, 1020
    env.fire("PLAYER_TARGET_CHANGED")
    status(ns, "H14", "VRAIE")
    ns.Report()
    clean(ns)
end)

test("H1 et H10 : position", function()
    local env, ns = start({ setup = function(g, env)
        g.C_Map = {
            GetBestMapForUnit = function() return 1429 end,
            GetPlayerMapPosition = function()
                if env.instance == "none" then return { x = 0.5, y = 0.4 } end
            end,
        }
        g.GetPlayerFacing = function() return 1.2 end
    end })
    ns.Snapshot()
    status(ns, "H10", "VRAIE")
    env.instance = "party"
    ns.Snapshot()
    status(ns, "H1", "VRAIE")
    clean(ns)
end)

test("H17 et H22 : aucun retour, puis espace de noms fermé (1.60.2)", function()
    local env, ns = start({ setup = function(g)
        g.C_Navigation = {
            GetDistance = function() return end,
            GetFrame = function() return { GetCenter = function() return mock.secret() end } end,
        }
    end })
    env.instance = "party"
    ns.Snapshot()
    status(ns, "H17", "FAUSSE")
    status(ns, "H22", "FAUSSE")
    clean(ns)
    local _, ns2 = start()
    ns2.Snapshot()
    status(ns2, "H22", "FAUSSE")
end)

test("H3 : bascule d'un radar à l'autre", function()
    local herbs, minerals = true, false
    local env, ns = start({ setup = function(g)
        g.C_Minimap = {
            GetNumTrackingTypes = function() return 2 end,
            GetTrackingInfo = function(i)
                if i == 1 then return { spellID = 2383, active = herbs } end
                return { spellID = 2580, active = minerals }
            end,
        }
    end })
    env.fire("MINIMAP_UPDATE_TRACKING")
    status(ns, "H3", nil)
    herbs, minerals = false, true
    env.fire("MINIMAP_UPDATE_TRACKING")
    status(ns, "H3", "VRAIE")
end)

test("H4 : cinq entrées puis refus du client", function()
    local env, ns = start({ setup = function(g)
        g.TRANSFER_ABORT_TOO_MANY_INSTANCES = "Trop d'instances"
    end })
    for _ = 1, 5 do
        env.instance = "party"; env.fire("PLAYER_ENTERING_WORLD", false, false)
        env.instance = "none"; env.fire("PLAYER_ENTERING_WORLD", false, false)
        env.now = env.now + 60
    end
    env.fire("CHAT_MSG_SYSTEM", "autre message")
    status(ns, "H4", nil)
    env.fire("CHAT_MSG_SYSTEM", "Trop d'instances")
    status(ns, "H4", "VRAIE")
end)

test("H5 : commission lue sur une vente conclue", function()
    local env, ns = start({ setup = function(g)
        g.GetInboxNumItems = function() return 2 end
        g.GetInboxInvoiceInfo = function(i)
            if i == 1 then return "seller_temp_invoice", "a", "b", 20000, 20000, 0, 0 end
            return "seller", "Objet", "Acheteur", 20000, 20000, 100, 1000
        end
    end })
    env.fire("MAIL_INBOX_UPDATE")
    status(ns, "H5", "VRAIE")
    assert(not ns.Report():find("Acheteur"), "nom de joueur dans le rapport")
end)

test("H6, H15, H16 : vol à la tire", function()
    local env, ns = start({ setup = function(g)
        g.IsStealthed = function() return true end
        g.GetNumLootItems = function() return 1 end
        g.GetLootSourceInfo = function() return "Creature-0-0-0-0-9026-0", 1 end
        g.GetLootSlotInfo = function() return 1, "Pièce", 1 end
    end })
    env.fire("UI_ERROR_MESSAGE", 1, "sans rapport")
    status(ns, "H16", nil)
    env.fire("UNIT_SPELLCAST_SENT", "player", mock.secret(), "c", 921)
    env.fire("UI_ERROR_MESSAGE", 1, "Déjà volé")
    status(ns, "H16", "VRAIE")
    env.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c", 921)
    status(ns, "H6", "VRAIE")
    env.fire("LOOT_OPENED")
    status(ns, "H15", "VRAIE")
    clean(ns)
end)

test("H20 : appel refusé", function()
    local _, ns = start({ setup = function(g, env)
        g.ReloadUI = function()
            env.fire("ADDON_ACTION_FORBIDDEN", "FarmPilotProbe", "ReloadUI()")
        end
    end })
    ns.TestReload()
    status(ns, "H20", "VRAIE")
    assert(ns.db.reloadPending == nil)
end)

test("H13 : enregistrement refusé, puis combat sans événement", function()
    local _, ns = start({ forbidden = { COMBAT_LOG_EVENT_UNFILTERED = true } })
    ns.TestCombatLog()
    status(ns, "H13", "VRAIE")
    local env2, ns2 = start()
    ns2.TestCombatLog()
    status(ns2, "H13", nil)
    env2.fire("PLAYER_REGEN_ENABLED")
    status(ns2, "H13", "VRAIE")
end)

test("H21 : objet relevé, joueur ignoré", function()
    local env, ns = start({ setup = function(g)
        g.UnitName = function() return "Filon de cuivre" end
        g.UnitGUID = function() return "GameObject-0-1-2-3-1731-4" end
    end })
    env.fire("PLAYER_SOFT_INTERACT_CHANGED", "", "Player-1-2")
    status(ns, "H21", nil)
    env.fire("PLAYER_SOFT_INTERACT_CHANGED", "", "GameObject-0-1-2-3-1731-4")
    status(ns, "H21", "VRAIE")
    assert(ns.store.results.H21.evidence:find("1731"))
end)

test("H23 : extérieur accepté, instance verrouillée", function()
    local env, ns = start({ setup = function(g, env)
        g.UnitName = function() return "Moi" end
        g.C_ChatInfo = {
            RegisterAddonMessagePrefix = function() return 0 end,
            InChatMessagingLockdown = function() return env.instance ~= "none" end,
            SendAddonMessage = function(_, _, kind)
                assert(kind == "WHISPER")
                return env.instance == "none" and 0 or 11
            end,
        }
    end })
    ns.TestMessage()
    status(ns, "H23", "INDETERMINE")
    env.instance = "party"
    ns.TestMessage()
    status(ns, "H23", "VRAIE")
    assert(not ns.Report():find("Moi"), "nom du personnage dans le rapport")
end)

local function auctionHouse(calls)
    return function(g, env)
        g.ItemLocation = { CreateFromBagAndSlot = function()
            return { IsValid = function() return true end }
        end }
        g.C_Item = {
            GetItemID = function() return env.item end,
            GetItemInfo = function() return "Toile", nil, nil, nil, nil, nil, nil, nil, nil, nil, 13 end,
        }
        g.C_AuctionHouse = {
            IsSellItemValid = function() return true end,
            GetItemCommodityStatus = function() return 2 end,
            CalculateCommodityDeposit = function() return 5 end,
            PostCommodity = function(...)
                calls[#calls + 1] = { "post", ... }
                return env.needsConfirm
            end,
            ConfirmPostCommodity = function() calls[#calls + 1] = { "confirm" } end,
            QueryOwnedAuctions = function() end,
            GetCancelCost = function() return 0 end,
            CancelAuction = function(id)
                calls[#calls + 1] = { "cancel", id }
                if env.block then
                    env.fire("ADDON_ACTION_BLOCKED", "FarmPilotProbe", "CancelAuction()")
                end
            end,
        }
    end
end

test("H27 : un clic, une action au plus", function()
    local calls = {}
    local env, ns = start({ setup = auctionHouse(calls) })
    env.item, env.needsConfirm = 2589, true
    env.fire("AUCTION_HOUSE_AUCTION_CREATED", 5) -- enchère du joueur, ignorée
    assert(ns.store.auctionID == nil)
    ns.TestPost(); assert(#calls == 0)
    ns.TestPost(); assert(#calls == 1 and calls[1][4] == 1 and calls[1][5] >= 10000)
    ns.TestPost(); assert(#calls == 2 and calls[2][1] == "confirm")
    env.fire("AUCTION_HOUSE_AUCTION_CREATED", 77)
    status(ns, "H27", "INDETERMINE")
    ns.TestPost(); assert(#calls == 2, "seconde enchère postée")
    ns.TestCancel(); assert(#calls == 2)
    ns.TestCancel(); assert(#calls == 3 and calls[3][2] == 77)
    env.fire("AUCTION_CANCELED", 77)
    status(ns, "H27", "VRAIE")
    clean(ns)
end)

test("H27 : objet changé entre deux clics, rien n'est posté", function()
    local calls = {}
    local env, ns = start({ setup = auctionHouse(calls) })
    env.item = 2589
    ns.TestPost()
    env.item = 19019
    ns.TestPost()
    assert(#calls == 0)
end)

test("H27 : annulation bloquée par le client", function()
    local calls = {}
    local env, ns = start({ setup = auctionHouse(calls) })
    env.item, env.block = 2589, true
    ns.TestPost(); ns.TestPost()
    env.fire("AUCTION_HOUSE_AUCTION_CREATED", 77)
    ns.TestCancel(); ns.TestCancel()
    status(ns, "H27", "FAUSSE")
end)

test("H29 : une lettre par clic, lettre de joueur ignorée", function()
    local taken = {}
    local env, ns = start({ setup = function(g)
        g.GetInboxNumItems = function() return 3 end
        g.GetInboxInvoiceInfo = function(i) if i > 1 then return "seller" end end
        g.GetInboxHeaderInfo = function() return 1, 1, "x", "y", 500, 0 end
        g.TakeInboxMoney = function(i) taken[#taken + 1] = i end
    end })
    ns.TestMail()
    assert(#taken == 1 and taken[1] == 2)
    ns.TestMail()
    assert(#taken == 1, "second relevé pendant le premier")
    env.money = 500
    env.fire("PLAYER_MONEY")
    status(ns, "H29", "VRAIE")
    env.runTimers()
    status(ns, "H29", "VRAIE")
end)

test("H30 : GUID comparé, jamais affiché", function()
    local setup = function(g)
        g.UnitGUID = function() return "Player-0-ABC" end
        g.GetRealmName = function() return "" end
    end
    local env, ns, G = start({ setup = setup })
    env.fire("PLAYER_ENTERING_WORLD", true, false)
    status(ns, "H30", "INDETERMINE")
    local env2, ns2 = start({ setup = function(g)
        setup(g)
        g.FarmPilotProbeDB, g.FarmPilotProbeCharDB = G.FarmPilotProbeDB, G.FarmPilotProbeCharDB
    end })
    env2.fire("PLAYER_ENTERING_WORLD", true, false)
    status(ns2, "H30", "VRAIE")
    assert(not ns2.Report():find("ABC"))
end)

test("ciblage souple : réglages d'origine rétablis", function()
    local cvars = { SoftTargetInteract = "1", SoftTargetIconGameObject = "0" }
    local _, ns = start({ setup = function(g)
        g.C_CVar = {
            GetCVar = function(n) return cvars[n] end,
            SetCVar = function(n, v) cvars[n] = v end,
        }
    end })
    ns.ToggleSoftTarget()
    assert(cvars.SoftTargetInteract == "3")
    ns.ToggleSoftTarget()
    assert(cvars.SoftTargetInteract == "1" and cvars.SoftTargetIconGameObject == "0")
end)

print(passed .. " tests réussis, " .. failed .. " en échec")
os.exit(failed == 0 and 0 or 1)
