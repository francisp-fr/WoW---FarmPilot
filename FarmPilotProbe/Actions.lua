-- Tests sur clic. Un clic du joueur = une action de jeu au plus.
local _, ns = ...

local BACKPACK, TEST_SLOT = 0, 1
local PREFIX = "FPProbe"
local LOCKDOWN_RESULT = 11 -- Enum.SendAddonMessageResult.AddOnMessageLockdown

---------------------------------------------------------------------------
-- Repères : H9, H11, H25
---------------------------------------------------------------------------

local function newPin(parent, size)
    local pin = CreateFrame("Frame", nil, parent)
    pin:SetSize(size, size)
    pin:SetFrameLevel(parent:GetFrameLevel() + 500)
    local texture = pin:CreateTexture(nil, "OVERLAY")
    texture:SetAllPoints()
    texture:SetTexture("Interface\\Buttons\\WHITE8X8")
    texture:SetVertexColor(1, 0.6, 0.1, 0.9)
    local pulse = texture:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local alpha = pulse:CreateAnimation("Alpha")
    alpha:SetFromAlpha(1)
    alpha:SetToAlpha(0.2)
    alpha:SetDuration(0.8)
    pulse:Play()
    return pin
end

local mapPin
function ns.TestMapPin()
    if mapPin and mapPin:IsShown() then
        mapPin:Hide()
        return ns.Say("Repère de carte retiré.")
    end
    if not (WorldMapFrame and WorldMapFrame:IsShown()) then
        return ns.Say("Ouvre la carte du monde, puis clique de nouveau.")
    end
    local canvas = WorldMapFrame:GetCanvas()
    if not mapPin then
        mapPin = newPin(canvas, 60)
        mapPin:SetPoint("CENTER", canvas, "CENTER")
    end
    mapPin:Show()
    local map = ns.Call("C_Map.GetBestMapForUnit", "player")[1]
    local id = ns.InDungeon() and "H9" or "H25"
    ns.Set(id, "INDETERMINE", "repère posé, langue=" .. GetLocale()
        .. " carte=" .. ns.Describe(map))
    ns.Say("Carré orange au centre de la carte ? Carte lisible ? Réponds Oui ou Non sur "
        .. id .. (ns.InDungeon() and ". Flèche du joueur visible ? Réponds sur H8." or "."))
end

local minimapPin
function ns.TestMinimapPin()
    if minimapPin and minimapPin:IsShown() then
        minimapPin:Hide()
        return ns.Say("Repère de minimap retiré.")
    end
    if not minimapPin then
        minimapPin = newPin(Minimap, 14)
        minimapPin:SetPoint("CENTER", Minimap, "CENTER", 30, 30)
    end
    minimapPin:Show()
    ns.Set("H11", "INDETERMINE", "repère posé, animation lancée")
    ns.Say("Carré orange qui pulse sur la minimap ? Réponds Oui ou Non sur H11.")
end

---------------------------------------------------------------------------
-- Ciblage souple : réglages du client, rétablis au second clic. H21
---------------------------------------------------------------------------

local SOFT_CVARS = { SoftTargetInteract = "3", SoftTargetIconGameObject = "1" }

function ns.ToggleSoftTarget()
    if InCombatLockdown() then
        return ns.Say("Hors combat uniquement.")
    end
    local saved = ns.db.softTarget
    if saved then
        for name, value in pairs(saved) do
            ns.Call("C_CVar.SetCVar", name, value)
        end
        ns.db.softTarget = nil
        return ns.Say("Réglages de ciblage souple rétablis.")
    end
    saved = {}
    for name, value in pairs(SOFT_CVARS) do
        local current = ns.Call("C_CVar.GetCVar", name)[1]
        if ns.State(current) == "lisible" then
            saved[name] = current
            ns.Sample("Réglage d'origine " .. name, current)
            ns.Call("C_CVar.SetCVar", name, value)
        end
    end
    ns.db.softTarget = saved
    ns.Say("Ciblage souple activé. Approche-toi d'une plante ou d'un filon. "
        .. "Second clic : retour aux réglages d'origine.")
end

---------------------------------------------------------------------------
-- Messages d'add-on, envoyés à soi-même : H23
---------------------------------------------------------------------------

local messages = {}
function ns.TestMessage()
    ns.Call("C_ChatInfo.RegisterAddonMessagePrefix", PREFIX)
    local me = ns.Call("UnitName", "player")[1]
    local sent = ns.Call("C_ChatInfo.SendAddonMessage", PREFIX, "test", "WHISPER", me)
    local locked = ns.Call("C_ChatInfo.InChatMessagingLockdown")[1]
    local text = "code=" .. (sent.ok and ns.Describe(sent[1]) or ns.Describe(sent.err))
        .. " verrou=" .. ns.Describe(locked)
    ns.Sample("Message d'add-on", text)
    messages[ns.InDungeon() and "inside" or "outside"] = sent[1]
    ns.store.messages = ns.store.messages or {}
    for place, code in pairs(messages) do
        ns.store.messages[place] = code
    end
    local outside, inside = ns.store.messages.outside, ns.store.messages.inside
    if outside == 0 and inside == LOCKDOWN_RESULT then
        ns.Set("H23", "VRAIE", "extérieur accepté, instance verrouillée")
    elseif inside == 0 then
        ns.Set("H23", "FAUSSE", "message accepté en instance")
    elseif outside == LOCKDOWN_RESULT then
        ns.Set("H23", "FAUSSE", "message verrouillé en extérieur")
    else
        ns.Set("H23", "INDETERMINE", text .. ". Refaire le test dans l'autre lieu")
    end
    ns.Say("Message de test : " .. text)
end

ns.On("CHAT_MSG_ADDON", function(prefix)
    if ns.State(prefix) == "lisible" and prefix == PREFIX then
        ns.Sample("Message d'add-on reçu", "oui")
    end
end)

---------------------------------------------------------------------------
-- Journal de combat : H13
---------------------------------------------------------------------------

local logFrame
local logEvents = 0
function ns.TestCombatLog()
    if InCombatLockdown() then
        return ns.Say("Hors combat uniquement.")
    end
    local restricted = ns.Call("C_CombatLog.IsCombatLogRestricted")[1]
    ns.Sample("Journal de combat", "IsCombatLogRestricted=" .. ns.Describe(restricted)
        .. " CombatLogGetCurrentEventInfo="
        .. (ns.Resolve("CombatLogGetCurrentEventInfo") and "présente" or "absente"))
    if logFrame then
        return ns.Say("Écoute déjà active. Termine un combat.")
    end
    logFrame = CreateFrame("Frame")
    logFrame:SetScript("OnEvent", function() logEvents = logEvents + 1 end)
    ns.pending = { onBlocked = function(name)
        ns.Set("H13", "VRAIE", "enregistrement refusé : " .. name)
        ns.Say("Journal de combat refusé par le client.")
    end }
    local mine = ns.pending
    local ok, registered = pcall(logFrame.RegisterEvent, logFrame, "COMBAT_LOG_EVENT_UNFILTERED")
    if ns.pending ~= mine then
        return
    end
    ns.pending = nil
    if not ok or registered == false then
        ns.Set("H13", "VRAIE", "enregistrement impossible")
        return ns.Say("Journal de combat inaccessible.")
    end
    ns.Say("Écoute active. Tue une créature. Le résultat s'affiche en fin de combat.")
end

ns.On("PLAYER_REGEN_ENABLED", function()
    if not logFrame or (ns.store.results.H13 and logEvents == 0) then
        return
    end
    if logEvents == 0 then
        ns.Set("H13", "VRAIE", "aucun événement reçu pendant un combat")
    elseif ns.Resolve("CombatLogGetCurrentEventInfo") == nil then
        ns.Set("H13", "VRAIE", logEvents .. " événements reçus, contenu non lisible")
    else
        ns.Set("H13", "FAUSSE", logEvents .. " événements reçus")
    end
end)

---------------------------------------------------------------------------
-- ReloadUI : H20
---------------------------------------------------------------------------

function ns.TestReload()
    ns.db.reloadPending = true
    ns.pending = { onBlocked = function(name)
        ns.db.reloadPending = nil
        ns.Set("H20", "VRAIE", "appel refusé : " .. name)
        ns.Say("ReloadUI refusée. Si une fenêtre propose de désactiver l'add-on, choisis Ignorer.")
    end }
    ReloadUI()
end

---------------------------------------------------------------------------
-- Identifiant de cible : H24. Le GUID ne quitte pas la mémoire.
---------------------------------------------------------------------------

local markedGUID
local function targetGUID()
    local exists = ns.Call("UnitExists", "target")[1]
    local isPlayer = ns.Call("UnitIsPlayer", "target")[1]
    if ns.IsSecret(exists) or not exists or ns.IsSecret(isPlayer) or isPlayer then
        return nil, "Cible une créature."
    end
    local guid = ns.Call("UnitGUID", "target")[1]
    if ns.State(guid) == "lisible" then
        return guid
    end
    if ns.InDungeon() then
        ns.Set("H24", "FAUSSE", "GUID de la cible : " .. ns.State(guid))
    end
    return nil, "GUID non lisible : " .. ns.State(guid)
end

function ns.MarkTarget()
    local guid, problem = targetGUID()
    markedGUID = guid
    ns.Say(problem or "Cible mémorisée. Change de cible, reviens sur elle, clique sur Comparer.")
end

function ns.CompareTarget()
    if not markedGUID then
        return ns.Say("Mémorise d'abord une cible.")
    end
    local guid, problem = targetGUID()
    if not guid then
        return ns.Say(problem)
    end
    local same = guid == markedGUID
    if ns.InDungeon() then
        ns.Set("H24", "INDETERMINE", "GUID lisible, " .. (same and "identique" or "différent")
            .. ". Si c'est bien la même créature, réponds Oui (identique) ou Non")
    end
    ns.Say(same and "Identifiant identique." or "Identifiant différent.")
end

---------------------------------------------------------------------------
-- Hôtel des ventes : H27
-- Clic 1 prépare et affiche. Clic 2 poste. Clic 3 confirme si le client l'exige.
---------------------------------------------------------------------------

local sale

local function auctionHouseOpen()
    return AuctionHouseFrame and AuctionHouseFrame:IsShown()
end

local function saleBlocked(step)
    return { onBlocked = function(name)
        sale = nil
        ns.Set("H27", "FAUSSE", step .. " refusé : " .. name)
        ns.Say(step .. " refusé par le client.")
    end }
end

local function describeSale(s)
    return "1 x " .. s.name .. ", prix " .. math.floor(s.price / 10000)
        .. " po, dépôt " .. ns.Describe(s.deposit) .. " cuivre, 12 h"
end

local function prepareSale()
    local location = ItemLocation:CreateFromBagAndSlot(BACKPACK, TEST_SLOT)
    if not location:IsValid() then
        return ns.Say("Place un objet bon marché, non lié, au premier emplacement du sac à dos.")
    end
    if not ns.Call("C_AuctionHouse.IsSellItemValid", location, false)[1] then
        return ns.Say("Cet objet ne peut pas être mis en vente. Choisis-en un autre.")
    end
    local itemID = C_Item.GetItemID(location)
    local status = ns.Call("C_AuctionHouse.GetItemCommodityStatus", location)[1]
    if status ~= 1 and status ~= 2 then
        return ns.Say("Type d'objet en cours de lecture. Clique de nouveau.")
    end
    local info = ns.Call("C_Item.GetItemInfo", itemID)
    local vendor = tonumber(info[11]) or 0
    -- Prix volontairement élevé : l'enchère de test ne doit pas partir.
    local price = math.max(1, math.ceil(vendor * 20 / 10000)) * 10000
    local isCommodity = status == 2
    local deposit
    if isCommodity then
        deposit = ns.Call("C_AuctionHouse.CalculateCommodityDeposit", itemID, 1, 1)[1]
    else
        deposit = ns.Call("C_AuctionHouse.CalculateItemDeposit", location, 1, 1)[1]
    end
    sale = {
        step = "prêt", location = location, itemID = itemID, price = price,
        isCommodity = isCommodity, deposit = deposit,
        name = ns.Describe(info[1] or itemID),
    }
    ns.Say("Va poster : " .. describeSale(sale)
        .. ". Le dépôt est perdu à l'annulation. Clique de nouveau pour poster.")
end

local function sendSale(confirm)
    if not sale.location:IsValid() or C_Item.GetItemID(sale.location) ~= sale.itemID then
        sale = nil
        return ns.Say("L'objet du premier emplacement a changé. Test annulé.")
    end
    sale.step = "envoyé"
    ns.pending = saleBlocked("Dépôt d'enchère")
    local mine = ns.pending
    local api = "C_AuctionHouse." .. (confirm and "Confirm" or "")
        .. (sale.isCommodity and "PostCommodity" or "PostItem")
    local result
    if sale.isCommodity then
        result = ns.Call(api, sale.location, 1, 1, sale.price)
    else
        result = ns.Call(api, sale.location, 1, 1, nil, sale.price)
    end
    if ns.pending ~= mine then
        return -- refusé pendant l'appel
    end
    if not result.ok then
        ns.pending, sale = nil, nil
        ns.Set("H27", "INDETERMINE", "erreur : " .. result.err)
        return ns.Say("Erreur au dépôt : " .. result.err)
    end
    if result[1] == true then
        sale.step = "à confirmer"
        return ns.Say("Le client demande une confirmation. Clique de nouveau.")
    end
    ns.Say("Dépôt demandé. En attente de la réponse du serveur.")
end

function ns.TestPost()
    if not auctionHouseOpen() then
        return ns.Say("Ouvre l'hôtel des ventes.")
    end
    if ns.store.auctionID then
        return ns.Say("Une enchère de test est déjà en ligne. Annule-la d'abord.")
    end
    if not sale then
        return prepareSale()
    elseif sale.step == "prêt" then
        return sendSale(false)
    elseif sale.step == "à confirmer" then
        return sendSale(true)
    end
    sale = nil
    ns.Say("Aucune réponse reçue. Test réinitialisé. Vérifie tes enchères avant de recommencer.")
end

ns.On("AUCTION_HOUSE_AUCTION_CREATED", function(auctionID)
    if not sale or sale.step == "prêt" then
        return -- enchère posée par le joueur, hors test
    end
    sale, ns.pending = nil, nil
    ns.store.auctionID = auctionID
    ns.store.cancelReady = nil
    ns.Set("H27", "INDETERMINE", "dépôt accepté. Annulation à tester")
    ns.Call("C_AuctionHouse.QueryOwnedAuctions", {})
    ns.Say("Enchère de test en ligne. Clique sur Annuler l'enchère test.")
end)

local function saleError(code)
    if sale and sale.step ~= "prêt" then
        sale, ns.pending = nil, nil
        ns.Set("H27", "INDETERMINE", "erreur HV " .. ns.Describe(code))
        ns.Say("L'hôtel des ventes a refusé : code " .. ns.Describe(code))
    end
end
ns.On("AUCTION_HOUSE_SHOW_ERROR", saleError)
ns.On("AUCTION_HOUSE_CLOSED", function()
    sale = nil
end)

function ns.TestCancel()
    local auctionID = ns.store.auctionID
    if not auctionID then
        return ns.Say("Aucune enchère de test en ligne.")
    end
    if not auctionHouseOpen() then
        return ns.Say("Ouvre l'hôtel des ventes.")
    end
    if not ns.store.cancelReady then
        ns.store.cancelReady = true
        ns.Call("C_AuctionHouse.QueryOwnedAuctions", {})
        local cost = ns.Call("C_AuctionHouse.GetCancelCost", auctionID)[1]
        return ns.Say("Va annuler l'enchère de test. Coût d'annulation : "
            .. ns.Describe(cost) .. " cuivre. Clique de nouveau pour annuler.")
    end
    ns.store.cancelReady = nil
    ns.store.cancelSent = true
    ns.pending = saleBlocked("Annulation")
    local mine = ns.pending
    local result = ns.Call("C_AuctionHouse.CancelAuction", auctionID)
    if ns.pending == mine and not result.ok then
        ns.pending = nil
        ns.Say("Erreur à l'annulation : " .. result.err)
    end
end

ns.On("AUCTION_CANCELED", function()
    if ns.store.auctionID and ns.store.cancelSent then
        ns.store.auctionID, ns.store.cancelSent, ns.pending = nil, nil, nil
        ns.Set("H27", "VRAIE", "dépôt et annulation acceptés sur clic")
        ns.Say("Dépôt et annulation validés. L'objet revient par courrier.")
    end
end)

---------------------------------------------------------------------------
-- Courrier de l'hôtel des ventes : H29. Une lettre par clic.
---------------------------------------------------------------------------

local mail

function ns.TestMail()
    if not (MailFrame and MailFrame:IsShown()) then
        return ns.Say("Ouvre une boîte aux lettres.")
    end
    if mail then
        return ns.Say("Relevé précédent en cours.")
    end
    for i = 1, ns.Call("GetInboxNumItems")[1] or 0 do
        local kind = ns.Call("GetInboxInvoiceInfo", i)[1]
        local header = ns.Call("GetInboxHeaderInfo", i)
        local money, cod = header[5], header[6]
        -- "seller" : vente conclue. Les lettres de joueurs n'ont pas de facture.
        if ns.State(kind) == "lisible" and kind == "seller"
            and ns.State(money) == "lisible" and money > 0 and (cod or 0) == 0 then
            local attempt = { before = GetMoney(), expected = money }
            mail = attempt
            ns.pending = { onBlocked = function(name)
                mail = nil
                ns.Set("H29", "FAUSSE", "relevé refusé : " .. name)
                ns.Say("Relevé refusé par le client.")
            end }
            ns.Call("TakeInboxMoney", i)
            C_Timer.After(5, function()
                if mail == attempt then
                    mail, ns.pending = nil, nil
                    ns.Set("H29", "INDETERMINE", "aucun or reçu en 5 s")
                    ns.Say("Aucun or reçu. Réessaie.")
                end
            end)
            return
        end
    end
    ns.Say("Aucune vente HV à relever dans le courrier.")
end

ns.On("PLAYER_MONEY", function()
    if mail and GetMoney() - mail.before == mail.expected then
        mail, ns.pending = nil, nil
        ns.store.mails = (ns.store.mails or 0) + 1
        ns.Set("H29", "VRAIE", ns.store.mails .. " lettre(s) relevée(s) sur clic")
        ns.Say("Vente relevée (" .. ns.store.mails .. " sur 3).")
    end
end)
