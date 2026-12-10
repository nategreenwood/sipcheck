-- Fight scenarios for SipCheck, run by tests/run.js against the mocked API in tests/harness.lua.
-- As on WoW Forever, current mana is hidden at all times (W.secretMana); max mana and spell costs are readable
-- out of combat. Mana per kill comes from the costs of the spells cast.
local W = loadfile(HARNESS)(ADDON_DIR)
local ns = W.ns
local fails = 0
local function check(cond, msg)
    if cond then print("  ok   " .. msg) else fails = fails + 1; print("  FAIL " .. msg) end
end
local function Mob(id, name, extra)
    local m = { guid = "Creature-0-1-2-3-" .. id .. "-000" .. math.random(1000, 9999), name = name, level = 10,
        ctype = "Humanoid", class = "normal" }
    for k, v in pairs(extra or {}) do m[k] = v end
    return m
end
local nextSpell = 50000
-- you cast a spell costing `cost` mana
local function Cast(cost)
    nextSpell = nextSpell + 1
    W.spellCosts[nextSpell] = cost
    W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-4-5-" .. nextSpell, nextSpell)
end

W.fire("ADDON_LOADED", "SipCheck")
ns.db.npcs[9001] = { name = "Healing Ward IV", n = 4, avg = 222 } -- learned as a kill by an older version
ns.db.npcs[9002] = { name = "Razormane Warden", n = 1, avg = 300 }
W.fire("PLAYER_LOGIN")
check(ns.db.settings.look == "icon" and ns.db.settings.details == false, "new look: just the icon by default")
-- most checks below read the box's words and text: they start from that look (the icon is tested at the end)
ns.db.settings.look, ns.db.settings.details = "word", true
check(ns.db.npcs[9001] == nil and ns.db.npcs[9002] ~= nil, "a ward learned before is dropped at login, a Warden kept")
ns.db.npcs[9002] = nil
W.indicator = SipCheckIndicator
W.fire("PLAYER_ENTERING_WORLD")
W.advance(4)
ns.db.debug = true

print("== no 'can't' warning when the game can compare")
local warned = false
for _, line in ipairs(W.printed) do if line:find("can't compare") then warned = true end end
check(not warned, "no warning on a client with curves")

-- one solo kill: opener cast out of combat, the rest in combat, kill seen via chat + corpse
local function Kill(id, name, cost, opts)
    opts = opts or {}
    local opener = opts.opener or 50
    local mob = Mob(id, name, opts.mob)
    W.units.target = mob
    W.fire("PLAYER_TARGET_CHANGED")
    Cast(opener)
    W.advance(1)
    W.combat = true
    mob.threat = true; mob.targetsMe = true
    W.fire("PLAYER_REGEN_DISABLED")
    W.advance(2)
    for _, extra in ipairs(opts.adds or {}) do
        W.units["nameplate" .. extra.plate] = extra.mob
        W.fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. extra.plate)
    end
    Cast(cost - opener)
    if not opts.flee then
        mob.dead = true
        W.fire("CHAT_MSG_COMBAT_HOSTILE_DEATH", "You have slain " .. name .. "!")
        for _, extra in ipairs(opts.adds or {}) do
            local u = "nameplate" .. extra.plate
            if extra.line then
                extra.mob.dead = true
                W.fire("CHAT_MSG_COMBAT_HOSTILE_DEATH",
                    extra.line == "slain" and ("You have slain " .. extra.mob.name .. "!") or (extra.mob.name .. " dies."))
                W.fire("NAME_PLATE_UNIT_REMOVED", u) -- plates vanish on death
                W.units[u] = nil
            else
                -- survivor runs off / evades out of range before combat ends
                W.units[u] = nil
                W.fire("NAME_PLATE_UNIT_REMOVED", u)
            end
        end
    else
        W.units.target = nil
        W.fire("PLAYER_TARGET_CHANGED")
    end
    W.advance(5)
    W.combat = false
    W.fire("PLAYER_REGEN_ENABLED")
    W.advance(1)
    for k in pairs(W.units) do if k:match("^nameplate") then W.units[k] = nil end end
end

print("== first kill learned from spell costs (opener out of combat + casts in combat)")
Kill(1001, "Kobold Miner", 300)
check(ns.db.npcs[1001] and ns.db.npcs[1001].n == 1 and ns.db.npcs[1001].avg == 300, "first kill learned 300")
check(ns.db.probe == nil, "no 1.x mana probe kept")

print("== learning state")
W.units.target = Mob(1001, "Kobold Miner")
W.fire("PLAYER_TARGET_CHANGED")
check(W.indicator.shown, "indicator shown for a living hostile target")
check(W.indicator.status.text == "Learning" and W.indicator.detail.text:find("~300 mana %(1 kill%)"), "Learning ~300 (1 kill): " .. W.indicator.detail.text)
check(W.indicator.extra.text == "advice after 3 kills" and W.indicator.extra.shown, "detail line: " .. W.indicator.extra.text)
local learned = false
for _, line in ipairs(W.printed) do
    if line:find("Kobold Miner: 300 mana %(2 casts%)%. Now ~300 over 1 kill%.") then learned = true end
end
check(learned, "chat line for the learned kill")
W.combat = true; W.fire("PLAYER_REGEN_DISABLED"); check(not W.indicator.shown, "hidden in combat")
W.combat = false; W.fire("PLAYER_REGEN_ENABLED"); W.advance(1); check(W.indicator.shown, "back after combat")

Kill(1001, "Kobold Miner", 340)
Kill(1001, "Kobold Miner", 320)
local r = ns.db.npcs[1001]
check(r.n == 3 and math.abs(r.avg - 320) < 0.01, "three kills average 320, got " .. tostring(r.avg))

print("== a cast long before the pull doesn't count")
Cast(200)       -- a buff 20 s before the fight
W.advance(20)
Kill(1101, "Kobold Digger", 120)
check(ns.db.npcs[1101] and ns.db.npcs[1101].avg == 120, "only the opener and fight casts: 120, got " .. tostring(ns.db.npcs[1101] and ns.db.npcs[1101].avg))

print("== costs hidden in combat are read after the fight")
W.secretCostInCombat = true
Kill(1201, "Kobold Laborer", 260)
check(ns.db.npcs[1201] and ns.db.npcs[1201].avg == 260, "learned 260 with costs hidden in combat")
print("== a cost that stays hidden: fight skipped, not guessed")
W.secretCostAlways = true
Kill(1301, "Kobold Overseer", 400, { opener = 0 })
W.advance(3) -- SipCheck retries the costs for 2 s after combat before giving up
local why = W.printed[#W.printed]
check(ns.db.npcs[1301] == nil, "fight with an unreadable cost not recorded")
check(why:find("couldn't be read"), "debug says why: " .. why)
W.secretCostInCombat, W.secretCostAlways = false, false

print("== a proc with no cost data at all counts as free")
W.noCostData[49999] = true
W.units.target = Mob(1401, "Kobold Tunneler")
W.fire("PLAYER_TARGET_CHANGED")
Cast(60)
W.advance(1)
W.combat = true; W.units.target.threat = true; W.units.target.targetsMe = true
W.fire("PLAYER_REGEN_DISABLED")
W.advance(1)
W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-4-5-proc", 49999) -- e.g. a weapon imbue's proc
Cast(140)
W.units.target.dead = true
W.fire("CHAT_MSG_COMBAT_HOSTILE_DEATH", "You have slain Kobold Tunneler!")
W.advance(2)
W.combat = false; W.fire("PLAYER_REGEN_ENABLED"); W.advance(1)
check(ns.db.npcs[1401] and ns.db.npcs[1401].avg == 200, "learned 200 with a cost-less proc in the fight, got " ..
    tostring(ns.db.npcs[1401] and ns.db.npcs[1401].avg))

print("== the saved fight log says what happened to each fight")
local log = ns.db.log or {}
local sawSkip, sawLearn = false, false
for _, line in ipairs(log) do
    if line:find("not learned: the mana cost of %d+ spell%(s%) couldn.t be read %(spell [%d, ]+%)") then sawSkip = true end
    if line:find("learned: 200 mana over 1 kill%(s%)") and line:find("Kobold Tunneler %(dead%)") then sawLearn = true end
end
check(sawSkip, "skipped fight logged with the unreadable spell")
check(sawLearn, "learned fight logged with its mob: " .. tostring(log[#log]))
check(#log <= 20, "log kept short")

print("== advice: the game shows Drink below the threshold, OK from it up")
W.maxMana, W.mana = 1000, 350 -- need 320 * 1.2 = 384 of 1000
W.units.target = Mob(1001, "Kobold Miner")
W.fire("PLAYER_TARGET_CHANGED")
local est, n, src, learning = ns.Estimate(ns.Describe("target"))
check(est and not learning and src == "mob" and n == 3, "estimate from this mob with 3 kills")
local a = SipCheck.GetAdvice()
check(a and a.kind == "CHECK" and a.want == 384 and math.abs(a.threshold - 0.384) < 1e-9, "CHECK advice, want 384, threshold 0.384")
check(W.indicator.drink.shown and W.indicator.ok.shown and W.indicator.status.text == "", "both words placed, status empty")
check(W.Reveal(W.indicator.drink.alpha) == 1 and W.Reveal(W.indicator.ok.alpha) == 0, "350 of 1000: Drink visible, OK hidden")
check(W.indicator.extra.text == "need 384 of 1000", "detail: " .. W.indicator.extra.text)
W.mana = 400
W.fire("UNIT_POWER_UPDATE", "player")
check(W.Reveal(W.indicator.drink.alpha) == 0 and W.Reveal(W.indicator.ok.alpha) == 1, "after drinking to 400: OK visible")
W.mana = 1000
W.fire("UNIT_POWER_UPDATE", "player")
W.units.target.dead = true; W.fire("UNIT_HEALTH", "target"); check(not W.indicator.shown, "hidden for a dead target")

print("== a mob that costs more than a full bar: OK only when (nearly) full")
W.maxMana = 300
W.units.target = Mob(1001, "Kobold Miner")
W.fire("PLAYER_TARGET_CHANGED")
a = SipCheck.GetAdvice()
check(a.tight and a.threshold == 0.98, "tight, threshold 0.98")
W.mana = 300; W.fire("UNIT_POWER_UPDATE", "player")
check(W.Reveal(W.indicator.ok.alpha) == 1, "full bar: OK")
W.mana = 200; W.fire("UNIT_POWER_UPDATE", "player")
check(W.Reveal(W.indicator.drink.alpha) == 1, "two thirds: Drink")
W.maxMana, W.mana = 1000, 1000

print("== readable mana (other clients): SipCheck decides itself")
W.secretMana = false
W.mana = 350; W.fire("UNIT_POWER_UPDATE", "player")
check(W.indicator.status.text == "Drink" and not W.indicator.drink.shown, "status Drink: " .. W.indicator.extra.text)
W.mana = 1000; W.fire("UNIT_POWER_UPDATE", "player")
check(W.indicator.status.text == "OK", "status OK after drinking")
W.secretMana = true

print("== no way to compare: cost only")
local curveUtil = C_CurveUtil
C_CurveUtil = nil
W.fire("UNIT_POWER_UPDATE", "player")
check(SipCheck.GetAdvice().kind == "COST" and W.indicator.status.text == "Needs", "COST advice: " .. W.indicator.extra.text)
C_CurveUtil = curveUtil
W.fire("UNIT_POWER_UPDATE", "player")

print("== unknown mob of the same kind uses the similar-mob fallback")
W.units.target = Mob(2002, "Kobold Tunneler")
local est2, n2, src2, learn2 = ns.Estimate(ns.Describe("target"))
check(src2 == "similar" and not learn2, "fallback from similar mobs (~" .. math.floor(est2) .. ")")

print("== fled fight is skipped")
local before = ns.db.npcs[1001].n
Kill(1001, "Kobold Miner", 200, { flee = true })
check(ns.db.npcs[1001].n == before, "fled fight not recorded")

print("== two mobs (names hidden in combat): second kill known from 'You have slain', split evenly")
Kill(3003, "Gnoll Brute", 600, { adds = { { plate = 1, line = "slain", mob = Mob(3004, "Gnoll Mystic", { threat = true, targetsMe = true }) } } })
check(ns.db.npcs[3003] and ns.db.npcs[3003].avg == 300, "Gnoll Brute got half (300)")
check(ns.db.npcs[3004] == nil and ns.db.groups["*|normal|?"] and ns.db.groups["*|normal|?"].avg == 300,
    "never-identified Gnoll Mystic's half went to the unknown-mob fallback only")

print("== hidden add killed by someone/pet ('dies' line, never identified): counted against the main mob (known limit)")
Kill(5005, "Murloc", 400, { adds = { { plate = 2, line = "dies", mob = Mob(5006, "Murloc Oracle", { threat = true }) } } })
check(ns.db.npcs[5005] and ns.db.npcs[5005].avg == 400, "Murloc recorded alone")

print("== readable combat: add identified, dies line marks it dead, split")
W.secretCombat = false
Kill(5101, "Murloc Scout", 400, { adds = { { plate = 3, line = "dies", mob = Mob(5102, "Murloc Hunter", { threat = true, targetsMe = true }) } } })
check(ns.db.npcs[5101] and ns.db.npcs[5101].avg == 200 and ns.db.npcs[5102] and ns.db.npcs[5102].avg == 200, "split 200/200")

print("== readable combat: add survives (ran off) -> skipped")
Kill(5201, "Murloc Tidehunter", 400, { adds = { { plate = 4, mob = Mob(5202, "Murloc Coastrunner", { threat = true, targetsMe = true }) } } })
check(ns.db.npcs[5201] == nil, "fight with a surviving add not recorded")

print("== readable combat: other player's kill nearby ('dies', not fighting me) ignored")
W.units.nameplate9 = Mob(5301, "Stranger Mob")
Kill(5302, "Murloc Forager", 300)
W.units.nameplate9 = nil
check(ns.db.npcs[5302] and ns.db.npcs[5302].avg == 300 and ns.db.npcs[5301] == nil, "stranger mob not counted")

print("== multi-mob off")
ns.db.settings.multi = "skip"
Kill(6001, "Defias Thug", 500, { adds = { { plate = 4, line = "slain", mob = Mob(6002, "Defias Pillager", { threat = true }) } } })
check(ns.db.npcs[6001] == nil, "multi-mob fight skipped when the option is off")
ns.db.settings.multi = "split"
W.secretCombat = true

print("== melee-only kill costs nothing")
Kill(7001, "Wolf", 0, { opener = 0, mob = { ctype = "Beast" } })
check(ns.db.npcs[7001] and ns.db.npcs[7001].avg == 0, "learned 0")

print("== tagged by someone else")
Kill(8001, "Bear", 100, { mob = { tapDenied = true, ctype = "Beast" } })
check(ns.db.npcs[8001] == nil, "kill tagged by someone else not recorded (corpse checked after combat)")

print("== public API: another addon shows the advice")
for i = 1, 3 do Kill(9001, "Kobold Geomancer", 300) end
local got, accept, calls = nil, true, 0
local word = { drink = {}, ok = {} }
for _, t in pairs(word) do function t:SetAlpha(v) self.alpha = v end end
SipCheck.RegisterDisplay("Test", function(adv)
    got = adv; calls = calls + 1
    if adv and adv.kind == "CHECK" then SipCheck.ApplyVerdict(adv, word.drink, word.ok) end
    return accept and adv ~= nil
end)
check(SipCheck.API >= 2 and SipCheck.COLORS.DRINK and SipCheck.COLORS.OK, "API 2 with word colours")
W.mana = 1000
W.units.target = Mob(9001, "Kobold Geomancer")
W.fire("PLAYER_TARGET_CHANGED")
check(got and got.kind == "CHECK" and got.estimate == 300 and got.kills == 3 and got.text:find("~300 mana"),
    "display got CHECK ~300 (3 kills): " .. tostring(got and got.text))
check(W.Reveal(word.ok.alpha) == 1 and W.Reveal(word.drink.alpha) == 0, "ApplyVerdict: OK at full mana")
check(not W.indicator.shown, "own box hidden while the other addon shows it")
W.mana = 100
W.fire("UNIT_POWER_UPDATE", "player")
check(W.Reveal(word.drink.alpha) == 1, "display redone on a mana tick: Drink at 100")
accept = false
SipCheck.Refresh()
check(W.indicator.shown and W.Reveal(W.indicator.drink.alpha) == 1, "own box back when the other addon can't show it")
accept = true
SipCheck.Refresh()
W.combat = true; W.fire("PLAYER_REGEN_DISABLED")
check(got == nil and not W.indicator.shown, "display told to hide in combat")
local before = calls
W.fire("UNIT_POWER_UPDATE", "player"); W.fire("UNIT_POWER_UPDATE", "player")
check(calls == before, "no display calls on combat mana ticks")
W.combat = false; W.fire("PLAYER_REGEN_ENABLED"); W.advance(1)
check(got and got.kind == "CHECK", "advice back after combat")
check(SipCheck.ApplyVerdict({ kind = "LEARNING" }, word.drink, word.ok) == false, "ApplyVerdict refuses advice without a threshold")
SipCheck.UnregisterDisplay("Test")
check(W.indicator.shown, "own box shows after unregistering")
W.mana = 1000; W.fire("UNIT_POWER_UPDATE", "player")
W.units.target = nil; W.fire("PLAYER_TARGET_CHANGED")

print("== public API: advice for any unit (tooltips)")
check(type(SipCheck.GetAdviceFor) == "function", "GetAdviceFor exists")
W.units.mouseover = Mob(9001, "Kobold Geomancer")
local before = calls
local m = SipCheck.GetAdviceFor("mouseover")
check(m and m.kind == "CHECK" and m.estimate == 300 and m.kills == 3 and m.text == "~300 mana (3 kills)",
    "mouseover advice: " .. tostring(m and m.text))
check(SipCheck.ApplyVerdict(m, word.drink, word.ok) and W.Reveal(word.ok.alpha) == 1, "its verdict works too")
check(calls == before and SipCheck.GetAdvice() == nil, "no display calls, the target's advice untouched")
W.units.mouseover = Mob(9555, "Unknown Thing", { ctype = "Elemental", class = "elite" })
m = SipCheck.GetAdviceFor("mouseover")
check(m and m.guess and m.text:find("%(guess%)$"), "a mob like none learned: a first-sight guess. " .. tostring(m and m.text))
W.units.mouseover = Mob(9557, "Unknown Boss", { ctype = "Elemental", class = "worldboss" })
m = SipCheck.GetAdviceFor("mouseover")
check(m and m.kind == "LEARNING" and m.text == "no kills yet", "a boss never fought: no kills yet. " .. tostring(m and m.text))
W.units.mouseover = Mob(9556, "Kobold Tunneler")
m = SipCheck.GetAdviceFor("mouseover")
check(m and m.similar and m.text:find("similar mobs"), "an unseen mob like learned ones: " .. tostring(m and m.text))
W.units.mouseover = Mob(9001, "Kobold Geomancer", { friendly = true })
check(SipCheck.GetAdviceFor("mouseover") == nil, "a mob you can't attack: nil")
W.units.mouseover = Mob(9001, "Kobold Geomancer", { dead = true })
check(SipCheck.GetAdviceFor("mouseover") == nil, "a dead mob: nil")
W.units.mouseover = Mob(9001, "Kobold Geomancer")
W.combat = true
check(SipCheck.GetAdviceFor("mouseover") == nil, "in combat: nil")
W.combat = false
check(SipCheck.GetAdviceFor("nothing") == nil and SipCheck.GetAdviceFor(nil) == nil and SipCheck.GetAdviceFor(5) == nil,
    "missing unit or bad argument: nil")
W.units.mouseover = nil

print("== options panel: sections, where the advice goes, move the box")
local panel = ns.optionsPanel
check(pcall(panel.scripts.OnShow, panel), "panel builds")
panel.shown = true
check(panel.where.text:find("^SipCheck's own box"), "no other display: own box. " .. panel.where.text)
check(not panel.link.shown, "no link button without another addon's options")
check(panel.move.text == "Move box", "move button: " .. panel.move.text)
panel.move.scripts.OnClick(panel.move)
check(not ns.db.settings.locked and panel.move.text == "Done moving" and W.indicator.shown, "Move box unlocks and shows the box")
panel.move.scripts.OnClick(panel.move)
check(ns.db.settings.locked and panel.move.text == "Move box", "Done moving locks it again")
local opened, plateOn = 0, true
SipCheck.RegisterDisplay("Plates", function() return false end, {
    where = "under your target's nameplate", shows = function() return plateOn end,
    options = function() opened = opened + 1 end })
panel.scripts.OnShow(panel)
check(panel.where.text:find("^Under your target's nameplate %(Plates%)"), "where: " .. panel.where.text)
check(panel.link.shown and panel.link.text == "Plates options", "link to the other addon's options")
panel.link.scripts.OnClick(panel.link)
check(opened == 1, "link opens its options")
plateOn = false
panel.scripts.OnShow(panel)
check(panel.where.text:find("^SipCheck's own box") and panel.where.text:find("Plates can show it"),
    "other display turned off: own box, with a pointer. " .. panel.where.text)
SipCheck.RegisterDisplay("Old", function() return false end) -- 2.0-style call without info still works
check(#ns.Displays() == 2, "a display registered without info is listed")
SipCheck.UnregisterDisplay("Plates"); SipCheck.UnregisterDisplay("Old")
panel.shown = false
check(type(SipCheck.OpenOptions) == "function" and pcall(SipCheck.OpenOptions), "SipCheck.OpenOptions runs")

print("== status and slash commands run")
SlashCmdList.SIPCHECK("status")
SlashCmdList.SIPCHECK("status kobold")
SlashCmdList.SIPCHECK("probe")
local probeLine = W.printed[#W.printed]
check(probeLine:find("current mana hidden") and probeLine:find("max mana readable") and probeLine:find("shown by the game"),
    "probe: " .. probeLine)
local statusLine
SlashCmdList.SIPCHECK("status")
for _, line in ipairs(W.printed) do if line:find("^  Out of combat: current mana hidden") then statusLine = line end end
check(statusLine ~= nil, "status includes the client line")
SlashCmdList.SIPCHECK("margin 30")
check(ns.db.settings.margin == 30, "margin set to 30")
SlashCmdList.SIPCHECK("unlock")
check(W.indicator.shown and not ns.db.settings.locked, "unlocked box shown")
SlashCmdList.SIPCHECK("lock")
check(ns.db.settings.locked, "/sc lock")
SlashCmdList.SIPCHECK("move")
check(not ns.db.settings.locked and W.indicator.shown, "/sc move unlocks")
SlashCmdList.SIPCHECK("move")
check(ns.db.settings.locked, "/sc move again locks")
SlashCmdList.SIPCHECK("help")
ns.ResetData()
check(next(ns.db.npcs) == nil, "reset cleared data")

print("== a totem that dies in the fight isn't a kill (a Razormane Seer's Healing Ward)")
SlashCmdList.SIPCHECK("margin 20")
W.maxMana, W.mana = 1000, 1000
local ward = Mob(3001, "Healing Ward IV", { ctype = "Totem", threat = true })
Kill(2001, "Razormane Seer", 280, { adds = { { plate = 3, mob = ward, line = "slain" } } })
check(ns.db.npcs[2001] and ns.db.npcs[2001].avg == 280, "all 280 mana goes to the Seer, got " ..
    tostring(ns.db.npcs[2001] and ns.db.npcs[2001].avg))
check(ns.db.npcs[3001] == nil, "the ward isn't learned as a kill")

print("== first sight: no guess until a few kills of anything")
local plainstrider = Mob(2101, "Plainstrider", { ctype = "Beast", level = 12 })
check(ns.Guess(ns.Describe("target") or { class = "normal", rel = "+2" }) == nil, "no guess after 1 kill")
Kill(2001, "Razormane Seer", 280)
Kill(2001, "Razormane Seer", 280)

print("== first sight: a new mob is guessed from every kill so far")
W.units.target = plainstrider
W.fire("PLAYER_TARGET_CHANGED")
local adv = SipCheck.GetAdvice()
check(adv and adv.guess and adv.kind == "CHECK", "a verdict on first sight: " .. tostring(adv and adv.kind))
check(adv and adv.estimate == 339, "280 a normal mob of your level, x1.1 per level above: ~339, got " ..
    tostring(adv and adv.estimate))
check(adv and adv.text == "~339 mana (guess)", "text says it's a guess: " .. tostring(adv and adv.text))
check(adv and math.abs(adv.threshold - 338.8 * 1.45 / 1000) < 0.001, "margin 20 + 25 on a guess: " ..
    tostring(adv and adv.threshold))
W.mana = 480; W.fire("UNIT_POWER_UPDATE", "player")
check(W.Reveal(W.indicator.drink.alpha) == 1 and W.Reveal(W.indicator.ok.alpha) == 0, "Drink at 480 of 1000")
W.mana = 500; W.fire("UNIT_POWER_UPDATE", "player")
check(W.Reveal(W.indicator.ok.alpha) == 1, "OK at 500 of 1000")

print("== first sight: rank scales the guess, bosses and ?? mobs get none")
W.units.target = Mob(2201, "Kolkar Brute", { class = "elite" })
W.fire("PLAYER_TARGET_CHANGED")
adv = SipCheck.GetAdvice()
check(adv and adv.estimate == 700, "elite of your level: 280 x 2.5 = 700, got " .. tostring(adv and adv.estimate))
W.units.target = Mob(2301, "Big Boss", { class = "worldboss" })
W.fire("PLAYER_TARGET_CHANGED")
adv = SipCheck.GetAdvice()
check(adv and adv.kind == "LEARNING" and not adv.guess, "no guess for a boss")
W.units.target = Mob(2302, "Skull Mob", { level = -1 })
W.fire("PLAYER_TARGET_CHANGED")
adv = SipCheck.GetAdvice()
check(adv and adv.kind == "LEARNING", "no guess for a ?? mob")

print("== a mob's first kill is blended with the guess")
Kill(2101, "Plainstrider", 300, { mob = { ctype = "Beast", level = 12 } })
W.units.target = Mob(2101, "Plainstrider", { ctype = "Beast", level = 12 })
W.fire("PLAYER_TARGET_CHANGED")
local est, n, src, learning, extra = ns.Estimate(ns.Describe("target"))
check(src == "mobguess" and n == 1 and not learning, "blended after 1 kill: " .. tostring(src))
check(est > 300 and est < 330, "between its kill (300) and the guess: " .. tostring(est))
check(math.abs(extra - 25 * 2 / 3) < 0.01, "extra margin shrinks with its kills: " .. tostring(extra))
adv = SipCheck.GetAdvice()
check(adv and adv.text:find("%(1 kill %+ guess%)"), "text: " .. tostring(adv and adv.text))

print("== the guess is rebuilt from data learned before it existed")
local before = ns.Guess(ns.Describe("target"))
ns.db.model = nil
local after = ns.Guess(ns.Describe("target"))
check(after and math.abs(after - before) / before < 0.15, string.format("rebuilt from the groups: %.0f vs %.0f",
    after or -1, before))
SlashCmdList.SIPCHECK("status")
local guessLine = false
for _, line in ipairs(W.printed) do if line:find("First%-sight guess: ~%d+ mana") then guessLine = true end end
check(guessLine, "/sc status shows the first-sight baseline")

print("== Look: the icon, the details, and what other addons read")
W.units.target = Mob(9001, "Kobold Geomancer")
W.mana = 1000
local S = ns.db.settings
S.look, S.details = "icon", false
SipCheck.Refresh()
local box = W.indicator
check(box.shown and box.drinkIcon.shown and box.okIcon.shown and not box.drink.shown, "icon look: both icons placed")
check(W.Reveal(box.okIcon.alpha) == 1 and W.Reveal(box.drinkIcon.alpha) == 0, "full mana: the tick")
check(not box.detail.shown and box.detail.text == "", "details off: no text")
W.mana = 100; W.fire("UNIT_POWER_UPDATE", "player")
check(W.Reveal(box.drinkIcon.alpha) == 1 and W.Reveal(box.okIcon.alpha) == 0, "100 of 1000: the water bottle")
W.mana = 1000; W.fire("UNIT_POWER_UPDATE", "player")
S.details, S.format = true, "{cost}/{max} ({percent})"
SipCheck.Refresh()
check(box.detail.text:match("^%d+/1000 %(%d+%%%)$") and box.extra.shown, "details on, own words: " .. box.detail.text)
S.look, S.details = "none", false
SipCheck.Refresh()
check(not box.okIcon.shown and not box.ok.shown and box.detail.text:find("^%d+/1000"), "None: the details anyway")
S.look, S.details, S.format = "icon", false, ns.DEFAULTS.format
W.units.target = Mob(8888, "Unseen Thing", { level = -1 })
W.fire("PLAYER_TARGET_CHANGED")
check(SipCheck.GetAdvice().kind == "LEARNING" and box.icon.shown and box.icon.texture and
    tostring(box.icon.texture):find("ReadyCheck%-Waiting"), "learning: the ? icon")
local L = SipCheck.GetLook()
check(SipCheck.API == 3 and L.look == "icon" and L.details == false and L.format == "~{cost} mana ({source})",
    "API 3: GetLook")
check(SipCheck.ICONS.DRINK and SipCheck.IconFor({ kind = "LEARNING" }) == SipCheck.ICONS.LEARNING
    and SipCheck.IconFor({ kind = "TIGHT" }) == SipCheck.ICONS.OK and SipCheck.IconFor({ kind = "CHECK" }) == nil,
    "IconFor")
check(SipCheck.FormatAdvice({ estimate = 420, kills = 8, text = "~420 mana (8 kills)" }) == "~420 mana (8 kills)"
    and SipCheck.FormatAdvice({ estimate = 420, kills = 8, text = "~420 mana (8 kills)" }, "{cost}!") == "420!",
    "FormatAdvice, in the user's words or the given ones")
S.lookSet = nil
check(SipCheck.AdoptLook({ look = "none", format = "MP {cost}", details = true }) and S.look == "none"
    and S.format == "MP {cost}" and S.lookSet, "an older addon's look is taken once")
check(not SipCheck.AdoptLook({ look = "word" }) and S.look == "none", "and only once")
S.look, S.details, S.format = "icon", false, ns.DEFAULTS.format

FAILS = fails
print(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))
