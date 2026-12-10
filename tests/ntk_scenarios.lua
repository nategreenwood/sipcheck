-- SipCheck + Nate's Toolkit: loads NTK's real Compat.lua and Nameplates.lua next to SipCheck in the mocked API
-- and checks that the advice moves to the target's nameplate and back to SipCheck's own box. When that NTK has
-- Tooltips.lua, also its SipCheck tooltip line (GetAdviceFor, and the fallback for older SipCheck) and unit lines.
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
-- NTK 2.8 reads how the advice looks from SipCheck's options (SipCheck 2.5), where the default is an icon alone.
-- Most checks below are about the word and the text after it, so they start from that look (set after SipCheck
-- loads; the icon is tested on its own further down). Older NTK kept its own text and Drink / OK word switch.
local LOOK = ntk.SipStyle ~= nil
local function SC() return ns.db.settings end
-- SipCheck's own box follows its Look whichever NTK is loaded
local function WordLook() if ns.Look then SC().look, SC().details = "word", true end end
local function NoMark(c) if LOOK then SC().look = "none" else c.words = false end end
local function Marks(c) if LOOK then SC().look = "word" else c.words = true end end
local function SetFormat(c, f) if LOOK then SC().format = f else c.format = f end end
-- the tooltip line's text: NTK 2.8 shows SipCheck's details alone, older NTK put "Mana:" in front
local TIP = LOOK and "~300 mana (3 kills)" or "Mana: ~300 (3 kills)"

local function fireAll(event, ...)
    for _, f in ipairs(W.frames) do
        if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
    end
    for _, fn in ipairs(handlers[event] or {}) do fn(event, ...) end
end

fireAll("ADDON_LOADED", "SipCheck")
fireAll("PLAYER_LOGIN")
WordLook()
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
-- NTK 2.5 turned the on/off switch into a choice (plate, own box, hidden); older NTK still reads `enabled`
local sipCfg = ntk.db.nameplates.sipcheck
local function SipWhere(mode)
    if NP.SipMode then sipCfg.mode = mode else sipCfg.enabled = mode == "plate" end
    if NP.SipSettingsChanged then NP.SipSettingsChanged() end
end
SipWhere("box")
check(pcall(NP.Reload), "NTK settings reload ran")
check(not d.sip.shown and not d.sipDrink.shown and W.indicator.shown, "plate text hidden, own box shown")
check(ns.Displays()[1].on == false, "SipCheck sees NTK's line is off")
SipWhere("plate")
check(pcall(NP.Reload), "NTK settings reload ran")
check(d.sip.shown and not W.indicator.shown, "on again: plate text back")

if NP.SipMode then
    print("== NTK 2.5: hidden everywhere, and the plate text in your own words")
    SipWhere("hide")
    check(pcall(NP.Reload), "NTK settings reload ran")
    check(not d.sip.shown and not d.sipDrink.shown and not W.indicator.shown, "hidden: no plate text and no own box")
    check(ns.Displays()[1].on == true and ns.Displays()[1].where:find("nowhere"), "SipCheck's options say where: " ..
        tostring(ns.Displays()[1].where))
    SipWhere("plate")
    SetFormat(sipCfg, "{cost}/{max} ({percent})")
    SipWhere("plate")
    check(d.sip.text == "300/1000 (36%)", "custom text: " .. tostring(d.sip.text))
    check(d.sipDrink.shown or d.sipOK.shown, "the Drink / OK word still shows")
    NoMark(sipCfg)
    SipWhere("plate")
    check(not d.sipDrink.shown and not d.sipOK.shown and d.sip.text == "300/1000 (36%)", "word off: only the text")
    SetFormat(sipCfg, "")
    Marks(sipCfg)
    SipWhere("plate")
    check(d.sip.text == "" and (d.sipDrink.shown or d.sipOK.shown), "empty text: only the word")
    SetFormat(sipCfg, "~{cost} mana ({source})")
    SipWhere("plate")
    check(d.sip.text == "~300 mana (3 kills)", "default text back: " .. tostring(d.sip.text))
    local old = { enabled = false }
    ntk.db.nameplates.sipcheck = old
    check(NP.SipMode() == "box" and old.mode == "box", "an older 'off' becomes Own box")
    ntk.db.nameplates.sipcheck = sipCfg
end

if LOOK then
    print("== NTK 2.8: SipCheck's Look decides: just an icon by default, the details when you turn them on")
    SC().look, SC().details = "icon", false
    SipWhere("plate")
    check(d.sip.text == "" and d.sipDrinkIcon.shown and d.sipOKIcon.shown and not d.sipDrink.shown,
        "icon alone, no text: " .. tostring(d.sip.text))
    check(tostring(d.sipOKIcon.texture) == SipCheck.ICONS.OK, "SipCheck's icons: " .. tostring(d.sipOKIcon.texture))
    check(W.Reveal(d.sipOKIcon.alpha) == 1 and W.Reveal(d.sipDrinkIcon.alpha) == 0, "full mana: the game shows the tick")
    W.mana = 200
    fireAll("UNIT_POWER_UPDATE", "player")
    check(W.Reveal(d.sipDrinkIcon.alpha) == 1 and W.Reveal(d.sipOKIcon.alpha) == 0, "200 of 1000: the drink icon")
    W.mana = 1000
    fireAll("UNIT_POWER_UPDATE", "player")
    check(d.sipShift == 12, "a lone 16 px icon is centred (half its width + the 4 px gap): " .. tostring(d.sipShift))
    SC().details = true
    SipWhere("plate")
    check(d.sip.text == "~300 mana (3 kills)" and d.sipOKIcon.shown and d.sipShift == 10,
        "details on: icon and the cost, centred as a pair: " .. tostring(d.sip.text) .. " " .. tostring(d.sipShift))
    SC().format = "{cost}/{max}"
    SipWhere("plate")
    check(d.sip.text == "300/1000", "in the words set in SipCheck: " .. tostring(d.sip.text))
    SC().look, SC().details, SC().format = "none", false, "~{cost} mana ({source})"
    SipWhere("plate")
    check(d.sip.text == "~300 mana (3 kills)" and not d.sipOKIcon.shown, "None: the details show anyway")

    print("== NTK 2.8: a text customised in NTK 2.5 to 2.7 moves to SipCheck once")
    sipCfg.lookMoved, sipCfg.format, sipCfg.words = nil, "MP {cost}", false
    SC().lookSet = nil
    ntk.SipMoveOldLook()
    check(SC().look == "none" and SC().format == "MP {cost}" and SC().details == true and SC().lookSet,
        "SipCheck took it: " .. tostring(SC().look) .. " / " .. tostring(SC().format))
    check(sipCfg.format == nil and sipCfg.words == nil and sipCfg.lookMoved, "and NTK's copy is gone")
    sipCfg.lookMoved, sipCfg.format = nil, "{cost}?"
    ntk.SipMoveOldLook()
    check(SC().format == "MP {cost}", "SipCheck's own settings win after that")
    sipCfg.format = nil
    SC().format = "~{cost} mana ({source})"
    WordLook()
    SipWhere("plate")
end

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

---------------------------------------------------------------------------
-- Nate's Toolkit tooltips (Tooltips.lua, when this NTK has it): the SipCheck line and the unit line logic
---------------------------------------------------------------------------

local ttChunk = loadfile(NTK_DIR .. "/Tooltips.lua")
if not ttChunk then
    print("== (this Nate's Toolkit has no Tooltips.lua: tooltip checks skipped)")
else
    print("== tooltips: load and settings")
    local errors = 0
    ntk.InCombat = function() return W.combat end
    local baseReport = ntk.Report
    function ntk.Report(where, err) errors = errors + 1; baseReport(where, err) end
    -- the game's tooltip, mocked: numbered line font strings that keep text, colour and alpha
    Enum.TooltipDataType = { Item = 0, Spell = 1, Unit = 2, UnitAura = 7 }
    Enum.TooltipDataLineType = { None = 0, Blank = 1, UnitName = 2, QuestObjective = 8 }
    local posts, hooks = {}, {}
    TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn) posts[kind] = fn end }
    function hooksecurefunc(name, fn) hooks[name] = fn end
    function GameTooltip_SetDefaultAnchor() end
    local function LineFS(name)
        local fs = CreateFrame("Frame", name)
        fs.SetTextColor = function(self, r, g, b, a) self.color = { r, g, b, a == nil and 1 or a } end
        fs.GetTextColor = function(self) local c = self.color or { 1, 1, 1, 1 } return c[1], c[2], c[3], c[4] end
        return fs
    end
    local tip = CreateFrame("Frame", "GameTooltip")
    tip.n, tip.scriptHooks = 0, {}
    tip.GetName = function() return "GameTooltip" end
    tip.NumLines = function(self) return self.n end
    tip.GetUnit = function(self) return "name", self.unit end
    tip.GetOwner = function() return UIParent end
    tip.HookScript = function(self, name, fn) self.scriptHooks[name] = fn end
    local function line(side, n)
        local name = "GameTooltipText" .. side .. n
        return _G[name] or LineFS(name)
    end
    tip.AddLine = function(self, text, r, g, b)
        self.n = self.n + 1
        local L, R = line("Left", self.n), line("Right", self.n)
        L:SetText(text); L:SetTextColor(r or 1, g or 1, b or 1); L:Show()
        R:SetText(""); R:Hide()
    end
    tip.AddDoubleLine = function(self, l, r, lr, lg, lb, rr, rg, rb)
        self:AddLine(l, lr, lg, lb)
        local R = line("Right", self.n)
        R:SetText(r); R:SetTextColor(rr or 1, rg or 1, rb or 1); R:Show()
    end
    tip.ClearLines = function(self) self.n = 0 end
    local function Texts()
        local out = {}
        for n = 1, tip.n do
            local L, R = line("Left", n), line("Right", n)
            if L.shown then out[#out + 1] = tostring(L.text) .. (R.shown and (" || " .. tostring(R.text)) or "") end
        end
        return out
    end
    -- what the game puts in a mob's tooltip, and its tooltip data
    local function GameMobTooltip(unit, extraAddonLine)
        tip.unit = unit
        tip.n = 0
        tip:AddLine("Kobold Geomancer"); tip:AddLine("Level 10 Humanoid"); tip:AddLine("Kobold Geomancer slain: 3/8")
        local data = { lines = {
            { type = 2, leftText = "Kobold Geomancer" }, { type = 0, leftText = "Level 10 Humanoid" },
            { type = 8, leftText = "Kobold Geomancer slain: 3/8" },
        } }
        if extraAddonLine then tip:AddLine(extraAddonLine, 1, 0.5, 0) end
        return data
    end

    ttChunk("NatesToolkit", ntk)
    local TT = ntk.Tooltip
    TT.Init()
    local cfg = ntk.db.tooltip
    check(cfg.enabled and cfg.layout and #cfg.order == #TT.LINES and cfg.lines.sipcheck.enabled, "defaults: on, every line in the order")
    cfg.order = { "sipcheck", "name", "bogus", "name" }
    TT.FixOrder(cfg)
    local at = {}
    for n, k in ipairs(cfg.order) do at[k] = n end
    check(#cfg.order == #TT.LINES and cfg.order[1] == "sipcheck" and at.name < at.guild and at.guild == at.name + 1
        and at.extra == 2, "a damaged order is mended (missing lines after their default neighbour): " .. table.concat(cfg.order, ","))
    TT.RestoreDefaults()
    cfg = ntk.db.tooltip
    check(cfg.order[1] == "name" and cfg.order[7] == "sipcheck", "restore defaults")
    check(posts[Enum.TooltipDataType.Unit] and posts[Enum.TooltipDataType.Item] and hooks.GameTooltip_SetDefaultAnchor
        and tip.scriptHooks.OnTooltipCleared, "post-calls and hooks installed")

    print("== tooltips: SipCheck line for any mob (SipCheck with GetAdviceFor)")
    W.units.target = nil
    fireAll("PLAYER_TARGET_CHANGED")
    local m2 = { guid = "Creature-0-1-2-3-9001-0002", name = "Kobold Geomancer", level = 10, ctype = "Humanoid",
        class = "normal", targetsMe = true }
    W.units.mouseover = m2
    local info = TT.GatherUnit("mouseover", cfg)
    check(info.name == "Kobold Geomancer" and info.npcId == 9001 and not info.player, "gathered: name and NPC ID")
    check(info.sip and info.sip.kind == "CHECK" and info.sip.estimate == 300, "advice for the mouseover, not the target")
    check(info.target and info.target.you, "their target: you")
    local lines = TT.BuildUnitLines(info, cfg, {}, "all")
    local keys = {}
    for _, l in ipairs(lines) do keys[#keys + 1] = l.key end
    check(table.concat(keys, ",") == "name,level,target,sipcheck", "lines: " .. table.concat(keys, ","))
    local sipLine = lines[4]
    check(sipLine.left == TIP and sipLine.verdict and sipLine.right == "Drink", "SipCheck line: " .. sipLine.left)
    check(lines[2].left == "Level 10 Humanoid", "level line: " .. lines[2].left)
    check(lines[3].left:find("Target: |cffff4040YOU|r", 1, true), "target line: " .. lines[3].left)
    TT.MoveLine("sipcheck", -6)
    lines = TT.BuildUnitLines(info, cfg, {}, "all")
    check(lines[1].key == "sipcheck" and cfg.order[1] == "sipcheck", "moved to the top")
    TT.PlaceLine("sipcheck", 7)
    check(cfg.order[7] == "sipcheck", "and back")
    cfg.lines.npcId.enabled = true
    lines = TT.BuildUnitLines(info, cfg, {}, "added")
    keys = {}
    for _, l in ipairs(lines) do keys[#keys + 1] = l.key end
    check(table.concat(keys, ",") == "target,sipcheck,npcId", "added lines only: " .. table.concat(keys, ","))
    cfg.lines.npcId.enabled = false

    print("== tooltips: SipCheck line wording")
    if TT.SipText then
        check(TT.SipText({ estimate = 420, kills = 8 }) == "Mana: ~420 (8 kills)", "estimate")
        check(TT.SipText({ estimate = 286.4, kills = 14, similar = true }) == "Mana: ~286 (similar mobs, 14 kills)", "similar mobs")
        check(TT.SipText({ estimate = 300, kills = 1 }) == "Mana: ~300 (1 kill)", "one kill")
        check(TT.SipText({ kind = "LEARNING" }) == "Mana: no kills yet", "nothing learned")
        check(TT.SipText({ estimate = 339, kills = 0, guess = true, text = "~339 mana (guess)" }) == "Mana: ~339 (guess)",
            "first-sight guess (SipCheck 2.3)")
        check(TT.SipText({ estimate = 310, kills = 1, guess = true, text = "~310 mana (1 kill + guess)" }) == "Mana: ~310 (1 kill + guess)",
            "one kill blended with a guess")
    end
    if TT.SIP_FORMAT and TT.SipText then
        print("== tooltips (NTK 2.5): the SipCheck line in your own words")
        local sc = cfg.lines.sipcheck
        sc.format = "MP {cost} of {max}, {source}"
        check(TT.SipText(info.sip) == "MP 300 of 1000, 3 kills", "custom text: " .. TT.SipText(info.sip))
        check(TT.SipText({ kind = "LEARNING", text = "no kills yet" }) == "MP no kills yet", "nothing learned keeps the "
            .. "text before the first placeholder: " .. TT.SipText({ kind = "LEARNING", text = "no kills yet" }))
        sc.format = "{name}: {need} wanted"
        check(TT.SipText(info.sip) == "Kobold Geomancer: 360 wanted", "name and need: " .. TT.SipText(info.sip))
        NoMark(sc)
        local wl = TT.BuildUnitLines(info, cfg, {}, "all")
        local found
        for _, l in ipairs(wl) do if l.key == "sipcheck" then found = l end end
        check(found and not found.verdict and not found.hasRight, "word off: no Drink / OK on the right")
        sc.format = TT.SIP_FORMAT
        Marks(sc)
        check(TT.SipText(info.sip) == "Mana: ~300 (3 kills)", "default text back")
    end

    print("== tooltips: the real tooltip, rewritten in place")
    local data = GameMobTooltip("mouseover", "Rare spawn! (another addon)")
    errors = 0
    posts[Enum.TooltipDataType.Unit](tip, data)
    local t = Texts()
    check(errors == 0, "no errors")
    check(t[1] == "Kobold Geomancer" and t[2] == "Level 10 Humanoid" and t[3]:find("YOU") and t[4] == TIP .. " || Drink"
        and t[5] == "Kobold Geomancer slain: 3/8" and t[6] == "Rare spawn! (another addon)" and #t == 6,
        "lines: " .. table.concat(t, " / "))
    local st = TT.State(tip)
    check(st.overlay and st.overlay.shown and W.Reveal(st.overlay.ok.alpha) == 1 and W.Reveal(st.overlay.drink.alpha) == 0,
        "full mana: the game shows OK over the line")
    check(GameTooltipTextRight4.color[4] == 0, "the line's own Drink only keeps the room (invisible)")
    check(line("Left", 6).color[1] == 1 and line("Left", 6).color[2] == 0.5, "the other addon's line keeps its colour")
    tip.scriptHooks.OnTooltipCleared(tip)
    check(not st.overlay.shown and GameTooltipTextRight4.color[4] == 1, "cleared: overlay hidden, the line visible again")
    W.mana = 200
    data = GameMobTooltip("mouseover")
    posts[Enum.TooltipDataType.Unit](tip, data)
    check(W.Reveal(st.overlay.drink.alpha) == 1 and W.Reveal(st.overlay.ok.alpha) == 0, "low mana: Drink")
    W.mana = 1000
    tip.scriptHooks.OnTooltipCleared(tip)

    print("== tooltips: alongside another tooltip addon (only our lines added)")
    TT.Alongside()
    data = GameMobTooltip("mouseover")
    posts[Enum.TooltipDataType.Unit](tip, data)
    t = Texts()
    check(#t == 5 and t[1] == "Kobold Geomancer" and t[3] == "Kobold Geomancer slain: 3/8" and t[5] == TIP .. " || Drink",
        "game lines kept, ours appended: " .. table.concat(t, " / "))
    check(W.Reveal(st.overlay.ok.alpha) == 1, "verdict on the appended line")
    tip.scriptHooks.OnTooltipCleared(tip)
    TT.RestoreDefaults()
    cfg = ntk.db.tooltip

    if TT.GivingWayTo then
        print("== tooltips: giving way while another tooltip addon is loaded")
        TT.other = "OtherTips"
        check(TT.GivingWayTo() == "OtherTips" and cfg.skin and cfg.layout, "giving way leaves the saved parts alone")
        data = GameMobTooltip("mouseover")
        posts[Enum.TooltipDataType.Unit](tip, data)
        t = Texts()
        check(#t == 5 and t[1] == "Kobold Geomancer" and t[5] == TIP .. " || Drink",
            "the other addon keeps the game's lines, ours appended: " .. table.concat(t, " / "))
        tip.scriptHooks.OnTooltipCleared(tip)
        cfg.giveWay = false
        check(TT.GivingWayTo() == nil, "\"give way\" off: ours even with it loaded")
        cfg.giveWay = true
        TT.other = false
        data = GameMobTooltip("mouseover")
        posts[Enum.TooltipDataType.Unit](tip, data)
        t = Texts()
        check(TT.GivingWayTo() == nil and t[3] == "Target: |cffff4040YOU|r" and t[5] == "Kobold Geomancer slain: 3/8",
            "that addon off: our layout again: " .. table.concat(t, " / "))
        tip.scriptHooks.OnTooltipCleared(tip)

        print("== tooltips: a test build's saved alongside settings are turned back on")
        ntk.db.tooltip = { enabled = true, firstRun = nil, skin = false, anchor = false, layout = false, bars = false, items = false }
        TT.Init()
        local m = ntk.db.tooltip
        check(m.skin and m.anchor and m.layout and m.bars and m.items and m.v == 2, "parts back on")
        m.skin = false
        TT.Init()
        check(m.skin == false, "a part you switch off later stays off")
        TT.RestoreDefaults()
        cfg = ntk.db.tooltip
    end

    print("== tooltips: an older SipCheck without GetAdviceFor")
    local newer = SipCheck.GetAdviceFor
    SipCheck.GetAdviceFor = nil
    info = TT.GatherUnit("mouseover", cfg)
    check(info.sip == nil, "hovering a mob that isn't your target: no line")
    W.units.target = m2
    fireAll("PLAYER_TARGET_CHANGED")
    info = TT.GatherUnit("mouseover", cfg)
    check(info.sip and info.sip.kind == "CHECK" and (TT.SipText or ntk.SipDetails)(info.sip) == (TT.SipText and TIP or "~300 mana (3 kills)"),
        "hovering your target: the target's advice")
    SipCheck.GetAdviceFor = newer
    W.units.target = nil
    fireAll("PLAYER_TARGET_CHANGED")

    print("== tooltips: combat (names, GUIDs and levels hidden)")
    W.combat = true
    fireAll("PLAYER_REGEN_DISABLED")
    errors = 0
    local okG, cinfo = pcall(TT.GatherUnit, "mouseover", cfg)
    check(okG and ntk.C.IsSecret(cinfo.name) and cinfo.npcId == nil and cinfo.sip == nil,
        "gathered without touching hidden values; no NPC ID, no advice")
    local okB, clines = pcall(TT.BuildUnitLines, okG and cinfo or {}, cfg, {}, "all")
    check(okB and clines[1] and clines[1].key == "name", "lines built from hidden values")
    data = GameMobTooltip("mouseover")
    posts[Enum.TooltipDataType.Unit](tip, data)
    check(errors == 0 and #Texts() >= 3, "the real tooltip in combat: no errors")
    tip.scriptHooks.OnTooltipCleared(tip)
    cfg.hideWorld = true
    tip.shown = true
    posts[Enum.TooltipDataType.Unit](tip, GameMobTooltip("mouseover"))
    check(not tip.shown, "hidden in combat when asked")
    cfg.hideWorld = false
    W.combat = false
    fireAll("PLAYER_REGEN_ENABLED")
    W.advance(1)

    print("== tooltips: item lines and the editor's samples")
    local il = TT.ItemLines({ ilvl = 47, id = 19004 }, cfg, false)
    check(#il == 1 and il[1].left == "Item Level 47", "item level (the ID is off by default)")
    cfg.item.id = true
    il = TT.ItemLines({ ilvl = 47, id = 19004 }, cfg, true)
    check(#il == 1 and il[1].left == "Item ID: 19004", "no second item level when the game shows one; ID on")
    cfg.item.id = false
    for _, kind in ipairs({ "player", "mob", "item" }) do
        local ok, sl = pcall(TT.SampleLines, kind)
        check(ok and #sl >= 3, "sample " .. kind .. ": " .. (ok and #sl or tostring(sl)) .. " lines")
    end
    local sl = TT.SampleLines("mob")
    local sipSample
    for _, l in ipairs(sl) do if l.key == "sipcheck" then sipSample = l end end
    check(sipSample and sipSample.left == TIP, "the mob sample has the SipCheck line: " .. tostring(sipSample and sipSample.left))
    if LOOK then
        SC().look, SC().details = "icon", false
        for _, l in ipairs(TT.SampleLines("mob")) do if l.key == "sipcheck" then sipSample = l end end
        check(sipSample.left == "Mana" and sipSample.verdict
            and tostring(sipSample.right):find("INV_Drink_07", 1, true),
            "2.8 default: just \"Mana\" and the icon: " .. tostring(sipSample.left) .. " / " .. tostring(sipSample.right))
        WordLook()
    end
    W.units.mouseover = nil
    ntk.Report = baseReport
end

FAILS = fails
print(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))
