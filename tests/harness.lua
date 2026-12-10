-- Mock just enough of the WoW API to drive SipCheck's fight logic outside the game.
local ADDON_DIR = ...
-- A secret value: any comparison or arithmetic on it raises an error, like the client. Tests look inside with W.Reveal.
local function Boom(what) return function() error(what .. " a secret value") end end
local secretMeta = { __tostring = function() return "<secret>" end,
    __eq = Boom("compared"), __lt = Boom("compared"), __le = Boom("compared"), __add = Boom("arithmetic on"),
    __sub = Boom("arithmetic on"), __mul = Boom("arithmetic on"), __div = Boom("arithmetic on"),
    __unm = Boom("arithmetic on"), __concat = Boom("concat of"), __index = Boom("indexed"), __len = Boom("length of"),
}
local function Secret(v) return setmetatable({ [secretMeta] = v }, secretMeta) end
local SECRET = Secret(nil)
-- secretMana: current mana hidden at all times (WoW Forever); max mana is only hidden in combat
local W = { now = 100, combat = false, secretCombat = true, secretMana = true, mana = 1000, maxMana = 1000, level = 10,
    timers = {}, units = {}, printed = {}, spellCosts = {}, noCostData = {} }
_G.W = W
function W.Secret(v) return Secret(v) end
function W.Reveal(v)
    if getmetatable(v) == secretMeta then return rawget(v, secretMeta) end
    return v
end

function issecretvalue(v) return getmetatable(v) == secretMeta end
local function S(v) if W.combat and W.secretCombat then return SECRET end return v end

function GetTime() return W.now end
function time() return 1700000000 end
function date() return "2026-12-04 12:00" end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function strsplit(sep, s)
    local out = {}
    for part in (s .. sep):gmatch("(.-)" .. sep:gsub("%p", "%%%0")) do out[#out + 1] = part end
    return table.unpack(out)
end
local realprint = print
function print(...)
    local parts = {}
    for i = 1, select("#", ...) do parts[#parts + 1] = tostring(select(i, ...)) end
    local line = table.concat(parts, " ")
    W.printed[#W.printed + 1] = line
    realprint("    | " .. line)
end
Enum = { PowerType = { Mana = 0 }, LuaCurveType = { Linear = 0, Step = 1 } }
SOUNDKIT = { ALARM_CLOCK_WARNING_2 = 1 }
function PlaySound() W.sounds = (W.sounds or 0) + 1 end
SELFKILLOTHER = "You have slain %s!"
UNITDIESOTHER = "%s dies."
StaticPopupDialogs = {}
function StaticPopup_Show() end
SlashCmdList = {}
YES, NO = "Yes", "No"

function InCombatLockdown() return W.combat end
function UnitAffectingCombat(u) return S(W.combat) end
function UnitPower(u) if W.secretMana then return Secret(W.mana) end return S(W.mana) end
function UnitPowerMax(u) return S(W.maxMana) end

-- curves: the game evaluates them against the hidden mana share; the result is secret too
C_CurveUtil = {}
function C_CurveUtil.CreateCurve()
    local c = { points = {} }
    function c:SetType(t) self.type = t end
    function c:AddPoint(x, y)
        self.points[#self.points + 1] = { x = x, y = y }
        table.sort(self.points, function(a, b) return a.x < b.x end)
    end
    return c
end
function UnitPowerPercent(u, kind, predicted, curve)
    local share = W.mana / W.maxMana
    if not curve then return Secret(share) end
    assert(curve.type == Enum.LuaCurveType.Step, "only step curves are mocked")
    local v = curve.points[1] and curve.points[1].y
    for _, p in ipairs(curve.points) do if share >= p.x then v = p.y end end
    return Secret(v)
end

-- spell costs: W.spellCosts[id] = mana; hidden in combat when W.secretCostInCombat, always when W.secretCostAlways
C_Spell = {}
function C_Spell.GetSpellPowerCost(id)
    if W.noCostData[id] then return nil end -- procs and internal spells: the real API gives nothing at all
    local cost = W.spellCosts[id]
    if cost == nil then return {} end
    if W.secretCostAlways or (W.combat and W.secretCostInCombat) then cost = Secret(cost) end
    return { { type = 0, name = "MANA", cost = cost, requiredAuraID = 0, hasRequiredAura = false } }
end
function UnitLevel(u)
    if u == "player" then return W.level end
    local m = W.units[u]; return m and S(m.level)
end
function UnitExists(u)
    if u == "player" then return true end
    if u:match("target$") and u ~= "target" then
        local m = W.units[u:sub(1, -7)]; return m ~= nil and m.targetsMe == true
    end
    return W.units[u] ~= nil
end
function UnitIsPlayer(u) return u == "player" end
function UnitGUID(u) local m = W.units[u]; return m and S(m.guid) end
function UnitName(u) local m = W.units[u]; return m and S(m.name) end
function UnitCreatureType(u) local m = W.units[u]; return m and S(m.ctype) end
function UnitClassification(u) local m = W.units[u]; return m and S(m.class) end
function UnitCanAttack(a, u) local m = W.units[u]; return m and S(not m.friendly) end
function UnitIsDead(u) local m = W.units[u]; return m and S(m.dead == true) end
function UnitIsDeadOrGhost(u) return u == "player" and (W.playerDead == true) end
function UnitIsTapDenied(u) local m = W.units[u]; return m and S(m.tapDenied == true) end
function UnitThreatSituation(p, u)
    local m = W.units[u]
    if not m or not m.threat then return nil end
    if W.combat and W.secretThreat then return SECRET end
    return 1
end
function UnitIsUnit(a, b)
    if b == "player" and a:match("target$") then
        local m = W.units[a:sub(1, -7)]; return S(m and m.targetsMe == true)
    end
    return false
end

C_Timer = {}
function C_Timer.After(d, fn) table.insert(W.timers, { at = W.now + d, fn = fn }) end
function C_Timer.NewTicker(d, fn)
    local t = { cancelled = false }
    function t:Cancel() self.cancelled = true end
    return t
end
-- moves the clock in 0.1 s steps, so timers that schedule further timers (retry loops) run as they would in game
function W.advance(sec)
    local stop = W.now + sec
    repeat
        W.now = math.min(stop, W.now + 0.1)
        local ran = true
        while ran do
            ran = false
            for i, t in ipairs(W.timers) do
                if t.at <= W.now + 1e-9 then table.remove(W.timers, i); t.fn(); ran = true; break end
            end
        end
    until W.now >= stop - 1e-9
end

-- frames
local function NewMock()
    local o = { scripts = {}, events = {}, text = "", shown = false }
    return setmetatable(o, { __index = function(t, k)
        if type(k) ~= "string" or not k:match("^%u") then return nil end -- fields (lowercase) are nil, like on real frames
        if k == "SetText" then return function(self, s) self.text = s end end
        if k == "SetAlpha" then return function(self, a) self.alpha = a end end
        if k == "SetTexture" then return function(self, t) self.texture = t end end
        if k == "GetText" then return function(self) return self.text end end
        if k == "GetStringWidth" or k == "GetLeft" or k == "GetTop" then return function() return 80 end end
        if k == "GetValue" or k == "GetFrameLevel" then return function() return 0 end end
        if k == "GetChecked" then return function() return false end end
        if k == "IsShown" then return function(self) return self.shown end end
        if k == "Show" then return function(self) self.shown = true end end
        if k == "Hide" then return function(self) self.shown = false end end
        if k == "SetShown" then return function(self, v) self.shown = v and true or false end end
        if k == "SetScript" then return function(self, n, f) self.scripts[n] = f end end
        if k == "RegisterEvent" or k == "RegisterUnitEvent" then
            return function(self, e) self.events[e] = true end
        end
        if k == "CreateFontString" or k == "CreateTexture" or k == "GetThumbTexture" then
            return function() return NewMock() end
        end
        return function() end
    end })
end
W.frames = {}
function CreateFrame(kind, name, parent, template)
    local f = NewMock()
    W.frames[#W.frames + 1] = f
    if name then _G[name] = f end
    return f
end
UIParent = NewMock()
TargetFrame = NewMock()
Settings = { RegisterCanvasLayoutCategory = function() return { GetID = function() return 1 end } end,
    RegisterAddOnCategory = function() end, OpenToCategory = function() end }

-- load the addon
local ns = {}
for _, file in ipairs({ "Core.lua", "Advisor.lua", "Options.lua" }) do
    local chunk = assert(loadfile(ADDON_DIR .. "/" .. file))
    chunk("SipCheck", ns)
end
W.ns = ns
local core = W.frames[1]
function W.fire(event, ...)
    if core.events[event] then core.scripts.OnEvent(core, event, ...) end
end
W.indicator = SipCheckIndicator
return W
