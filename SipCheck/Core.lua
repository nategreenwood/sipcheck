-- SipCheck: learns how much mana each kind of mob costs you to kill, then tells you before the next pull
-- whether you have enough or should drink first.
--
-- WoW Forever runs a modern client that hides many combat values from addons ("secret" values): they may be
-- shown by the client but never compared or used in arithmetic. Every read in this addon goes through Read(),
-- which turns a secret value (or an error) into nil, so nothing secret is ever compared.
--
-- Forever also hides your current mana from addons at all times (only your max mana is readable), so SipCheck never
-- reads it. How a kill is measured, without the combat log (blocked on Forever):
--   * Mana spent = the mana cost of every spell you cast in the fight (UNIT_SPELLCAST_SUCCEEDED), plus the ones cast
--     in the few seconds before combat started (your opener, a totem). Costs come from C_Spell.GetSpellPowerCost,
--     read after the fight when the client hides them in combat. Mana regenerated during the fight isn't
--     subtracted: what you want to know is how much mana to start the fight with.
--   * The mobs in the fight are the one you had targeted when combat started plus any unit (target, focus,
--     mouseover, soft target, nameplates) that has you on its threat list or is targeting you.
--   * A mob counts as killed when a unit showing it is seen dead (UnitIsDead), when the client reports its death
--     (UNIT_DIED / PARTY_KILL, where they exist), or from the "You have slain X!" / "X dies." chat lines.
--   * Fights where any of those mobs is still alive (you fled, it evaded), you died, or someone else had tagged
--     the mob are not recorded. Fights with several kills are split evenly between them (or skipped, see options).

local ADDON, ns = ...
ns.ADDON = ADDON

ns.DEFAULTS = {
    enabled = true,
    margin = 20,        -- safety margin: % on top of the expected cost
    minKills = 3,       -- kills of a mob (or of similar mobs) before giving a Drink / OK verdict
    multi = "split",    -- fights with several kills: "split" the mana evenly, or "skip" them
    report = true,      -- print one chat line per learned kill
    locked = true,      -- box position locked (click-through); /sc move unlocks it
    -- how the advice reads, here and in other addons that show it (Nate's Toolkit): Drink / OK as an "icon",
    -- a "word" or "none"; details: the cost after it, in your own words (format, see ns.Format)
    look = "icon",
    details = false,
    format = "~{cost} mana ({source})",
}
local SMOOTH = 0.25     -- weight of the newest kill once a mob has 4+ kills (exponential moving average)
local MAX_SPLIT = 4     -- fights with more kills than this are not recorded
local CAST_WINDOW = 6   -- casts this many seconds before combat starts count towards the fight (opener, totems)

-- First-sight guesses. Every learned kill is turned into "what a normal mob of your level would have cost" by
-- dividing out these factors; a new mob's guess multiplies them back in. Mob health is hidden on WoW Forever, so
-- level and rank are what there is to go on.
local LEVEL_STEP = 0.10 -- each level above yours costs about 10% more (more health, more misses and resists)
local RANK_FACTOR = { normal = 1, rare = 1.6, elite = 2.5 } -- bosses and ?? mobs get no guess
local TYPE_PRIOR = 3    -- kills of a creature type before its own average counts as much as the overall one
local MODEL_SMOOTH = 0.1 -- the overall average moves slowly: it covers every mob
ns.GUESS_EXTRA = 25     -- extra safety margin (percentage points) on a guess; shrinks as the mob gets kills
local GUESS_PRIOR = 2   -- a mob's own kills before they count as much as the guess

---------------------------------------------------------------------------
-- Secret-safe reads
---------------------------------------------------------------------------

local function IsSecret(v)
    if type(issecretvalue) ~= "function" then return false end
    local ok, s = pcall(issecretvalue, v)
    return ok and s == true
end
ns.IsSecret = IsSecret

local function Plain(v)
    if IsSecret(v) then return nil end
    return v
end
ns.Plain = Plain

-- First result of fn(...), or nil when the call fails or the result is secret.
local function Read(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(fn, ...)
    if not ok or IsSecret(v) then return nil end
    return v
end
ns.Read = Read

local MANA = (Enum and Enum.PowerType and Enum.PowerType.Mana) or 0

-- current, max mana; nil when hidden (on WoW Forever the current value is always hidden).
function ns.ManaNow()
    local cur = Read(UnitPower, "player", MANA)
    local max = Read(UnitPowerMax, "player", MANA)
    if type(cur) ~= "number" or type(max) ~= "number" then return nil end
    return cur, max
end

-- max mana, or nil when hidden or zero.
function ns.MaxMana()
    local max = Read(UnitPowerMax, "player", MANA)
    if type(max) ~= "number" or max <= 0 then return nil end
    return max
end

-- Mana cost of a spell, or nil when the client hides it right now and it hasn't been seen before. Costs are
-- remembered, so a spell first cast in combat (cost hidden) is priced from an earlier or later reading.
local costCache = {}
function ns.ManaCost(spellID)
    spellID = Plain(spellID)
    if type(spellID) ~= "number" then return nil end
    local getter = (C_Spell and C_Spell.GetSpellPowerCost) or GetSpellPowerCost
    local ok, costs = pcall(getter, spellID)
    if ok and type(costs) == "nil" then
        -- no cost data at all (procs, item and internal spells): it costs no mana
        costCache[spellID] = 0
        return 0
    end
    costs = ok and Plain(costs) or nil
    if type(costs) == "table" then
        local total, readable = 0, true
        for _, c in ipairs(costs) do
            if type(c) == "table" then
                local kind, pname = Plain(c.type), Plain(c.name)
                if kind == MANA or pname == "MANA" then
                    -- costs that only apply with an aura you don't have (e.g. a talent's proc) don't count
                    local aura, has = Plain(c.requiredAuraID), Plain(c.hasRequiredAura)
                    if not (type(aura) == "number" and aura ~= 0 and has == false) then
                        local v = Plain(c.cost)
                        if type(v) == "number" then total = total + v else readable = false end
                    end
                end
            end
        end
        if readable then
            costCache[spellID] = total
            return total
        end
    end
    return costCache[spellID]
end

function ns.InCombat()
    if InCombatLockdown and InCombatLockdown() then return true end
    return Read(UnitAffectingCombat, "player") == true
end

function ns.Say(msg) print("|cff66ccffSipCheck|r: " .. msg) end
function ns.Debug(msg)
    if ns.db and ns.db.debug then ns.Say("|cff999999" .. msg .. "|r") end
end

---------------------------------------------------------------------------
-- Saved data (per character)
---------------------------------------------------------------------------
-- SipCheckDB = {
--   settings = { ... },
--   npcs   = { [npcID] = { name, ctype, class, level, n, avg, last, t } },
--   groups = { ["Beast|normal|+1"] = { n, avg, last, t }, ["*|normal|+1"] = ... },  -- fallbacks
--   names  = { [mob name] = npcID },  -- lets a mob be recognised by name when its GUID is hidden
-- }

local function InitDB()
    if type(SipCheckDB) ~= "table" then SipCheckDB = {} end
    local db = SipCheckDB
    db.version = 2
    db.probe = nil -- 1.x kept a "mana readable in combat" probe here; 2.0 doesn't read mana
    if type(db.settings) ~= "table" then db.settings = {} end
    for k, v in pairs(ns.DEFAULTS) do
        if db.settings[k] == nil then db.settings[k] = v end
    end
    if type(db.npcs) ~= "table" then db.npcs = {} end
    if type(db.groups) ~= "table" then db.groups = {} end
    if type(db.names) ~= "table" then db.names = {} end
    ns.db = db
end

function ns.ResetData()
    wipe(ns.db.npcs)
    wipe(ns.db.groups)
    wipe(ns.db.names)
    ns.db.model = nil
    ns.Say("learned mana costs cleared for this character.")
    if ns.UpdateAdvice then ns.UpdateAdvice() end
end

---------------------------------------------------------------------------
-- Mobs
---------------------------------------------------------------------------

local function NpcID(guid)
    if type(guid) ~= "string" then return nil end
    local kind, _, _, _, _, id = strsplit("-", guid)
    if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
    return tonumber(id)
end

local CLASS = {
    normal = "normal", trivial = "normal", minus = "normal",
    elite = "elite", rareelite = "elite", rare = "rare", worldboss = "boss",
}

-- Mob level relative to yours, clamped to -4..+4; "skull" for ?? mobs.
local function LevelBucket(level)
    if type(level) ~= "number" then return nil end
    if level < 0 then return "skull" end
    local me = Read(UnitLevel, "player")
    if type(me) ~= "number" then return nil end
    local d = math.max(-4, math.min(4, level - me))
    return d > 0 and ("+" .. d) or tostring(d)
end

-- What can be read about a unit if it is an NPC (any reaction). nil for players, pets and unknown units.
-- Fields may be nil when the client hides them.
local typeByName = {} -- creature type seen per mob name this session (a "You have slain" line has only the name)

local function Identify(unit)
    if Read(UnitExists, unit) ~= true then return nil end
    if Read(UnitIsPlayer, unit) == true then return nil end
    local guid = Read(UnitGUID, unit)
    if type(guid) ~= "string" then guid = nil end
    local npc = NpcID(guid)
    if guid and not npc then return nil end -- a player, pet or object
    local name = Read(UnitName, unit)
    if type(name) ~= "string" or name == "" then name = nil end
    if not guid and not name then return nil end
    if not npc and name then npc = ns.db.names[name] end
    if npc and name then ns.db.names[name] = npc end
    local level = Read(UnitLevel, unit)
    if type(level) ~= "number" then level = nil end
    local ctype = Read(UnitCreatureType, unit)
    if type(ctype) ~= "string" or ctype == "" then ctype = nil end
    if ctype and name then typeByName[name] = ctype end
    local class = Read(UnitClassification, unit)
    return {
        key = guid or ("name:" .. name),
        guid = guid, npc = npc, name = name, level = level, ctype = ctype,
        class = CLASS[type(class) == "string" and class or ""],
        rel = LevelBucket(level),
    }
end
ns.Identify = Identify

-- Identify(), but only for living mobs you can attack.
function ns.Describe(unit)
    if Read(UnitCanAttack, "player", unit) == false then return nil end
    if Read(UnitIsDead, unit) == true then return nil end
    return Identify(unit)
end

-- Fallback buckets for a mob: same creature type + classification + relative level, then any type.
local function GroupKeys(d)
    local class, rel = d.class or "normal", d.rel or "?"
    local keys = {}
    if d.ctype then keys[#keys + 1] = d.ctype .. "|" .. class .. "|" .. rel end
    keys[#keys + 1] = "*|" .. class .. "|" .. rel
    return keys
end
ns.GroupKeys = GroupKeys

local function AddSample(rec, cost, smooth)
    rec.n = (rec.n or 0) + 1
    local w = math.max(1 / rec.n, smooth or SMOOTH) -- plain mean for the first kills, then recent kills weigh more
    rec.avg = rec.avg and (rec.avg + (cost - rec.avg) * w) or cost
    rec.last = cost
    rec.t = time()
end

-- How much more than a normal mob of your level this one should cost; nil when there's no basis for a guess.
local function Factor(class, rel)
    local r = RANK_FACTOR[class or "normal"]
    if not r or type(rel) ~= "string" or rel == "skull" then return nil end
    local diff = tonumber((rel:gsub("^%+", "")))
    if not diff then return nil end
    return r * (1 + LEVEL_STEP) ^ diff
end
ns.Factor = Factor

-- Totems and wards (a Razormane Seer's Healing Ward) die in the fight but aren't what you came to kill.
local TOTEM = { Totem = true, ["Tótem"] = true, ["Тотем"] = true, ["图腾"] = true, ["圖騰"] = true, ["토템"] = true }
-- The creature type is often hidden in combat, and a ward never targets you, so it is usually known only from the
-- "You have slain Healing Ward IV!" line: the name is the fallback.
local function IsTotem(m)
    local ctype = m.ctype or (m.name and typeByName[m.name])
    if ctype then return TOTEM[ctype] == true end
    local name = m.name
    return type(name) == "string" and (name:find("%f[%a]Totem%f[%A]") or name:find("%f[%a]Ward%f[%A]")) ~= nil
end
ns.IsTotem = IsTotem

-- db.model = { n, avg = cost of a normal mob at your level, types = { [creature type] = { n, avg } } }.
-- Built from the fallback groups the first time, so kills learned before it existed count too.
local function Model()
    local db = ns.db
    if type(db.model) == "table" then return db.model end
    local model = { n = 0, types = {} }
    local sum = 0
    for key, g in pairs(db.groups) do
        local ctype, class, rel = strsplit("|", key)
        local f = Factor(class, rel)
        if f and g.n and g.avg then
            if ctype == "*" then
                model.n, sum = model.n + g.n, sum + g.n * g.avg / f
            elseif ctype then
                local t = model.types[ctype] or { n = 0, sum = 0 }
                t.n, t.sum = t.n + g.n, t.sum + g.n * g.avg / f
                model.types[ctype] = t
            end
        end
    end
    if model.n > 0 then model.avg = sum / model.n end
    for _, t in pairs(model.types) do t.avg = t.sum / t.n; t.sum = nil end
    db.model = model
    return model
end

local function LearnModel(m, cost)
    local f = Factor(m.class, m.rel)
    if not f then return end
    local model = Model()
    AddSample(model, cost / f, MODEL_SMOOTH)
    if m.ctype then
        model.types[m.ctype] = model.types[m.ctype] or {}
        AddSample(model.types[m.ctype], cost / f)
    end
end

-- A first-sight guess for this mob from every kill so far: cost, kills behind it. nil when there's too little to go
-- on or the mob is a boss, a ?? or of unknown level.
function ns.Guess(d)
    local model = Model()
    if not model.avg or (model.n or 0) < ns.db.settings.minKills then return nil end
    local f = Factor(d.class, d.rel)
    if not f then return nil end
    local base = model.avg
    local t = d.ctype and model.types[d.ctype]
    if t and t.n and t.avg then base = (t.n * t.avg + TYPE_PRIOR * base) / (t.n + TYPE_PRIOR) end
    return base * f, model.n
end

local function Learn(m, cost)
    local db, rec = ns.db, nil
    if m.npc then
        rec = db.npcs[m.npc] or {}
        db.npcs[m.npc] = rec
        rec.name = m.name or rec.name
        rec.ctype = m.ctype or rec.ctype
        rec.class = m.class or rec.class
        rec.level = m.level or rec.level
        AddSample(rec, cost)
    end
    local group
    for _, k in ipairs(GroupKeys(m)) do
        local g = db.groups[k] or {}
        db.groups[k] = g
        AddSample(g, cost)
        group = group or g
    end
    LearnModel(m, cost)
    return rec or group
end

-- Expected mana to kill this mob: cost, kills behind it, source, learning (true when there are fewer kills than
-- the minimum), extra margin (percentage points, for guesses). nil when nothing is known. Sources:
--   "mob"      this mob's own kills          "similar"  same type, rank and level compared with yours
--   "guess"    worked out from every kill (first sight)
--   "mobguess" this mob's first kills blended with the guess
function ns.Estimate(d)
    local db, need = ns.db, ns.db.settings.minKills
    local rec = d.npc and db.npcs[d.npc]
    if rec and rec.n >= need then return rec.avg, rec.n, "mob", false, 0 end
    local keys = GroupKeys(d)
    for _, k in ipairs(keys) do
        local g = db.groups[k]
        if g and g.n >= need then return g.avg, g.n, "similar", false, 0 end
    end
    local guess = ns.Guess(d)
    if guess then
        if rec then
            local w = rec.n / (rec.n + GUESS_PRIOR)
            return rec.avg * w + guess * (1 - w), rec.n, "mobguess", false, ns.GUESS_EXTRA * (1 - w)
        end
        return guess, 0, "guess", false, ns.GUESS_EXTRA
    end
    if rec then return rec.avg, rec.n, "mob", true end
    for _, k in ipairs(keys) do
        local g = db.groups[k]
        if g then return g.avg, g.n, "similar", true end
    end
    return nil
end

---------------------------------------------------------------------------
-- Fight tracking
---------------------------------------------------------------------------

local fight      -- the fight in progress
local finishing  -- a fight that just ended, waiting for its spell costs to be readable
local ticker
local recent = {} -- your casts out of combat, newest last: { id = spellID, t = GetTime(), guid = castGUID }
local lastTarget -- { d = Identify result, at = GetTime() } for the last living mob targeted out of combat

local function Active() return fight or finishing end

local function AddCast(f, id, guid)
    if guid then
        if f.guids[guid] then return end
        f.guids[guid] = true
    end
    f.casts[#f.casts + 1] = id
end

-- A spell you cast (UNIT_SPELLCAST_SUCCEEDED). In a fight it counts towards the fight; out of combat it is kept
-- for a few seconds in case a fight starts (the opener lands, the totem pulls).
local function OnCast(guid, spellID)
    spellID = Plain(spellID)
    if type(spellID) ~= "number" then return end
    guid = Plain(guid)
    if type(guid) ~= "string" then guid = nil end
    ns.ManaCost(spellID) -- remember its cost while it's readable
    if fight then
        AddCast(fight, spellID, guid)
        return
    end
    local now = GetTime()
    recent[#recent + 1] = { id = spellID, t = now, guid = guid }
    while recent[1] and now - recent[1].t > CAST_WINDOW do table.remove(recent, 1) end
end

-- Total mana cost of the fight's casts, and how many casts couldn't be priced.
local function FightCost(f)
    local total, missing = 0, 0
    for _, id in ipairs(f.casts) do
        local c = ns.ManaCost(id)
        if c then total = total + c else missing = missing + 1 end
    end
    return total, missing
end

local function Merge(m, d)
    for k, v in pairs(d) do
        if m[k] == nil then m[k] = v end
    end
end

local function FindMob(f, d)
    local m = f.mobs[d.key]
    if m then return m end
    if not d.name then return nil end
    if d.guid then
        -- first seen by name only (GUID hidden); now the GUID is readable: re-key it
        local o = f.mobs["name:" .. d.name]
        if o then
            f.mobs[o.key] = nil
            o.key, o.guid = d.key, d.guid
            f.mobs[d.key] = o
            return o
        end
    else
        for _, o in pairs(f.mobs) do
            if o.name == d.name then return o end
        end
    end
    return nil
end

local function AddMob(f, d)
    local m = {}
    Merge(m, d)
    f.mobs[d.key] = m
    return m
end

-- true when the unit has you on its threat list or is targeting you.
local function FightingMe(unit, f)
    local threat = Read(UnitThreatSituation, "player", unit)
    if type(threat) == "number" then
        f.threatSeen = true
        return true
    end
    return Read(UnitIsUnit, unit .. "target", "player") == true
end

local function Observe(unit, f)
    f = f or Active()
    if not f then return end
    local d = Identify(unit)
    if not d then return end
    local m = FindMob(f, d)
    local dead = Read(UnitIsDead, unit) == true
    local mine = not dead and FightingMe(unit, f)
    if not m then
        if not mine then return end -- a corpse or a bystander that was never part of this fight
        m = AddMob(f, d)
    end
    Merge(m, d)
    if dead then m.dead = true end
    if mine then m.confirmed = true end
    if Read(UnitIsTapDenied, unit) == true then m.tapDenied = true end
end

local SCAN_UNITS = { "target", "focus", "mouseover", "softenemy" }
local function Scan(f)
    for _, u in ipairs(SCAN_UNITS) do Observe(u, f) end
    for i = 1, 40 do
        local u = "nameplate" .. i
        if Read(UnitExists, u) == true then Observe(u, f) end
    end
end

local function DiedGUID(guid)
    local f = Active()
    guid = Plain(guid)
    if not f or type(guid) ~= "string" then return end
    local m = f.mobs[guid]
    if m then m.dead = true end
end

-- "You have slain %s!" / "%s dies." turned into Lua patterns.
local function ChatPattern(fmt)
    if type(fmt) ~= "string" then return nil end
    fmt = fmt:gsub("%%%d?%$?s", "\001")
    fmt = fmt:gsub("([%^%$%(%)%.%[%]%*%+%-%?%%])", "%%%1")
    return "^" .. (fmt:gsub("\001", "(.+)")) .. "$"
end
local SLAIN = ChatPattern(SELFKILLOTHER or "You have slain %s!")
local DIES = ChatPattern(UNITDIESOTHER or "%s dies.")

local function OnDeathChat(text)
    local f = Active()
    text = Plain(text)
    if not f or type(text) ~= "string" then return end
    local name = SLAIN and text:match(SLAIN)
    local mine = name ~= nil
    name = name or (DIES and text:match(DIES))
    if not name then return end
    f.deaths[name] = (f.deaths[name] or 0) + 1
    if mine then f.slain[name] = (f.slain[name] or 0) + 1 end
end

-- Mark mobs dead from the death chat lines. "You have slain X!" is always your kill, so a killing blow on a mob
-- that couldn't be identified during the fight (its name and GUID hidden) still counts as a kill; its details come
-- from the target you had before the pull when the name matches. "X dies." only marks mobs already known to be
-- in your fight, because it is also shown for other players' kills nearby.
local function ApplyDeaths(f)
    for name, count in pairs(f.deaths) do
        for _, m in pairs(f.mobs) do
            if count > 0 and m.name == name then
                m.dead = true
                count = count - 1
            end
        end
        local mine = math.min(count, f.slain[name] or 0)
        for i = 1, mine do
            local d = { key = "slain:" .. name .. ":" .. i, name = name, npc = ns.db.names[name],
                ctype = typeByName[name] }
            if lastTarget and lastTarget.d.name == name then
                Merge(d, lastTarget.d)
            end
            local m = AddMob(f, d)
            m.dead = true
        end
    end
end

-- The last fights and what became of them, kept in the saved data so a fight that wasn't learned can be explained
-- after the fact (/sc debug shows them as they happen).
local LOG_SIZE = 20
local function LogFight(f, line)
    local log = ns.db.log
    if type(log) ~= "table" then log = {}; ns.db.log = log end
    local mobs = {}
    for _, m in pairs(f.mobs) do
        mobs[#mobs + 1] = (m.name or "?") .. (m.dead and " (dead)" or m.confirmed and " (fighting)" or "")
    end
    local deaths = {}
    for name, n in pairs(f.deaths) do deaths[#deaths + 1] = name .. " x" .. n end
    log[#log + 1] = string.format("%s | %s | %d cast(s): %s | mobs: %s | death lines: %s", date("%H:%M:%S"), line,
        #f.casts, table.concat(f.casts, " "), table.concat(mobs, ", "), table.concat(deaths, ", "))
    while #log > LOG_SIZE do table.remove(log, 1) end
end

local function Skip(f, why)
    LogFight(f, "not learned: " .. why)
    ns.Debug("fight not learned: " .. why)
end

local function Resolve(f, spent, missing)
    if Read(UnitIsDeadOrGhost, "player") == true then return Skip(f, "you died") end
    if missing > 0 then
        local ids = {}
        for _, id in ipairs(f.casts) do
            if not ns.ManaCost(id) then ids[#ids + 1] = tostring(id) end
        end
        return Skip(f, "the mana cost of " .. missing .. " spell(s) couldn't be read (spell " ..
            table.concat(ids, ", ") .. ")")
    end
    Scan(f)
    ApplyDeaths(f)
    local dead, alive, totems = {}, 0, 0
    local useCandidates = not f.threatSeen -- threat unreadable: trust the mob you pulled
    for _, m in pairs(f.mobs) do
        if IsTotem(m) then
            if m.dead then totems = totems + 1 end
        elseif m.dead then
            dead[#dead + 1] = m
            if m.tapDenied then return Skip(f, (m.name or "a mob") .. " was tagged by someone else") end
        elseif m.confirmed or (m.candidate and useCandidates) then
            alive = alive + 1
        end
    end
    if #dead == 0 then return Skip(f, totems > 0 and "only a totem died" or "no kill seen") end
    if alive > 0 then return Skip(f, alive .. " mob(s) still alive (fled, evaded or ran)") end
    if #dead > 1 and ns.db.settings.multi == "skip" then
        return Skip(f, #dead .. " mobs killed (multi-mob fights off)")
    end
    if #dead > MAX_SPLIT then return Skip(f, #dead .. " mobs killed at once") end
    LogFight(f, string.format("learned: %d mana over %d kill(s)", math.floor(spent + 0.5), #dead))

    local share = spent / #dead
    local casts = #f.casts
    for _, m in ipairs(dead) do
        local rec = Learn(m, share)
        if ns.db.settings.report then
            local split = #dead > 1 and (", split " .. #dead .. " ways") or ""
            ns.Say(string.format("%s: %d mana (%d cast%s%s). Now ~%d over %d kill%s.", m.name or "unknown mob",
                math.floor(share + 0.5), casts, casts == 1 and "" or "s", split, math.floor(rec.avg + 0.5), rec.n,
                rec.n == 1 and "" or "s"))
        end
    end
end

local function BeginFight()
    fight = { t = GetTime(), mobs = {}, deaths = {}, slain = {}, casts = {}, guids = {} }
    local now = GetTime()
    for _, c in ipairs(recent) do
        if now - c.t <= CAST_WINDOW then AddCast(fight, c.id, c.guid) end
    end
    wipe(recent)
    local d = ns.Describe("target")
    if not d and lastTarget and Read(UnitExists, "target") == true and GetTime() - lastTarget.at < 30 then
        d = lastTarget.d -- in combat the target may already be unreadable: use what was seen just before
    end
    if d then
        local m = AddMob(fight, d)
        m.candidate = true -- the mob you pulled, unless it turns out not to be fighting you
    end
    Scan(fight)
    if ticker then ticker:Cancel() end
    ticker = C_Timer.NewTicker(0.5, function() if fight then Scan(fight) end end)
end

local function EndFight()
    local f = fight
    fight = nil
    if ticker then ticker:Cancel(); ticker = nil end
    if not f then return end
    finishing = f
    local tries = 0
    local function Try()
        tries = tries + 1
        local spent, missing = FightCost(f) -- costs hidden in combat may take a moment to become readable
        if missing == 0 or tries >= 10 or fight then
            if finishing == f then finishing = nil end
            Resolve(f, spent, missing)
            if ns.UpdateAdvice then ns.UpdateAdvice() end
        else
            C_Timer.After(0.2, Try)
        end
    end
    Try()
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local function CheckManaUser()
    local max = Read(UnitPowerMax, "player", MANA)
    ns.hasMana = not (type(max) == "number" and max <= 0)
end

local ev = CreateFrame("Frame")
ns.events = ev
for _, e in ipairs({
    "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
    "PLAYER_TARGET_CHANGED", "PLAYER_LEVEL_UP", "UPDATE_MOUSEOVER_UNIT", "NAME_PLATE_UNIT_ADDED",
    "NAME_PLATE_UNIT_REMOVED", "UNIT_HEALTH", "UNIT_THREAT_LIST_UPDATE", "CHAT_MSG_COMBAT_HOSTILE_DEATH",
}) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:RegisterUnitEvent("UNIT_POWER_UPDATE", "player")
ev:RegisterUnitEvent("UNIT_MAXPOWER", "player")
ev:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
-- not every client has these; registering a missing event raises an error
pcall(ev.RegisterEvent, ev, "UNIT_DIED")
pcall(ev.RegisterEvent, ev, "PARTY_KILL")

local function WatchedUnit(unit)
    return type(unit) == "string" and (unit == "target" or unit == "focus" or unit == "mouseover"
        or unit == "softenemy" or unit:sub(1, 9) == "nameplate")
end

ev:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        if ... == ADDON then
            InitDB()
            ev:UnregisterEvent("ADDON_LOADED")
        end
        return
    end
    if not ns.db then return end

    if event == "PLAYER_LOGIN" then
        -- before 2.3.0 a totem or ward that died in a fight was learned as a kill: drop those
        for id, r in pairs(ns.db.npcs) do
            if IsTotem({ ctype = r.ctype, name = r.name }) then ns.db.npcs[id] = nil end
        end
        CheckManaUser()
        if ns.InitUI then ns.InitUI() end
    elseif event == "PLAYER_ENTERING_WORLD" then
        C_Timer.After(3, function()
            CheckManaUser()
            if not ns.hasMana then
                ns.Debug("this character has no mana: nothing to learn.")
            elseif not ns.ManaNow() and not (ns.GateSupported and ns.GateSupported()) then
                ns.Say("this client can't compare your hidden mana, so SipCheck shows what each mob costs "
                    .. "without Drink or OK.")
            end
            if ns.UpdateAdvice then ns.UpdateAdvice() end
        end)
    elseif event == "PLAYER_REGEN_DISABLED" then
        if ns.db.settings.enabled and ns.hasMana then BeginFight() end
        if ns.UpdateAdvice then ns.UpdateAdvice() end
    elseif event == "PLAYER_REGEN_ENABLED" then
        EndFight()
        if ns.UpdateAdvice then ns.UpdateAdvice() end
    elseif event == "PLAYER_TARGET_CHANGED" then
        if fight then
            Observe("target", fight)
        else
            local d = ns.Describe("target")
            lastTarget = d and { d = d, at = GetTime() } or nil
            if finishing then Observe("target", finishing) end
        end
        if ns.UpdateAdvice then ns.UpdateAdvice(true) end
    elseif event == "UNIT_POWER_UPDATE" or event == "UNIT_MAXPOWER" then
        -- the value is hidden, but the game's Drink / OK comparison has to be redone
        if event == "UNIT_MAXPOWER" then CheckManaUser() end
        if ns.UpdateAdvice then ns.UpdateAdvice() end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        local _, guid, spellID = ...
        OnCast(guid, spellID)
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        if Active() then Observe("mouseover") end
    elseif event == "UNIT_HEALTH" or event == "UNIT_THREAT_LIST_UPDATE"
        or event == "NAME_PLATE_UNIT_ADDED" or event == "NAME_PLATE_UNIT_REMOVED" then
        local unit = ...
        if Active() and WatchedUnit(unit) then Observe(unit) end
        if event == "UNIT_HEALTH" and unit == "target" and not fight and ns.UpdateAdvice then ns.UpdateAdvice() end
    elseif event == "CHAT_MSG_COMBAT_HOSTILE_DEATH" then
        OnDeathChat((...))
    elseif event == "UNIT_DIED" then
        DiedGUID((...))
    elseif event == "PARTY_KILL" then
        local _, target = ...
        DiedGUID(target)
    elseif event == "PLAYER_LEVEL_UP" then
        if ns.UpdateAdvice then ns.UpdateAdvice() end
    end
end)
