-- FarmPilotProbe : socle. Accès protégé aux API, stockage, bus d'événements.
-- Règle : une valeur du client est testée par IsSecret avant toute autre opération.
local ADDON, ns = ...

ns.ADDON = ADDON
ns.VERSION = "0.1.0"
ns.MAX_LOG = 20

---------------------------------------------------------------------------
-- Valeurs secrètes
---------------------------------------------------------------------------

function ns.IsSecret(value)
    if issecretvalue and issecretvalue(value) then
        return true
    end
    if type(value) == "table" and issecrettable and issecrettable(value) then
        return true
    end
    return false
end

-- "secret", "nil" ou "lisible".
function ns.State(value)
    if ns.IsSecret(value) then
        return "secret"
    end
    if value == nil then
        return "nil"
    end
    return "lisible"
end

-- Texte affichable. N'opère jamais sur un secret.
function ns.Describe(value)
    if ns.IsSecret(value) then
        return "<secret>"
    end
    if value == nil then
        return "nil"
    end
    if type(value) == "table" then
        return "<table>"
    end
    if type(value) == "number" and value ~= math.floor(value) then
        return string.format("%.4f", value)
    end
    -- "|" ouvre une séquence d'échappement dans le client.
    return (tostring(value):gsub("|", "/"))
end

-- Lecture d'un champ sans indexer un secret.
function ns.Field(object, key)
    if ns.IsSecret(object) or object == nil then
        return object
    end
    local ok, value = pcall(function() return object[key] end)
    if ok then
        return value
    end
    return nil
end

---------------------------------------------------------------------------
-- Résolution et appel d'API
---------------------------------------------------------------------------

-- "C_Map.GetMapInfo" -> fonction, ou nil si absente du client.
function ns.Resolve(path)
    local node = _G
    for part in path:gmatch("[^%.]+") do
        if type(node) ~= "table" then
            return nil
        end
        node = node[part]
    end
    return node
end

-- Renvoie une table : absent, ok, err, n (nombre de retours), [1..n].
function ns.Call(path, ...)
    local fn = ns.Resolve(path)
    if type(fn) ~= "function" then
        return { absent = true, ok = false, n = 0, err = "absente" }
    end
    local function pack(ok, ...)
        local result = { ok = ok, n = 0 }
        if ok then
            result.n = select("#", ...)
            for i = 1, result.n do
                result[i] = (select(i, ...))
            end
        else
            result.err = ns.Describe((...))
        end
        return result
    end
    return pack(pcall(fn, ...))
end

---------------------------------------------------------------------------
-- Contexte
---------------------------------------------------------------------------

function ns.InDungeon()
    local result = ns.Call("IsInInstance")
    local kind = result[2]
    if ns.IsSecret(kind) then
        return false
    end
    return kind == "party" or kind == "raid"
end

function ns.Context()
    local place = ns.InDungeon() and "instance" or "extérieur"
    local combat = InCombatLockdown() and "combat" or "hors combat"
    return place .. ", " .. combat
end

---------------------------------------------------------------------------
-- Stockage
---------------------------------------------------------------------------

function ns.BuildKey()
    local version, build = GetBuildInfo()
    return tostring(version) .. "." .. tostring(build)
end

-- Les résultats sont rangés par build : un résultat ne vaut que pour son build.
function ns.InitDB()
    ns.hadDB = type(FarmPilotProbeDB) == "table"
    ns.hadCharDB = type(FarmPilotProbeCharDB) == "table"
    FarmPilotProbeDB = ns.hadDB and FarmPilotProbeDB or {}
    FarmPilotProbeCharDB = ns.hadCharDB and FarmPilotProbeCharDB or {}
    local db = FarmPilotProbeDB
    db.schema = 1
    db.loads = (db.loads or 0) + 1
    db.builds = db.builds or {}
    local key = ns.BuildKey()
    db.builds[key] = db.builds[key] or {}
    local store = db.builds[key]
    store.results = store.results or {}
    store.samples = store.samples or {}
    store.blocked = store.blocked or {}
    store.errors = store.errors or {}
    store.entries = store.entries or {}
    ns.db = db
    ns.store = store
    ns.char = FarmPilotProbeCharDB
end

function ns.Log(list, text)
    if list[#list] == text then
        return
    end
    list[#list + 1] = text
    while #list > ns.MAX_LOG do
        table.remove(list, 1)
    end
end

-- Observation rangée par contexte. Dernière valeur conservée.
function ns.Sample(name, text)
    ns.store.samples[name .. " [" .. ns.Context() .. "]"] = text
end

---------------------------------------------------------------------------
-- Résultats
---------------------------------------------------------------------------

local DEFINITE = { VRAIE = true, FAUSSE = true }

-- Un avis du joueur prime sur la mesure.
-- Deux mesures opposées donnent CONTRADICTOIRE, jamais un écrasement muet.
function ns.Set(id, status, evidence)
    local results = ns.store.results
    local old = results[id]
    if old then
        if old.manual or old.status == "CONTRADICTOIRE" then
            return
        end
        if DEFINITE[old.status] then
            if not DEFINITE[status] then
                return
            end
            if old.status ~= status then
                evidence = old.status .. " (" .. old.evidence .. ") puis "
                    .. status .. " (" .. evidence .. ")"
                status = "CONTRADICTOIRE"
            end
        end
    end
    results[id] = {
        status = status,
        evidence = evidence,
        context = ns.Context(),
        at = date("%Y-%m-%d %H:%M"),
    }
    if ns.Refresh then
        ns.Refresh()
    end
end

function ns.SetManual(id, isTrue)
    local old = ns.store.results[id]
    ns.store.results[id] = {
        status = isTrue and "VRAIE" or "FAUSSE",
        evidence = "avis du joueur" .. (old and (" ; mesure : " .. old.status
            .. ", " .. old.evidence) or ""),
        context = ns.Context(),
        at = date("%Y-%m-%d %H:%M"),
        manual = true,
    }
    if ns.Refresh then
        ns.Refresh()
    end
end

function ns.Clear(id)
    ns.store.results[id] = nil
    if ns.Refresh then
        ns.Refresh()
    end
end

function ns.Say(text)
    ns.lastMessage = text
    print("|cffd0a060FarmPilot Probe|r : " .. text)
    if ns.Refresh then
        ns.Refresh()
    end
end

---------------------------------------------------------------------------
-- Événements. Un événement inconnu lève une erreur : pcall obligatoire.
---------------------------------------------------------------------------

local frame = CreateFrame("Frame")
local handlers = {}
ns.badEvents = {}

function ns.On(event, handler)
    if not handlers[event] then
        handlers[event] = {}
        local ok, registered = pcall(frame.RegisterEvent, frame, event)
        if not ok or registered == false then
            ns.badEvents[#ns.badEvents + 1] = event
        end
    end
    table.insert(handlers[event], handler)
end

frame:SetScript("OnEvent", function(_, event, ...)
    for _, handler in ipairs(handlers[event] or {}) do
        local ok, err = pcall(handler, ...)
        if not ok and ns.store then
            ns.Log(ns.store.errors, event .. " : " .. ns.Describe(err))
        end
    end
end)

ns.On("ADDON_LOADED", function(name)
    if name == ADDON then
        ns.InitDB()
    end
end)

---------------------------------------------------------------------------
-- Actions refusées par le client
---------------------------------------------------------------------------

-- ns.pending = { onBlocked = function(fnName) end } pendant un test sur clic.
local function onBlocked(kind)
    return function(culprit, fnName)
        if culprit ~= ADDON then
            return
        end
        ns.Log(ns.store.blocked, kind .. " : " .. ns.Describe(fnName))
        local pending = ns.pending
        if pending and pending.onBlocked then
            ns.pending = nil
            pending.onBlocked(ns.Describe(fnName))
        end
    end
end
ns.On("ADDON_ACTION_BLOCKED", onBlocked("BLOCKED"))
ns.On("ADDON_ACTION_FORBIDDEN", onBlocked("FORBIDDEN"))
