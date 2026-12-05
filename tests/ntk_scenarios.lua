-- SipCheck + Nate's Toolkit: loads NTK's real Compat.lua and Nameplates.lua next to SipCheck in the mocked API
-- and checks that the advice moves to the target's nameplate and back to SipCheck's own box.
-- Run from the repo root (NTK checked out beside this repo):
--   node tests/run.js tests/harness.lua tests/ntk_scenarios.lua SipCheck ../natestoolkit/NatesToolkit
local W = loadfile(HARNESS)(ADDON_DIR)
local ns = W.ns
local fails = 0
local function check(cond, msg)
    if cond then print("  ok   " .. msg) else fails = fails + 1; print("  FAIL " .. msg) end
end

-- extra mocks NTK needs
W.plates = {}
C_NamePlate = {
    GetNamePlateForUnit = function(u)
        if u == "target" then
            for token, plate in pairs(W.plates) do
                if W.units[token] and W.units[token] == W.units.target then return plate end
            end
            return nil
        end
        return W.plates[u]
    end,
    GetNamePlates = function() local l = {} for _, p in pairs(W.plates) do l[#l + 1] = p end return l end,
}
GameFontNormalSmall = { GetFont = function() return "Fonts\\FRIZQT__.TTF", 10 end }
function UnitClass() return "Mage", "MAGE" end
local baseUnitIsUnit = UnitIsUnit
function UnitIsUnit(a, b)
    if W.units[a] and W.units[b] and not a:match("target$") or (a ~= "target" and b == "target") then
        return W.units[a] ~= nil and W.units[a] == W.units[b]
    end
    return baseUnitIsUnit(a, b)
end

local ntk = { db = {} }
local handlers = {}
function ntk.On(event, fn) handlers[event] = handlers[event] or {}; table.insert(handlers[event], fn) end
ntk.Visuals = { MakeAnchor = function() return CreateFrame("Frame") end, PlaceAnchor = function() end }
ntk.PLATE_DEBUFFS, ntk.EXECUTES, ntk.INTERRUPTS = {}, {}, {}
local openedTab
function ntk.OpenOptions(tab) openedTab = tab end
function ntk.Report(where, err) print("NTK error in " .. tostring(where) .. ": " .. tostring(err)) end
local firstNtkFrame = #W.frames + 1
for _, file in ipairs({ "Compat.lua", "Nameplates.lua" }) do
    assert(loadfile(NTK_DIR .. "/" .. file))("NatesToolkit", ntk)
end
local NP = ntk.Nameplates
local function Copy(t) local c = {} for k, v in pairs(t) do c[k] = type(v) == "table" and Copy(v) or v end return c end
ntk.db.nameplates = Copy(NP.DEFAULTS)

local function fireAll(event, ...)
    for _, f in ipairs(W.frames) do
        if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
    end
    for _, fn in ipairs(handlers[event] or {}) do fn(event, ...) end
end

fireAll("ADDON_LOADED", "SipCheck")
fireAll("PLAYER_LOGIN")
W.indicator = SipCheckIndicator
W.advance(4)
ns.db.npcs[9001] = { name = "Kobold Geomancer", n = 3, avg = 300, last = 300 }
ns.db.names["Kobold Geomancer"] = 9001

local mob = { guid = "Creature-0-1-2-3-9001-0001", name = "Kobold Geomancer", level = 10, ctype = "Humanoid",
    class = "normal" }

print("== no plate on screen: SipCheck's own box")
W.units.target = mob
fireAll("PLAYER_TARGET_CHANGED")
check(W.indicator.shown and W.Reveal(W.indicator.ok.alpha) == 1, "own box shows OK (full mana)")

print("== target's plate appears: advice moves under it")
local plate = CreateFrame("Frame")
plate.namePlateUnitToken, plate.UnitFrame = "nameplate1", { unit = "nameplate1" }
W.units.nameplate1 = mob
W.plates.nameplate1 = plate
fireAll("NAME_PLATE_UNIT_ADDED", "nameplate1")
local d = plate.ntkDecor
check(d and d.sip and d.sip.shown, "advice text shown on the plate")
check(d and d.sip.text == "~300 mana (3 kills)", "plate text: " .. tostring(d and d.sip.text))
check(d.sipDrink.shown and d.sipOK.shown and d.sipDrink.text == "Drink" and d.sipOK.text == "OK", "both words placed")
check(W.Reveal(d.sipOK.alpha) == 1 and W.Reveal(d.sipDrink.alpha) == 0, "full mana: the game shows OK")
check(not W.indicator.shown, "own box hidden")
check(d.sipShift == 42, "cost text shifted right by half the word (80 px mock width + 4 gap): " .. tostring(d.sipShift))

print("== NTK tells SipCheck where the advice goes and links to its tab")
local disp = ns.Displays()
check(#disp == 1 and disp[1].owner == "Nate's Toolkit" and disp[1].on and disp[1].where == "under your target's nameplate",
    "registered with where and on")
disp[1].options()
check(openedTab == "nameplates", "SipCheck's link opens NTK's Nameplates tab")
local panel = ns.optionsPanel
panel.scripts.OnShow(panel)
check(panel.where.text:find("^Under your target's nameplate %(Nate's Toolkit%)") and panel.link.text == "Nate's Toolkit options",
    "SipCheck's panel: " .. panel.where.text)

print("== mana drops below the threshold: the plate flips to Drink")
W.mana = 200
fireAll("UNIT_POWER_UPDATE", "player")
check(W.Reveal(d.sipDrink.alpha) == 1 and W.Reveal(d.sipOK.alpha) == 0, "200 of 1000 (need 360): Drink")
W.mana = 1000
fireAll("UNIT_POWER_UPDATE", "player")
check(W.Reveal(d.sipOK.alpha) == 1, "drank back up: OK")

print("== a readable verdict (other clients) still shows as one coloured word")
W.secretMana = false
fireAll("UNIT_POWER_UPDATE", "player")
check(d.sip.text:find("OK|r  ~300 mana %(3 kills%)") and not d.sipDrink.shown, "plate text: " .. tostring(d.sip.text))
W.secretMana = true
fireAll("UNIT_POWER_UPDATE", "player")

print("== NTK option off: back to the own box")
ntk.db.nameplates.sipcheck.enabled = false
check(pcall(NP.Reload), "NTK settings reload ran")
check(not d.sip.shown and not d.sipDrink.shown and W.indicator.shown, "plate text hidden, own box shown")
check(ns.Displays()[1].on == false, "SipCheck sees NTK's line is off")
ntk.db.nameplates.sipcheck.enabled = true
check(pcall(NP.Reload), "NTK settings reload ran")
check(d.sip.shown and not W.indicator.shown, "on again: plate text back")

print("== learning: one coloured word and the cost, centred")
ns.db.npcs[9001].n = 1
SipCheck.Refresh()
check(d.sip.text:find("^|cff%x%x%x%x%x%xLearning|r  ~300 mana %(1 kill%)$") and not d.sipDrink.shown and d.sipShift == 0,
    "plate text: " .. tostring(d.sip.text))
ns.db.npcs[9001].n = 3
SipCheck.Refresh()

print("== combat hides it, it comes back after")
W.combat = true
fireAll("PLAYER_REGEN_DISABLED")
check(not d.sip.shown and not d.sipOK.shown and not W.indicator.shown, "hidden in combat")
W.combat = false
fireAll("PLAYER_REGEN_ENABLED")
W.advance(1)
check(d.sip.shown, "back after combat")

print("== plate goes away: own box again")
W.plates.nameplate1 = nil
fireAll("NAME_PLATE_UNIT_REMOVED", "nameplate1")
W.units.nameplate1 = nil
check(not d.sip.shown and not d.sipOK.shown and W.indicator.shown, "own box after the plate is removed")

FAILS = fails
print(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))
