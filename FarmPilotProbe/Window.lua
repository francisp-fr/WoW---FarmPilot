-- Fenêtre, rapport et commandes.
local _, ns = ...

local COLORS = {
    VRAIE = "ff60b060", FAUSSE = "ffd06050", INDETERMINE = "ffd0a040",
    CONTRADICTOIRE = "ffff8000",
}
local ROW_HEIGHT = 22
local window, reportFrame

---------------------------------------------------------------------------
-- Rapport. Aucun nom de personnage, de royaume ni de joueur.
---------------------------------------------------------------------------

local function append(lines, title, list)
    lines[#lines + 1] = ""
    lines[#lines + 1] = "== " .. title .. " =="
    if #list == 0 then
        lines[#lines + 1] = "aucun"
    end
    for _, text in ipairs(list) do
        lines[#lines + 1] = text
    end
end

function ns.Report()
    local version, build, _, interface = GetBuildInfo()
    local class = ns.Call("UnitClassBase", "player")[1]
    local lines = {
        "FarmPilotProbe " .. ns.VERSION,
        "Client " .. ns.Describe(version) .. "." .. ns.Describe(build)
            .. " ; interface " .. ns.Describe(interface)
            .. " ; projet " .. ns.Describe(WOW_PROJECT_ID)
            .. " ; langue " .. GetLocale()
            .. " ; macOS " .. ns.Describe(ns.Call("IsMacClient")[1]),
        "Classe " .. ns.Describe(class)
            .. " ; niveau " .. ns.Describe(ns.Call("UnitLevel", "player")[1])
            .. " ; chargements " .. ns.db.loads,
    }
    local list = {}
    for _, h in ipairs(ns.HYPOTHESES) do
        local r = ns.store.results[h[1]]
        list[#list + 1] = h[1] .. " ; " .. (r and r.status or
            (h[3] == "hors jeu" and "HORS JEU" or "NON TESTEE")) .. " ; " .. h[2]
            .. (r and (" ; " .. r.evidence .. " ; " .. r.context .. " ; " .. r.at) or "")
    end
    append(lines, "Hypothèses", list)

    list = {}
    for name, text in pairs(ns.store.samples) do
        list[#list + 1] = name .. " : " .. text
    end
    table.sort(list)
    append(lines, "Observations par contexte", list)

    list = {}
    for _, path in ipairs(ns.API) do
        if ns.Resolve(path) == nil then
            list[#list + 1] = path
        end
    end
    append(lines, "API absentes (" .. #ns.API .. " vérifiées)", list)
    append(lines, "Événements refusés", ns.badEvents)
    append(lines, "Actions bloquées", ns.store.blocked)
    append(lines, "Erreurs internes", ns.store.errors)
    -- "|" serait interprété par la zone de texte.
    return (table.concat(lines, "\n"):gsub("|", "/"))
end

---------------------------------------------------------------------------
-- Fenêtre
---------------------------------------------------------------------------

local function newFrame(name, width, height)
    local f = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    f:SetSize(width, height)
    f:SetPoint("CENTER")
    f:SetFrameStrata("HIGH")
    f:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1,
    })
    f:SetBackdropColor(0.07, 0.06, 0.05, 0.95)
    f:SetBackdropBorderColor(0.45, 0.38, 0.28, 1)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT")
    f:Hide()
    return f
end

local function newText(parent, font, width)
    local text = parent:CreateFontString(nil, "OVERLAY", font)
    text:SetJustifyH("LEFT")
    text:SetWidth(width)
    return text
end

local function newButton(parent, label, width, onClick)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width, 20)
    button:SetText(label)
    button:SetScript("OnClick", onClick)
    return button
end

local function newScroll(parent, top, bottom)
    local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 12, top)
    scroll:SetPoint("BOTTOMRIGHT", -32, bottom)
    return scroll
end

function ns.ShowReport()
    if not reportFrame then
        reportFrame = newFrame("FarmPilotProbeReport", 760, 520)
        reportFrame:SetFrameStrata("DIALOG")
        local title = newText(reportFrame, "GameFontNormal", 700)
        title:SetPoint("TOPLEFT", 12, -10)
        title:SetText("Clique dans le texte. Cmd+A, puis Cmd+C (Ctrl sous Windows).")
        local scroll = newScroll(reportFrame, -34, 12)
        local edit = CreateFrame("EditBox", nil, scroll)
        edit:SetMultiLine(true)
        edit:SetAutoFocus(false)
        edit:SetFontObject("ChatFontNormal")
        edit:SetWidth(700)
        edit:SetScript("OnEscapePressed", edit.ClearFocus)
        scroll:SetScrollChild(edit)
        reportFrame.edit = edit
    end
    reportFrame:Show()
    reportFrame.edit:SetText(ns.Report())
    reportFrame.edit:SetFocus()
    reportFrame.edit:HighlightText()
end

local function build()
    window = newFrame("FarmPilotProbeWindow", 780, 560)
    local title = newText(window, "GameFontNormalLarge", 700)
    title:SetPoint("TOPLEFT", 12, -10)
    title:SetText("FarmPilot Probe " .. ns.VERSION .. "  -  " .. ns.BuildKey())

    local actions = {
        { "Repère carte", ns.TestMapPin }, { "Repère minimap", ns.TestMinimapPin },
        { "Ciblage souple", ns.ToggleSoftTarget }, { "Message", ns.TestMessage },
        { "Journal combat", ns.TestCombatLog }, { "ReloadUI", ns.TestReload },
        { "Poster test HV", ns.TestPost }, { "Annuler test HV", ns.TestCancel },
        { "Relever vente", ns.TestMail }, { "Mémoriser cible", ns.MarkTarget },
        { "Comparer cible", ns.CompareTarget }, { "Rapport", ns.ShowReport },
    }
    for i, action in ipairs(actions) do
        local column, line = (i - 1) % 6, math.floor((i - 1) / 6)
        -- Le clic appelle directement le test : le geste du joueur est préservé.
        local button = newButton(window, action[1], 122, function() action[2]() end)
        button:SetPoint("TOPLEFT", 12 + column * 126, -36 - line * 24)
    end

    window.message = newText(window, "GameFontHighlight", 750)
    window.message:SetPoint("BOTTOMLEFT", 12, 10)
    window.message:SetHeight(32)

    local scroll = newScroll(window, -92, 48)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(730, #ns.HYPOTHESES * ROW_HEIGHT)
    scroll:SetScrollChild(content)
    window.rows = {}
    for i, h in ipairs(ns.HYPOTHESES) do
        local row = CreateFrame("Frame", nil, content)
        row:SetSize(730, ROW_HEIGHT)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_HEIGHT)
        row:EnableMouse(true)
        local id = h[1]
        row.label = newText(row, "GameFontHighlightSmall", 440)
        row.label:SetPoint("LEFT", 2, 0)
        row.label:SetText(id .. "  " .. h[2])
        row.status = newText(row, "GameFontNormalSmall", 130)
        row.status:SetPoint("LEFT", 450, 0)
        if h[3] ~= "hors jeu" then
            newButton(row, "Oui", 44, function() ns.SetManual(id, true) end)
                :SetPoint("LEFT", 584, 0)
            newButton(row, "Non", 44, function() ns.SetManual(id, false) end)
                :SetPoint("LEFT", 630, 0)
            newButton(row, "X", 26, function() ns.Clear(id) end)
                :SetPoint("LEFT", 676, 0)
        end
        row:SetScript("OnEnter", function()
            local r = ns.store.results[id]
            GameTooltip:SetOwner(row, "ANCHOR_CURSOR")
            GameTooltip:SetText(id .. "  " .. h[2], 1, 1, 1, 1, true)
            GameTooltip:AddLine(r and (r.evidence .. " (" .. r.context .. ")")
                or "Aucune mesure. Type : " .. h[3], nil, nil, nil, true)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        window.rows[id] = row
    end
end

function ns.Refresh()
    if not (window and window:IsShown()) then
        return
    end
    for _, h in ipairs(ns.HYPOTHESES) do
        local r = ns.store.results[h[1]]
        local status = r and r.status or (h[3] == "hors jeu" and "HORS JEU" or "NON TESTEE")
        window.rows[h[1]].status:SetText("|c" .. (COLORS[status] or "ff909090")
            .. status .. "|r" .. (r and r.manual and " *" or ""))
    end
    window.message:SetText(ns.lastMessage or "* : avis du joueur. Survole une ligne pour la preuve.")
end

---------------------------------------------------------------------------
-- Commandes
---------------------------------------------------------------------------

SLASH_FARMPILOTPROBE1 = "/fpp"
SlashCmdList.FARMPILOTPROBE = function(input)
    local command, argument = input:lower():match("^(%S*)%s*(%S*)")
    if command == "rapport" then
        ns.ShowReport()
    elseif command == "effacer" and argument == "tout" then
        ns.store.results, ns.store.samples = {}, {}
        ns.store.blocked, ns.store.errors = {}, {}
        ns.Say("Résultats de ce build effacés.")
    elseif command == "" then
        if not window then
            build()
        end
        window:SetShown(not window:IsShown())
        ns.Snapshot()
        ns.Refresh()
    else
        ns.Say("/fpp : fenêtre. /fpp rapport : rapport. /fpp effacer tout : remise à zéro.")
    end
end
