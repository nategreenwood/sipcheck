-- SipCheck box: when you target a living mob out of combat, says Drink, OK or Learning.
-- Its own box shows unless another addon (Nate's Toolkit) displays the advice through the SipCheck API.
--
-- WoW Forever hides your current mana from addons, so SipCheck never compares it. It works out what share of your
-- max mana this mob needs (max mana is readable) and hands that threshold to the game as a step curve. The game
-- evaluates the curve against your hidden mana (UnitPowerPercent) and the result only ever goes to SetAlpha: the
-- word "Drink" is visible below the threshold and "OK" at or above it. Lua never sees which one is showing.
-- On a client where mana is readable, SipCheck decides in Lua instead.

local _, ns = ...
local MANA = (Enum and Enum.PowerType and Enum.PowerType.Mana) or 0

local COLORS = {
    DRINK = { 1, 0.3, 0.25 },
    OK = { 0.35, 1, 0.35 },
    TIGHT = { 1, 0.6, 0.2 },
    LEARNING = { 1, 0.82, 0 },
    CHECK = { 0.7, 0.75, 0.85 },
    COST = { 0.7, 0.75, 0.85 },
}
-- Drink / OK as icons: a water bottle for Drink, a green tick for OK, a yellow ? while still learning.
local ICONS = {
    DRINK = "Interface\\Icons\\INV_Drink_07",
    OK = "Interface\\RaidFrame\\ReadyCheck-Ready",
    LEARNING = "Interface\\RaidFrame\\ReadyCheck-Waiting",
}
ICONS.TIGHT = ICONS.OK
ns.ICONS = ICONS
local ICON_SIZE = 24          -- in the box
local PAD = 8                 -- space inside the box
local BORDER = { 0.32, 0.32, 0.36, 1 }
local MAX_SHARE = 0.98 -- a mob costing more than this share of your max mana: "OK" only when (nearly) full

local frame, drinkText, okText, status, detail, extra, drinkIcon, okIcon, oneIcon

---------------------------------------------------------------------------
-- Look: how the advice reads (Look section of the options). Other addons read it through SipCheck.GetLook.
---------------------------------------------------------------------------

ns.DEFAULT_FORMAT = "~{cost} mana ({source})"

-- Placeholders for the details text, with what each becomes.
ns.TOKENS = {
    { "{cost}", "expected mana, 420" },
    { "{source}", "where it comes from: 8 kills, guess" },
    { "{need}", "mana wanted with your margin, 504" },
    { "{max}", "your max mana, 1100" },
    { "{percent}", "that share of your max, 46%" },
    { "{name}", "the mob's name" },
}

-- "icon", "word" or "none"; details on or off; the details text.
function ns.Look()
    local s = ns.db and ns.db.settings or ns.DEFAULTS
    local look = s.look
    if look ~= "icon" and look ~= "word" and look ~= "none" then look = "icon" end
    local format = type(s.format) == "string" and s.format or ns.DEFAULT_FORMAT
    return look, s.details == true, format
end

-- The details in your own words: the placeholders filled in from the advice. Without an estimate yet, the text
-- before the first placeholder is kept and SipCheck's own words follow ("Mana: no kills yet"). Empty stays empty.
function ns.Format(template, a)
    if type(template) ~= "string" or type(a) ~= "table" then return "" end
    if template:match("^%s*$") then return "" end
    local est = type(a.estimate) == "number" and a.estimate or nil
    if not est then
        local prefix = (template:match("^(.-){") or template):gsub("[%s~]+$", "")
        local words = type(a.text) == "string" and a.text ~= "" and a.text or "no kills yet"
        return prefix ~= "" and (prefix .. " " .. words) or words
    end
    local source = type(a.text) == "string" and a.text:match("%((.+)%)%s*$")
    if not source then
        local n = tonumber(a.kills) or 0
        source = n .. (n == 1 and " kill" or " kills")
        if a.similar then source = "similar mobs, " .. source end
    end
    local want, max = tonumber(a.want), tonumber(a.maxMana)
    local percent = ""
    if type(a.threshold) == "number" and not a.tight then
        percent = math.floor(a.threshold * 100 + 0.5) .. "%"
    elseif want and max and max > 0 then
        percent = math.floor(want / max * 100 + 0.5) .. "%"
    end
    local values = {
        cost = tostring(math.floor(est + 0.5)), source = source,
        need = want and tostring(want) or "", max = max and tostring(max) or "", percent = percent,
        name = type(a.name) == "string" and a.name or "",
    }
    local out = template:gsub("{(%a+)}", function(k) return values[k] end)
    out = out:gsub("%(%s*%)", ""):gsub("%s%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    return out
end

-- Puts an icon on a texture, trimming the border of a spell / item icon.
function ns.SetIcon(tex, path, size)
    tex:SetTexture(path)
    if path:find("\\Icons\\", 1, true) then tex:SetTexCoord(0.08, 0.92, 0.08, 0.92) else tex:SetTexCoord(0, 1, 0, 1) end
    if size then tex:SetSize(size, size) end
end

local function Round(v) return math.floor(v + 0.5) end

---------------------------------------------------------------------------
-- The game-side comparison
---------------------------------------------------------------------------

function ns.GateSupported()
    return type(UnitPowerPercent) == "function" and type(C_CurveUtil) == "table"
        and type(C_CurveUtil.CreateCurve) == "function" and Enum and Enum.LuaCurveType
        and Enum.LuaCurveType.Step ~= nil
end

-- A step curve over your mana share (0..1): `below` under t, `above` from t up.
local function StepCurve(t, below, above)
    local c = C_CurveUtil.CreateCurve()
    c:SetType(Enum.LuaCurveType.Step)
    c:AddPoint(0, below)
    c:AddPoint(t, above)
    return c
end

local curves, curveCount = {}, 0
local function Curves(t)
    local k = math.max(1, math.min(1000, Round(t * 1000)))
    local pair = curves[k]
    if not pair then
        if curveCount >= 200 then wipe(curves); curveCount = 0 end
        pair = { drink = StepCurve(k / 1000, 1, 0), ok = StepCurve(k / 1000, 0, 1) }
        curves[k], curveCount = pair, curveCount + 1
    end
    return pair
end

-- Sets drinkRegion's alpha to 1 when your mana is below the advice's threshold (else 0), and okRegion's the other
-- way round. The values come from the game and may be secret: they are only passed on, never looked at.
-- Returns false when it can't be done (no threshold, or the client lacks the functions).
local function ApplyVerdict(a, drinkRegion, okRegion)
    if type(a) ~= "table" or type(a.threshold) ~= "number" or not ns.GateSupported() then return false end
    local pair = Curves(a.threshold)
    local ok1, d = pcall(UnitPowerPercent, "player", MANA, true, pair.drink)
    local ok2, o = pcall(UnitPowerPercent, "player", MANA, true, pair.ok)
    if not ok1 or not ok2 or type(d) == "nil" or type(o) == "nil" then return false end
    drinkRegion:SetAlpha(d)
    okRegion:SetAlpha(o)
    return true
end

---------------------------------------------------------------------------
-- Own box
---------------------------------------------------------------------------

local function Height(fs, fallback)
    local h = fs:GetStringHeight()
    return type(h) == "number" and h > 0 and h or fallback
end

local function HasText(fs)
    local t = fs:GetText()
    return type(t) == "string" and t ~= ""
end

-- Size the box to what shows: the mark on top (icon or word), then the details and the grey extra line.
-- markW / markH: the mark's size (0 when there is none).
local function Fit(markW, markH)
    local h, textW = PAD, 0
    detail:ClearAllPoints()
    detail:SetPoint("TOP", frame, "TOP", 0, -(PAD + (markH > 0 and markH + 3 or 0)))
    if markH > 0 then h = h + markH end
    if HasText(detail) then
        h = h + (markH > 0 and 3 or 0) + Height(detail, 10)
        textW = detail:GetStringWidth()
        if HasText(extra) then
            h = h + 2 + Height(extra, 10)
            textW = math.max(textW, extra:GetStringWidth())
        end
    end
    local w = math.max(markW, textW)
    frame:SetWidth(math.max(textW > 0 and 120 or 0, w + PAD * 2 + (textW > 0 and 4 or 0)))
    frame:SetHeight(h + PAD)
end

-- demo: the "drag to move" box, always in words.
local function Show(a, demo)
    local c = COLORS[a.kind] or COLORS.CHECK
    local look, details, format = ns.Look()
    if demo then look, details = "word", true end
    for _, r in ipairs({ drinkText, okText, drinkIcon, okIcon, oneIcon }) do r:Hide() end
    status:SetText("")
    local markW, markH = 0, 0
    if look == "icon" then
        if a.kind == "CHECK" then
            ns.SetIcon(drinkIcon, ICONS.DRINK, ICON_SIZE)
            ns.SetIcon(okIcon, ICONS.OK, ICON_SIZE)
            if ApplyVerdict(a, drinkIcon, okIcon) then
                drinkIcon:Show(); okIcon:Show()
                markW, markH = ICON_SIZE, ICON_SIZE
            end
        elseif ICONS[a.kind] then
            ns.SetIcon(oneIcon, ICONS[a.kind], ICON_SIZE)
            oneIcon:SetAlpha(1)
            oneIcon:Show()
            markW, markH = ICON_SIZE, ICON_SIZE
        end
    elseif look == "word" then
        if a.kind == "CHECK" and ApplyVerdict(a, drinkText, okText) then
            drinkText:Show(); okText:Show()
            markW, markH = math.max(drinkText:GetStringWidth(), okText:GetStringWidth()), Height(drinkText, 16)
        elseif (a.title or "") ~= "" then
            status:SetText(a.title)
            status:SetTextColor(c[1], c[2], c[3])
            markW, markH = status:GetStringWidth(), Height(status, 16)
        end
    end
    -- the details show when they're on, and always when there is no mark (there'd be nothing else to see)
    local text = ""
    if demo then text = a.text or ""
    elseif details or markH == 0 then text = ns.Format(format, a) end
    detail:SetText(text)
    extra:SetText(text ~= "" and a.detail or "")
    detail:SetShown(text ~= "")
    extra:SetShown(HasText(extra))
    Fit(markW, markH)
    frame:Show()
end

function ns.PlaceFrame()
    if not frame then return end
    local p = ns.db.settings.point
    frame:ClearAllPoints()
    if type(p) == "table" and p[1] then
        frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    elseif TargetFrame then
        frame:SetPoint("TOPLEFT", TargetFrame, "TOPRIGHT", 0, -8)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 220, 120)
    end
end

function ns.SetLocked(locked)
    ns.db.settings.locked = locked and true or false
    if frame then frame:EnableMouse(not ns.db.settings.locked) end
    ns.UpdateAdvice()
    if ns.RefreshOptions then ns.RefreshOptions() end
end

function ns.ResetPosition()
    ns.db.settings.point = nil
    ns.PlaceFrame()
end

local function KillsText(n, src)
    local kills = n .. " kill" .. (n == 1 and "" or "s")
    if src == "similar" then return "similar mobs, " .. kills end
    if src == "guess" then return "guess" end
    if src == "mobguess" then return kills .. " + guess" end
    return kills
end

-- The advice for a unit (your current target unless given), or nil when there is nothing to say (no living hostile
-- mob, in combat, turned off, no mana). Other addons get this same table through the SipCheck API below.
local function BuildAdvice(unit)
    local s = ns.db.settings
    if not s.enabled or not ns.hasMana or ns.InCombat() then return nil end
    local d = ns.Describe(unit or "target")
    if not d then return nil end

    local max = ns.MaxMana()
    local est, n, src, learning, extra = ns.Estimate(d)
    local a = {
        key = d.key, name = d.name, npc = d.npc,
        estimate = est and Round(est) or nil, kills = n or 0, similar = src == "similar",
        guess = src == "guess" or src == "mobguess", learning = learning or not est, maxMana = max,
    }
    local estText = est and ("~" .. Round(est) .. " mana (" .. KillsText(n, src) .. ")") or nil
    if not est then
        a.kind, a.title, a.text, a.detail = "LEARNING", "Learning", "no kills yet", ""
    elseif learning then
        a.kind, a.title, a.text, a.detail = "LEARNING", "Learning", estText, "advice after " .. s.minKills .. " kills"
    else
        local need = est * (1 + (s.margin + (extra or 0)) / 100) -- a guess gets a wider margin
        a.want = Round(need)
        local cur = ns.ManaNow()
        if cur then
            -- mana readable (not on WoW Forever): decide here
            a.mana = cur
            local haveText = "have " .. Round(cur) .. ", want " .. a.want
            if cur >= need then
                a.kind, a.title, a.text, a.detail = "OK", "OK", estText, haveText
            elseif need > max and cur >= max * MAX_SHARE then
                -- even full mana is short of the margin: drinking won't help
                a.kind, a.title, a.text, a.detail = "TIGHT", "OK (full)", estText, "costs about a full bar"
            else
                a.kind, a.title, a.text, a.detail = "DRINK", "Drink", estText, haveText
            end
        elseif max and ns.GateSupported() then
            -- the game compares: Drink below this share of your max mana, OK from it up
            a.tight = need > max * MAX_SHARE
            a.threshold = math.max(0.001, math.min(need / max, MAX_SHARE))
            a.kind, a.title, a.text = "CHECK", "", estText
            a.detail = a.tight and "costs about a full bar: drink to full" or ("need " .. a.want .. " of " .. max)
        else
            a.kind, a.title, a.text = "COST", "Needs", estText
            a.detail = "need " .. a.want .. (max and (" of " .. max) or " mana")
        end
    end
    local c = COLORS[a.kind]
    a.r, a.g, a.b = c[1], c[2], c[3]
    return a
end

---------------------------------------------------------------------------
-- Public API for other addons (Nate's Toolkit uses it to show the advice under your target's nameplate)
---------------------------------------------------------------------------

local displays = {} -- owner name -> function(advice)
local infos = {}    -- owner name -> the optional info table given to RegisterDisplay
local current       -- the advice last handed out

SipCheck = type(SipCheck) == "table" and SipCheck or {}
SipCheck.API = 3
SipCheck.COLORS = { DRINK = COLORS.DRINK, OK = COLORS.OK } -- for your Drink / OK words
SipCheck.ICONS = { DRINK = ICONS.DRINK, OK = ICONS.OK, LEARNING = ICONS.LEARNING } -- and icons

-- API 3: how the user wants the advice to read, set in SipCheck's options (Look). A copy:
--   look     "icon"  Drink / OK as SipCheck.ICONS (CHECK: two icons in the same spot, SipCheck.ApplyVerdict on
--                    them; LEARNING: the ? icon; DRINK / OK / TIGHT: SipCheck.IconFor(advice))
--            "word"  as words (SipCheck.COLORS, or advice.title)      "none"  no mark: show the details
--   details  true: the details text after the mark (SipCheck.FormatAdvice(advice))
--   format   the details template ("~{cost} mana ({source})")
function SipCheck.GetLook()
    local look, details, format = ns.Look()
    return { look = look, details = details, format = format }
end

-- The details text for an advice, in the user's words (or in template's, when given).
function SipCheck.FormatAdvice(advice, template)
    if type(template) ~= "string" then template = select(3, ns.Look()) end
    local ok, out = pcall(ns.Format, template, advice)
    return ok and out or ""
end

-- The icon for an advice SipCheck decided itself (DRINK, OK, TIGHT) or LEARNING; nil for CHECK and COST.
function SipCheck.IconFor(advice)
    return type(advice) == "table" and advice.kind ~= "CHECK" and ICONS[advice.kind] or nil
end

-- Takes look settings an addon kept before they moved here ({ look, details, format }), once: only while the
-- user hasn't set the Look in SipCheck's options. Returns true when they were taken.
function SipCheck.AdoptLook(t)
    if type(t) ~= "table" or not ns.db or ns.db.settings.lookSet then return false end
    local s = ns.db.settings
    if t.look == "icon" or t.look == "word" or t.look == "none" then s.look = t.look end
    if type(t.details) == "boolean" then s.details = t.details end
    if type(t.format) == "string" then s.format = t.format end
    s.lookSet = true
    if ns.RefreshOptions then ns.RefreshOptions() end
    if ns.UpdateAdvice then ns.UpdateAdvice(false, true) end
    return true
end

-- fn(advice) is called every time the advice may have changed, including on each mana tick out of combat. advice
-- is nil when nothing should show; otherwise a table with:
--   kind     "CHECK"   the game decides Drink / OK (WoW Forever): show two words, "Drink" and "OK", in the same
--                      spot and call SipCheck.ApplyVerdict(advice, drinkRegion, okRegion) to set their alpha.
--            "DRINK", "OK", "TIGHT"   decided by SipCheck (clients where mana is readable): title says which.
--            "LEARNING"  not enough kills yet.   "COST"  only the cost is known (no way to compare on this client).
--   title ("Drink", "Learning"; "" for CHECK), text ("~420 mana (8 kills)"), detail ("need 504 of 1100"),
--   r, g, b, estimate, kills, similar, guess (true when worked out from other mobs: first sight, or a mob's first
--   kills blended with that), learning, want, maxMana, threshold (CHECK: share of max mana, 0..1),
--   tight (CHECK: needs more than a full bar), mana (readable clients only), name, npc.
-- Return true when you displayed it: SipCheck then hides its own box. Return false (say, the target has no
-- nameplate on screen) and SipCheck shows its box instead.
-- info (optional) lets SipCheck's options panel say where the advice goes and link to your settings:
--   where    "under your target's nameplate"       (where you show it)
--   shows    function() return true end           (false while your user has turned your display off)
--   options  function() open your settings end    (SipCheck's panel shows a button for it)
function SipCheck.RegisterDisplay(owner, fn, info)
    if type(owner) ~= "string" or type(fn) ~= "function" then return false end
    displays[owner] = fn
    infos[owner] = type(info) == "table" and info or nil
    if ns.UpdateAdvice then ns.UpdateAdvice(false, true) end
    return true
end

function SipCheck.UnregisterDisplay(owner)
    displays[owner] = nil
    infos[owner] = nil
    if ns.UpdateAdvice then ns.UpdateAdvice(false, true) end
end

-- Ask SipCheck to work the advice out again and hand it to every display (e.g. when your nameplate appeared).
function SipCheck.Refresh()
    if ns.UpdateAdvice then ns.UpdateAdvice(false, true) end
end

function SipCheck.GetAdvice() return current end

-- The same advice for any unit token ("mouseover", "nameplate3", "party1target", ...), worked out on the spot, for
-- tooltips and other displays that aren't about your target. nil when there is nothing to say: not a living mob you
-- can attack, in combat, SipCheck turned off, or you have no mana. Nothing is handed to the displays.
-- New after 2.2.0: check that it exists (type(SipCheck.GetAdviceFor) == "function") before calling it.
function SipCheck.GetAdviceFor(unit)
    if type(unit) ~= "string" or unit == "" or not ns.db then return nil end
    local ok, a = pcall(BuildAdvice, unit)
    if ok then return a end
    ns.Debug("advice for " .. unit .. " failed: " .. tostring(a))
    return nil
end

-- Opens SipCheck's options panel (other addons can link to it).
function SipCheck.OpenOptions()
    if ns.OpenOptions then ns.OpenOptions() end
end

-- For "CHECK" advice: sets drinkRegion's alpha (shown below the threshold) and okRegion's (shown at or above it)
-- from the game's comparison with your hidden mana. Returns false when it can't; then show advice.text alone.
function SipCheck.ApplyVerdict(advice, drinkRegion, okRegion)
    local ok, done = pcall(ApplyVerdict, advice, drinkRegion, okRegion)
    return ok and done == true
end

-- The registered displays, sorted by owner: { owner, where, on (false when its user turned it off), options }.
function ns.Displays()
    local list = {}
    for owner in pairs(displays) do
        local info = infos[owner] or {}
        local on = true
        if type(info.shows) == "function" then
            local ok, v = pcall(info.shows)
            on = not ok or v ~= false
        end
        list[#list + 1] = {
            owner = owner, on = on,
            where = type(info.where) == "string" and info.where or nil,
            options = type(info.options) == "function" and info.options or nil,
        }
    end
    table.sort(list, function(x, y) return x.owner < y.owner end)
    return list
end

function ns.DisplayOwners()
    local list = {}
    for _, d in ipairs(ns.Displays()) do list[#list + 1] = d.owner end
    return list
end

-- newTarget: the target just changed. force: hand the advice to other displays even when nothing changed.
function ns.UpdateAdvice(newTarget, force)
    if not frame or not ns.db then return end
    local s = ns.db.settings
    local a = BuildAdvice()
    local wasNil = current == nil
    current = a
    if not a and wasNil and s.locked and not newTarget and not force then
        frame:Hide() -- nothing to show before or now (in combat this runs on every mana tick): skip the displays
        return
    end

    local elsewhere = false
    for owner, fn in pairs(displays) do
        local ok, shown = pcall(fn, a)
        if not ok then
            ns.Debug(owner .. " couldn't show the advice: " .. tostring(shown))
        elseif shown == true then
            elsewhere = true
        end
    end

    if not s.locked then
        Show({ kind = "LEARNING", title = "SipCheck", text = "drag to move", detail = "/sc lock when done" }, true)
    elseif a and not elsewhere then
        Show(a)
    else
        frame:Hide()
    end
end

function ns.InitUI()
    frame = CreateFrame("Frame", "SipCheckIndicator", UIParent, "BackdropTemplate")
    frame:SetSize(120, 44)
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    -- a flat dark box with a thin neutral edge: the words carry the colour
    frame:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    frame:SetBackdropColor(0.04, 0.04, 0.06, 0.82)
    frame:SetBackdropBorderColor(BORDER[1], BORDER[2], BORDER[3], BORDER[4])
    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        -- store as a plain offset from UIParent's bottom-left so it survives reloads
        ns.db.settings.point = { "TOPLEFT", "BOTTOMLEFT", Round(self:GetLeft()), Round(self:GetTop()) }
        ns.PlaceFrame()
    end)

    -- every line is centred; the word line on top, then the cost, then the detail in grey
    status = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    status:SetPoint("TOP", 0, -PAD)
    -- "Drink" and "OK" share the status line; the game's comparison decides which one is visible
    drinkText = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    drinkText:SetPoint("TOP", 0, -PAD)
    drinkText:SetText("Drink")
    drinkText:SetTextColor(COLORS.DRINK[1], COLORS.DRINK[2], COLORS.DRINK[3])
    okText = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    okText:SetPoint("TOP", 0, -PAD)
    okText:SetText("OK")
    okText:SetTextColor(COLORS.OK[1], COLORS.OK[2], COLORS.OK[3])
    detail = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    detail:SetPoint("TOP", drinkText, "BOTTOM", 0, -3) -- drinkText always has text, so the line keeps its height
    extra = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    extra:SetPoint("TOP", detail, "BOTTOM", 0, -2)
    for _, fs in ipairs({ status, drinkText, okText, detail, extra }) do
        fs:SetJustifyH("CENTER")
        fs:SetWordWrap(false)
    end
    -- or as icons, in the same spot: the game picks between the Drink and OK icons the same way; oneIcon is a
    -- fixed one (the ? while learning, or a verdict SipCheck decided itself)
    drinkIcon = frame:CreateTexture(nil, "OVERLAY")
    okIcon = frame:CreateTexture(nil, "OVERLAY")
    oneIcon = frame:CreateTexture(nil, "OVERLAY")
    for _, t in ipairs({ drinkIcon, okIcon, oneIcon }) do
        t:SetPoint("TOP", 0, -PAD)
        t:SetSize(ICON_SIZE, ICON_SIZE)
        t:Hide()
    end
    frame.status, frame.detail, frame.extra, frame.drink, frame.ok = status, detail, extra, drinkText, okText
    frame.drinkIcon, frame.okIcon, frame.icon = drinkIcon, okIcon, oneIcon

    frame:EnableMouse(not ns.db.settings.locked)
    frame:Hide()
    ns.PlaceFrame()
    ns.UpdateAdvice()
end
