-- Fight scenarios for SipCheck, run by tests/run.js against the mocked API in tests/harness.lua.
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

W.fire("ADDON_LOADED", "SipCheck")
W.fire("PLAYER_LOGIN")
W.indicator = SipCheckIndicator
W.fire("PLAYER_ENTERING_WORLD")
W.advance(4)
ns.db.debug = true

-- one solo kill: opener cast out of combat, mana hidden in combat, kill seen via chat + corpse
local function Kill(id, name, cost, opts)
    opts = opts or {}
    local mob = Mob(id, name, opts.mob)
    W.units.target = mob
    W.fire("PLAYER_TARGET_CHANGED")
    W.fire("UNIT_SPELLCAST_SENT", "player")
    W.mana = W.mana - (opts.opener or 50)
    W.fire("UNIT_POWER_UPDATE", "player")
    W.combat = true
    mob.threat = true; mob.targetsMe = true
    W.fire("PLAYER_REGEN_DISABLED")
    W.advance(2)
    for _, extra in ipairs(opts.adds or {}) do
        W.units["nameplate" .. extra.plate] = extra.mob
        W.fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. extra.plate)
    end
    W.mana = W.mana - (cost - (opts.opener or 50))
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
    W.mana = W.maxMana -- drink back up
    W.fire("UNIT_POWER_UPDATE", "player")
end

print("== probe message on first fight")
Kill(1001, "Kobold Miner", 300)
check(ns.db.probe and ns.db.probe.secret == true, "combat probe recorded mana as secret")
check(ns.db.npcs[1001] and ns.db.npcs[1001].n == 1 and ns.db.npcs[1001].avg == 300, "first kill learned 300")

print("== learning state")
W.units.target = Mob(1001, "Kobold Miner")
W.fire("PLAYER_TARGET_CHANGED")
check(W.indicator.shown, "indicator shown for a living hostile target")
check(W.indicator.status.text == "Learning" and W.indicator.detail.text:find("~300 mana %(1 kill%)"), "Learning ~300 (1 kill): " .. W.indicator.detail.text)
W.combat = true; W.fire("PLAYER_REGEN_DISABLED"); check(not W.indicator.shown, "hidden in combat")
W.combat = false; W.fire("PLAYER_REGEN_ENABLED"); W.advance(1); check(W.indicator.shown, "back after combat")

Kill(1001, "Kobold Miner", 340)
Kill(1001, "Kobold Miner", 320)
local r = ns.db.npcs[1001]
check(r.n == 3 and math.abs(r.avg - 320) < 0.01, "three kills average 320, got " .. tostring(r.avg))

print("== advice: OK with full mana, Drink with low mana")
W.mana = 1000
W.units.target = Mob(1001, "Kobold Miner")
W.fire("PLAYER_TARGET_CHANGED")
local est, n, src, learning = ns.Estimate(ns.Describe("target"))
check(est and not learning and src == "mob" and n == 3, "estimate from this mob with 3 kills")
W.mana = 350 -- need 320 * 1.2 = 384
W.sounds = 0
W.fire("UNIT_POWER_UPDATE", "player")
W.units.target = Mob(1001, "Kobold Miner")
W.fire("PLAYER_TARGET_CHANGED")
check(W.sounds == 1, "Drink sound played once for the new target")
check(W.indicator.status.text == "Drink", "status Drink: " .. W.indicator.status.text .. " / " .. W.indicator.extra.text)
W.fire("UNIT_POWER_UPDATE", "player")
check(W.sounds == 1, "no repeat sound on mana tick")
W.mana = 1000
W.fire("UNIT_POWER_UPDATE", "player")
check(W.indicator.status.text == "OK", "status OK after drinking: " .. W.indicator.detail.text .. " / " .. W.indicator.extra.text)
W.units.target.dead = true; W.fire("UNIT_HEALTH", "target"); check(not W.indicator.shown, "hidden for a dead target")

print("== unknown mob of the same kind uses the similar-mob fallback")
W.units.target = Mob(2002, "Kobold Tunneler")
local est2, n2, src2, learn2 = ns.Estimate(ns.Describe("target"))
check(src2 == "similar" and not learn2 and math.abs(est2 - 320) < 0.01, "fallback ~320 from similar mobs")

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

print("== mana readable in combat (no secrets) also works")
W.secretCombat = false
Kill(7001, "Wolf", 150, { mob = { ctype = "Beast" } })
check(ns.db.npcs[7001] and ns.db.npcs[7001].avg == 150, "learned 150 with readable values")
W.secretCombat = true

print("== tagged by someone else")
Kill(8001, "Bear", 100, { mob = { tapDenied = true, ctype = "Beast" } })
W.secretCombat = true
check(ns.db.npcs[8001] == nil, "kill tagged by someone else not recorded (corpse checked after combat)")

print("== public API: another addon shows the advice")
-- teach a mob so the advice is a verdict, not Learning
for i = 1, 3 do Kill(9001, "Kobold Geomancer", 300) end
local got, accept, calls = nil, true, 0
SipCheck.RegisterDisplay("Test", function(a) got = a; calls = calls + 1; return accept and a ~= nil end)
W.mana = 1000
W.units.target = Mob(9001, "Kobold Geomancer")
W.fire("PLAYER_TARGET_CHANGED")
check(got and got.kind == "OK" and got.estimate == 300 and got.kills == 3 and got.text:find("~300 mana"),
    "display got OK ~300 (3 kills): " .. tostring(got and got.text))
check(not W.indicator.shown, "own box hidden while the other addon shows it")
accept = false
SipCheck.Refresh()
check(W.indicator.shown and W.indicator.status.text == "OK", "own box back when the other addon can't show it")
accept = true
SipCheck.Refresh()
W.combat = true; W.fire("PLAYER_REGEN_DISABLED")
check(got == nil and not W.indicator.shown, "display told to hide in combat")
local before = calls
W.fire("UNIT_POWER_UPDATE", "player"); W.fire("UNIT_POWER_UPDATE", "player")
check(calls == before, "no display calls on combat mana ticks")
W.combat = false; W.fire("PLAYER_REGEN_ENABLED"); W.advance(1)
check(got and got.kind == "OK", "advice back after combat")

print("== Drink sound plays once even when the other addon refreshes first")
W.mana = 100; W.sounds = 0
W.fire("UNIT_POWER_UPDATE", "player")
W.units.target = Mob(9001, "Kobold Geomancer")
SipCheck.Refresh()                 -- the other addon's target-changed handler ran before ours
W.fire("PLAYER_TARGET_CHANGED")
SipCheck.Refresh()
check(W.sounds == 1 and got.kind == "DRINK", "one sound, advice Drink (sounds: " .. W.sounds .. ")")
SipCheck.UnregisterDisplay("Test")
check(W.indicator.shown and W.indicator.status.text == "Drink", "own box shows Drink after unregistering")
W.mana = 1000; W.fire("UNIT_POWER_UPDATE", "player")
W.units.target = nil; W.fire("PLAYER_TARGET_CHANGED")

print("== status and slash commands run")
SlashCmdList.SIPCHECK("status")
SlashCmdList.SIPCHECK("status kobold")
SlashCmdList.SIPCHECK("probe")
SlashCmdList.SIPCHECK("margin 30")
check(ns.db.settings.margin == 30, "margin set to 30")
SlashCmdList.SIPCHECK("unlock")
check(W.indicator.shown and not ns.db.settings.locked, "unlocked indicator shown")
SlashCmdList.SIPCHECK("lock")
SlashCmdList.SIPCHECK("help")
ns.ResetData()
check(next(ns.db.npcs) == nil, "reset cleared data")

FAILS = fails
print(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))
