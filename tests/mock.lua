-- Client simulé, minimal. Un secret lève une erreur dès qu'on opère dessus.
-- Limite de Lua 5.1 : une comparaison ou un test booléen sur un secret n'est pas détecté.
local M = {}

local function forbid(name)
    return function() error("opération sur un secret : " .. name, 2) end
end
local secretMeta = {}
for _, op in ipairs({ "add", "sub", "mul", "div", "mod", "unm", "concat", "lt", "le",
    "len", "index", "newindex", "call", "tostring" }) do
    secretMeta["__" .. op] = forbid(op)
end

function M.secret()
    local value = newproxy(true)
    local mt = getmetatable(value)
    for k, v in pairs(secretMeta) do mt[k] = v end
    mt.__metatable = "secret"
    return value
end

-- Cadre d'interface : toute méthode inconnue est sans effet.
local frameMeta = {}
frameMeta.__index = function(_, key)
    if type(key) == "string" and key:match("^[A-Z]") then
        return function() end
    end
end

function M.new(options)
    options = options or {}
    local env = { frames = {}, timers = {}, printed = {} }
    local G = setmetatable({}, { __index = _G })
    env.G = G
    G._G = G

    local function newFrame()
        local f = setmetatable({ scripts = {}, events = {}, shown = true }, frameMeta)
        f.SetScript = function(self, name, fn) self.scripts[name] = fn end
        f.RegisterEvent = function(self, event)
            if options.badEvents and options.badEvents[event] then
                error("événement inconnu")
            end
            if options.forbidden and options.forbidden[event] then
                env.fire("ADDON_ACTION_FORBIDDEN", "FarmPilotProbe", "RegisterEvent()")
                return false
            end
            self.events[event] = true
            return true
        end
        f.Show = function(self) self.shown = true end
        f.Hide = function(self) self.shown = false end
        f.SetShown = function(self, v) self.shown = v end
        f.IsShown = function(self) return self.shown end
        f.IsMouseOver = function() return env.mouseOver end
        f.GetFrameLevel = function() return 1 end
        f.CreateFontString = function()
            local t = newFrame()
            t.SetText = function(self, v) self.text = v end
            return t
        end
        f.CreateTexture = newFrame
        f.CreateAnimationGroup = newFrame
        f.CreateAnimation = newFrame
        f.GetCanvas = newFrame
        f.SetText = function(self, v) self.text = v end
        env.frames[#env.frames + 1] = f
        return f
    end

    function env.fire(event, ...)
        local list = {}
        for _, f in ipairs(env.frames) do list[#list + 1] = f end
        for _, f in ipairs(list) do
            if f.events[event] and f.scripts.OnEvent then
                f.scripts.OnEvent(f, event, ...)
            end
        end
    end

    function env.runTimers()
        local pending = env.timers
        env.timers = {}
        for _, fn in ipairs(pending) do fn() end
    end

    env.now, env.combat, env.instance, env.money = 1000, false, "none", 0
    env.build = options.build or "71619"
    G.CreateFrame = function() return newFrame() end
    G.UIParent, G.Minimap, G.GameTooltip = newFrame(), newFrame(), newFrame()
    G.WorldMapFrame, G.MailFrame, G.AuctionHouseFrame = newFrame(), newFrame(), newFrame()
    G.SlashCmdList = {}
    G.print = function(text) env.printed[#env.printed + 1] = text end
    G.date = os.date
    G.time = function() return env.now end
    G.GetTime = function() return env.now end
    G.GetLocale = function() return "frFR" end
    G.GetBuildInfo = function() return "1.60.1", env.build, "", 16001 end
    G.InCombatLockdown = function() return env.combat end
    G.issecretvalue = function(v) return type(v) == "userdata" end
    G.IsInInstance = function() return env.instance ~= "none", env.instance end
    G.strsplit = function(sep, text)
        local parts = {}
        for part in (text .. sep):gmatch("(.-)%" .. sep) do parts[#parts + 1] = part end
        return unpack(parts)
    end
    G.C_Timer = {
        After = function(_, fn) env.timers[#env.timers + 1] = fn end,
        NewTicker = function(_, fn) env.ticker = fn end,
    }
    G.GetMoney = function() return env.money end

    function env.load(directory)
        local ns = {}
        env.ns = ns
        for line in io.lines(directory .. "/FarmPilotProbe.toc") do
            if line:match("%.lua%s*$") then
                local chunk = assert(loadfile(directory .. "/" .. line:gsub("%s+$", "")))
                setfenv(chunk, G)
                chunk("FarmPilotProbe", ns)
            end
        end
        env.fire("ADDON_LOADED", "FarmPilotProbe")
        return ns
    end

    return env
end

return M
