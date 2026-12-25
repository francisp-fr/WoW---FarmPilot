-- Mesures passives. Aucune action de jeu : lecture seule, pendant que le joueur joue.
local _, ns = ...

local FIND_HERBS, FIND_MINERALS = 2383, 2580
local PICK_POCKET = 921
local LOCKPICKING = 633
local BRD_INSTANCE = 230
-- Ressources relevées chez les marchands : Lotus noir, Cristal des arcanes.
local WATCHED_ITEMS = { [13468] = "Lotus noir", [12363] = "Cristal des arcanes" }

---------------------------------------------------------------------------
-- Position : H1, H7, H10
---------------------------------------------------------------------------

local function measurePosition()
    local map = ns.Call("C_Map.GetBestMapForUnit", "player")[1]
    local x, y
    if ns.State(map) == "lisible" then
        local pos = ns.Call("C_Map.GetPlayerMapPosition", map, "player")[1]
        x, y = ns.Field(pos, "x"), ns.Field(pos, "y")
    end
    local facing = ns.Call("GetPlayerFacing")[1]
    local world = ns.Call("UnitPosition", "player")
    local text = "carte=" .. ns.Describe(map)
        .. " x=" .. ns.State(x) .. " y=" .. ns.State(y)
        .. " orientation=" .. ns.State(facing)
        .. " UnitPosition=" .. (world.n == 0 and "aucun retour" or ns.State(world[1]))
    ns.Sample("Position", text)

    local readable = ns.State(x) == "lisible" and ns.State(y) == "lisible"
    if ns.InDungeon() then
        local worldReadable = ns.State(world[1]) == "lisible"
        ns.Set("H1", (readable or worldReadable) and "FAUSSE" or "VRAIE", text)
    elseif readable and ns.State(facing) == "lisible" then
        ns.Set("H10", "VRAIE", text)
    else
        ns.Set("H10", "INDETERMINE", text)
    end
end

local function measureDungeonMap()
    if not ns.InDungeon() then
        return
    end
    local info = ns.Call("GetInstanceInfo")
    local name, instanceID = info[1], info[8]
    local map = ns.Call("C_Map.GetBestMapForUnit", "player")[1]
    local mapType, layers = nil, 0
    if ns.State(map) == "lisible" then
        mapType = ns.Field(ns.Call("C_Map.GetMapInfo", map)[1], "mapType")
        local art = ns.Call("C_Map.GetMapArtLayers", map)[1]
        if type(art) == "table" and not ns.IsSecret(art) then
            layers = #art
        end
    end
    local text = "instance=" .. ns.Describe(instanceID) .. " " .. ns.Describe(name)
        .. " carte=" .. ns.Describe(map) .. " type=" .. ns.Describe(mapType)
        .. " couches=" .. layers
    ns.Sample("Carte " .. ns.Describe(instanceID), text)
    -- Type 4 : donjon (Enum.UIMapType.Dungeon).
    local isDungeonMap = ns.State(mapType) == "lisible" and mapType == 4 and layers > 0
    if ns.State(instanceID) == "lisible" and instanceID == BRD_INSTANCE then
        ns.Set("H7", isDungeonMap and "VRAIE" or "FAUSSE", text)
    else
        ns.Set("H7", "INDETERMINE", "hors BRD : " .. text)
    end
end

---------------------------------------------------------------------------
-- Créatures : H2, H14
---------------------------------------------------------------------------

local function measureTarget()
    local exists = ns.Call("UnitExists", "target")[1]
    if ns.IsSecret(exists) or not exists then
        return
    end
    -- Un joueur n'est jamais relevé.
    local isPlayer = ns.Call("UnitIsPlayer", "target")[1]
    if ns.IsSecret(isPlayer) or isPlayer then
        return
    end
    local name = ns.State(ns.Call("UnitName", "target")[1])
    local guid = ns.State(ns.Call("UnitGUID", "target")[1])
    local text = "nom=" .. name .. " GUID=" .. guid
        .. " UnitCreatureID=" .. ns.State(ns.Call("UnitCreatureID", "target")[1])
        .. " prédicat=" .. ns.Describe(
            ns.Call("C_Secrets.ShouldUnitIdentityBeSecret", "target")[1])
    ns.Sample("Créature ciblée", text)

    local id
    if ns.InDungeon() then
        id = "H14"
    elseif InCombatLockdown() then
        id = "H2"
    else
        return
    end
    if name == "secret" and guid == "secret" then
        ns.Set(id, "VRAIE", text)
    elseif name == "lisible" and guid == "lisible" then
        ns.Set(id, "FAUSSE", text)
    else
        ns.Set(id, "INDETERMINE", "résultat partiel : " .. text)
    end
end

---------------------------------------------------------------------------
-- Navigation en instance : H17, H22. Lecture d'état seulement.
---------------------------------------------------------------------------

local function measureNavigation()
    local inside = ns.InDungeon()
    if ns.Resolve("C_Navigation.GetDistance") == nil then
        local text = "C_Navigation fermé aux add-ons sur ce build"
        ns.Sample("Navigation", text)
        ns.Set("H17", "FAUSSE", text)
        ns.Set("H22", "FAUSSE", text)
        return
    end
    local distance = ns.Call("C_Navigation.GetDistance")
    local tracking = ns.Call("C_SuperTrack.IsSuperTrackingAnything")[1]
    local frameState, centerState = "nil", "non lu"
    local navFrame = ns.Call("C_Navigation.GetFrame")[1]
    if ns.IsSecret(navFrame) then
        frameState = "secret"
    elseif navFrame ~= nil then
        frameState = "présent"
        local ok, centerX = pcall(function() return (navFrame:GetCenter()) end)
        centerState = ok and ns.State(centerX) or "refusé"
    end
    local text = "suivi=" .. ns.Describe(tracking)
        .. " distance=" .. (distance.n == 0 and "aucun retour" or ns.Describe(distance[1]))
        .. " repère=" .. frameState .. " centre=" .. centerState
    ns.Sample("Navigation", text)
    if not inside then
        return
    end
    if distance.n == 0 or ns.IsSecret(distance[1]) then
        ns.Set("H17", "FAUSSE", text)
    elseif ns.State(distance[1]) == "lisible" and distance[1] > 0 then
        ns.Set("H17", "VRAIE", text)
    else
        ns.Set("H17", "INDETERMINE", text)
    end
    if centerState == "lisible" then
        ns.Set("H22", "VRAIE", text)
    elseif centerState == "secret" or centerState == "refusé" then
        ns.Set("H22", "FAUSSE", text)
    else
        ns.Set("H22", "INDETERMINE", "aucune destination suivie : " .. text)
    end
end

---------------------------------------------------------------------------
-- Personnage : H18, H30
---------------------------------------------------------------------------

local function measureLockpicking()
    local class = ns.Call("UnitClassBase", "player")[1]
    if ns.IsSecret(class) or class ~= "ROGUE" then
        ns.Set("H18", "INDETERMINE", "personnage non Rogue")
        return
    end
    local call = ns.Call("C_SkillInfo.GetSkillLineInfoByID", LOCKPICKING)
    local rank = ns.Field(call[1], "rank")
    local text = "rang=" .. ns.Describe(rank)
        .. " max=" .. ns.Describe(ns.Field(call[1], "maxRank"))
    if ns.State(rank) == "lisible" and rank > 0 then
        ns.Set("H18", "FAUSSE", text)
    else
        ns.Set("H18", "VRAIE", text)
    end
end

-- Le GUID et le royaume restent dans la sauvegarde locale. Jamais dans le rapport.
local function measureIdentity(isInitialLogin)
    local guid = ns.Call("UnitGUID", "player")[1]
    local realm = ns.Call("GetRealmName")[1]
    local realmText = ns.State(realm)
    if realmText == "lisible" and realm == "" then
        realmText = "vide"
    end
    local text = "royaume=" .. realmText .. " GUID joueur=" .. ns.State(guid)
    if ns.State(guid) ~= "lisible" then
        ns.Set("H30", "FAUSSE", text)
        return
    end
    local previous = ns.char.guid
    if previous and isInitialLogin then
        local same = previous == guid
        ns.Set("H30", same and "VRAIE" or "FAUSSE",
            text .. (same and " identique" or " différent") .. " après reconnexion")
    elseif not previous then
        ns.Set("H30", "INDETERMINE", text .. " ; à comparer à la prochaine connexion")
    end
    ns.char.guid = guid
end

---------------------------------------------------------------------------
-- Radars : H3
---------------------------------------------------------------------------

local lastTracking
local function measureTracking()
    local count = ns.Call("C_Minimap.GetNumTrackingTypes")[1]
    if ns.State(count) ~= "lisible" then
        return
    end
    local herbs, minerals
    for i = 1, count do
        local info = ns.Call("C_Minimap.GetTrackingInfo", i)[1]
        local spell, active = ns.Field(info, "spellID"), ns.Field(info, "active")
        if ns.State(spell) == "lisible" and ns.State(active) == "lisible" then
            if spell == FIND_HERBS then
                herbs = active
            elseif spell == FIND_MINERALS then
                minerals = active
            end
        end
    end
    local text = "plantes=" .. ns.Describe(herbs) .. " minerais=" .. ns.Describe(minerals)
    ns.Sample("Radars", text)
    if herbs == nil or minerals == nil then
        return
    end
    if herbs and minerals then
        ns.Set("H3", "FAUSSE", text)
    elseif lastTracking and herbs ~= minerals
        and lastTracking.herbs == minerals and lastTracking.minerals == herbs then
        ns.Set("H3", "VRAIE", "l'activation de l'un a coupé l'autre")
    end
    lastTracking = { herbs = herbs, minerals = minerals }
end
ns.On("MINIMAP_UPDATE_TRACKING", measureTracking)

---------------------------------------------------------------------------
-- Instances par heure : H4
---------------------------------------------------------------------------

local function trackEntry()
    local entries = ns.store.entries
    local now = time()
    if ns.InDungeon() and not ns.char.inside then
        entries[#entries + 1] = now
    end
    ns.char.inside = ns.InDungeon()
    while entries[1] and now - entries[1] > 3600 do
        table.remove(entries, 1)
    end
end

local function checkInstanceLimit(message)
    if ns.State(message) ~= "lisible" or message ~= TRANSFER_ABORT_TOO_MANY_INSTANCES then
        return
    end
    trackEntry()
    local count = #ns.store.entries
    local text = count .. " entrées comptées sur l'heure au moment du refus"
        .. " (rentrées dans la même instance incluses)"
    ns.Set("H4", count == 5 and "VRAIE" or "INDETERMINE", text)
end
ns.On("CHAT_MSG_SYSTEM", checkInstanceLimit)

---------------------------------------------------------------------------
-- Sorts, vol à la tire, butin : H6, H15, H16, H31, H32
---------------------------------------------------------------------------

local lastPickPocket

ns.On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if ns.IsSecret(unit) or unit ~= "player" then
        return
    end
    local stealthed = ns.Call("IsStealthed")[1]
    if ns.State(stealthed) == "lisible" and stealthed and not InCombatLockdown() then
        local state = ns.State(spellID)
        ns.Set("H6", state == "lisible" and "VRAIE" or "FAUSSE",
            "spellID=" .. ns.Describe(spellID))
    end
    if ns.State(spellID) == "lisible" and spellID == PICK_POCKET then
        lastPickPocket = GetTime()
        ns.Sample("Vol à la tire réussi", "événement reçu")
    end
end)

ns.On("UNIT_SPELLCAST_SENT", function(unit, target, _, spellID)
    if ns.IsSecret(unit) or unit ~= "player" then
        return
    end
    if ns.State(spellID) == "lisible" and spellID == PICK_POCKET then
        lastPickPocket = GetTime()
        ns.Sample("Vol à la tire lancé", "cible=" .. ns.State(target))
    end
end)

ns.On("UI_ERROR_MESSAGE", function(errorType, message)
    checkInstanceLimit(message)
    if not lastPickPocket or GetTime() - lastPickPocket > 2 then
        return
    end
    local text = "type=" .. ns.Describe(errorType) .. " texte=" .. ns.Describe(message)
    ns.Sample("Erreur après vol à la tire", text)
    ns.Set("H16", ns.State(message) == "lisible" and "VRAIE" or "FAUSSE", text)
end)

ns.On("LOOT_OPENED", function()
    local count = ns.Call("GetNumLootItems")[1]
    if ns.State(count) ~= "lisible" or count == 0 then
        return
    end
    local source = ns.Call("GetLootSourceInfo", 1)
    local slot = ns.Call("GetLootSlotInfo", 1)
    local fromPickPocket = lastPickPocket and GetTime() - lastPickPocket <= 3
    local text = "source=" .. (source.absent and "API absente" or ns.State(source[1]))
        .. " nom=" .. ns.State(slot[2]) .. " quantité=" .. ns.State(slot[3])
    ns.Sample(fromPickPocket and "Butin de vol" or "Butin", text)
    if fromPickPocket then
        ns.Set("H15", ns.State(source[1]) == "lisible" and "VRAIE" or "FAUSSE", text)
    end
end)

local function lootMessage(label)
    return function(message)
        ns.Sample(label, ns.State(message))
        if ns.InDungeon() then
            ns.Set("H31", ns.State(message) == "lisible" and "VRAIE" or "FAUSSE",
                label .. "=" .. ns.State(message))
        end
    end
end
ns.On("CHAT_MSG_LOOT", lootMessage("CHAT_MSG_LOOT"))
ns.On("CHAT_MSG_MONEY", lootMessage("CHAT_MSG_MONEY"))

ns.On("PARTY_KILL", function(attacker, victim)
    local text = "PARTY_KILL auteur=" .. ns.State(attacker) .. " victime=" .. ns.State(victim)
    ns.Sample("Mort de créature", text)
    if not ns.InDungeon() then
        ns.Set("H32", ns.State(victim) == "lisible" and "VRAIE" or "FAUSSE", text)
    end
end)
ns.On("UNIT_DIED", function(victim)
    ns.Sample("UNIT_DIED", "victime=" .. ns.State(victim))
end)

---------------------------------------------------------------------------
-- Ciblage souple : H21
---------------------------------------------------------------------------

ns.On("PLAYER_SOFT_INTERACT_CHANGED", function(_, newTarget)
    local kind = "secret"
    if not ns.IsSecret(newTarget) then
        if newTarget == nil or newTarget == "" then
            return
        end
        kind = tostring(newTarget):match("^(%a+)") or "inconnu"
    end
    -- Seuls les objets du monde sont relevés. Joueurs et créatures sont ignorés.
    if kind ~= "GameObject" and kind ~= "secret" then
        return
    end
    local name = ns.Call("UnitName", "softinteract")[1]
    local objectID = ns.Call("UnitGUID", "softinteract")[1]
    if kind == "secret" then
        ns.Sample("Ciblage souple", "GUID=secret")
        return
    end
    local entry = ns.State(objectID) == "lisible"
        and select(6, strsplit("-", objectID)) or nil
    local text = "objet nom=" .. ns.Describe(name) .. " ID=" .. ns.Describe(entry)
    ns.Sample("Ciblage souple", text)
    if ns.State(name) == "lisible" and entry then
        ns.Set("H21", "VRAIE", text)
    else
        ns.Set("H21", "INDETERMINE", "résultat partiel : " .. text)
    end
end)

---------------------------------------------------------------------------
-- Info-bulle de la minimap : H12
---------------------------------------------------------------------------

local function measureMinimapTooltip()
    if not Minimap:IsMouseOver() then
        return
    end
    local data = ns.Call("C_TooltipInfo.GetMinimapMouseover")[1]
    local lines = ns.Field(data, "lines")
    local text
    if ns.IsSecret(data) or ns.IsSecret(lines) then
        text = "données secrètes"
    elseif type(lines) == "table" and lines[1] then
        text = ns.Describe(ns.Field(lines[1], "leftText"))
    else
        return
    end
    ns.Sample("Info-bulle minimap", text)
    ns.Set("H12", "INDETERMINE", "texte lu : " .. text .. ". Est-ce le nœud survolé ?")
end

---------------------------------------------------------------------------
-- Marchand et courrier : H26, H5
---------------------------------------------------------------------------

ns.On("MERCHANT_SHOW", function()
    local count = ns.Call("GetMerchantNumItems")[1]
    if ns.State(count) ~= "lisible" then
        return
    end
    for i = 1, count do
        local itemID = ns.Call("GetMerchantItemID", i)[1]
        local label = ns.State(itemID) == "lisible" and WATCHED_ITEMS[itemID]
        if label then
            local info = ns.Call("C_MerchantFrame.GetItemInfo", i)[1]
            local price, stock = ns.Field(info, "price"), ns.Field(info, "numAvailable")
            local text = label .. " prix=" .. ns.Describe(price)
                .. " cuivre, stock=" .. ns.Describe(stock)
            ns.Sample("Marchand, " .. label, text)
            if ns.State(stock) == "lisible" then
                -- -1 : stock illimité.
                ns.Set("H26", stock == -1 and "VRAIE" or "FAUSSE", text)
            end
        end
    end
end)

ns.On("MAIL_INBOX_UPDATE", function()
    local count = ns.Call("GetInboxNumItems")[1]
    if ns.State(count) ~= "lisible" then
        return
    end
    for i = 1, count do
        -- type, objet, joueur, enchère, achat immédiat, dépôt, commission.
        -- Le nom de l'autre joueur (retour 3) n'est jamais conservé.
        local invoice = ns.Call("GetInboxInvoiceInfo", i)
        local kind, bid, cut = invoice[1], invoice[4], invoice[7]
        if ns.State(kind) == "lisible" and kind == "seller"
            and ns.State(bid) == "lisible" and ns.State(cut) == "lisible"
            and bid >= 1000 then
            local rate = cut / bid
            local text = string.format("vente=%d commission=%d taux=%.2f %%",
                bid, cut, rate * 100)
            ns.Set("H5", math.abs(rate - 0.05) < 0.002 and "VRAIE" or "FAUSSE", text)
            return
        end
    end
end)

---------------------------------------------------------------------------
-- Instantané et cycle de vie
---------------------------------------------------------------------------

function ns.Snapshot()
    if not ns.store then
        return
    end
    for _, measure in ipairs({ measurePosition, measureDungeonMap, measureTarget,
        measureNavigation, measureLockpicking, measureTracking }) do
        local ok, err = pcall(measure)
        if not ok then
            ns.Log(ns.store.errors, "mesure : " .. ns.Describe(err))
        end
    end
end

local lastTargetCheck = 0
ns.On("PLAYER_TARGET_CHANGED", function()
    if GetTime() - lastTargetCheck > 0.5 then
        lastTargetCheck = GetTime()
        measureTarget()
    end
end)
-- Un léger délai laisse les restrictions de combat s'appliquer.
ns.On("PLAYER_REGEN_DISABLED", function()
    C_Timer.After(1, ns.Snapshot)
end)

local function measureSavedVariables(isInitialLogin, isReloadingUi)
    local char = ns.hadCharDB and "oui" or "non"
    if ns.hadDB then
        if isInitialLogin then
            ns.Set("H19", "VRAIE", "données relues après connexion, chargement n°"
                .. ns.db.loads .. ", par personnage=" .. char
                .. ". Valable si le client a été quitté entre-temps")
        end
    elseif isReloadingUi then
        ns.Set("H19", "FAUSSE", "aucune donnée relue après /reload")
    else
        ns.Set("H19", "INDETERMINE",
            "aucune donnée antérieure. Normal au premier lancement, anormal ensuite")
    end
    if ns.db.reloadPending and isReloadingUi then
        ns.Set("H20", "FAUSSE", "le bouton a rechargé l'interface")
    end
    ns.db.reloadPending = nil
end

ns.On("PLAYER_ENTERING_WORLD", function(isInitialLogin, isReloadingUi)
    if isInitialLogin or isReloadingUi then
        measureSavedVariables(isInitialLogin, isReloadingUi)
        measureIdentity(isInitialLogin)
        C_Timer.NewTicker(0.5, function()
            local ok, err = pcall(measureMinimapTooltip)
            if not ok then
                ns.Log(ns.store.errors, "minimap : " .. ns.Describe(err))
            end
        end)
    end
    trackEntry()
    C_Timer.After(3, ns.Snapshot)
end)
