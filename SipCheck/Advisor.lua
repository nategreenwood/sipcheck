-- SipCheck indicator: when you target a living mob out of combat, says Drink, OK or Learning.
-- Its own box shows unless another addon (Nate's Toolkit) displays the advice through the SipCheck API.

local _, ns = ...

local COLORS = {
    DRINK = { 1, 0.3, 0.25 },
    OK = { 0.35, 1, 0.35 },
    TIGHT = { 1, 0.6, 0.2 },
    LEARNING = { 1, 0.82, 0 },
    UNKNOWN = { 0.7, 0.7, 0.7 },
}

local frame, status, detail, extra
local lastWarned -- target key we already played the Drink sound for

local function Round(v) return math.floor(v + 0.5) end

local function PlayWarning()
    if not (PlaySound and SOUNDKIT) then return end
    local id = SOUNDKIT.ALARM_CLOCK_WARNING_2 or SOUNDKIT.RAID_WARNING
    if id then pcall(PlaySound, id, "Master") end
end

local function Fit()
    local w = math.max(status:GetStringWidth(), detail:GetStringWidth(), extra:GetStringWidth())
    frame:SetWidth(math.max(110, w + 20))
    frame:SetHeight(extra:GetText() and extra:GetText() ~= "" and 58 or 44)
end

local function Show(kind, title, line1, line2)
    local c = COLORS[kind]
    status:SetText(title)
    status:SetTextColor(c[1], c[2], c[3])
    detail:SetText(line1 or "")
    extra:SetText(line2 or "")
    frame:SetBackdropBorderColor(c[1], c[2], c[3], 0.9)
    Fit()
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
end

local function KillsText(n, src)
    local kills = n .. " kill" .. (n == 1 and "" or "s")
    if src == "similar" then return "similar mobs, " .. kills end
    return kills
end

-- The advice for your current target, or nil when there is nothing to say (no living hostile target, in combat,
-- turned off, no mana). Other addons get this same table through the SipCheck API below.
local function BuildAdvice()
    local s = ns.db.settings
    if not s.enabled or not ns.hasMana or ns.InCombat() then return nil end
    local d = ns.Describe("target")
    if not d then return nil end

    local cur, max = ns.ManaNow()
    local est, n, src, learning = ns.Estimate(d)
    local a = {
        key = d.key, name = d.name, npc = d.npc,
        estimate = est and Round(est) or nil, kills = n or 0, similar = src == "similar",
        learning = learning or not est, mana = cur, maxMana = max,
    }
    local estText = est and ("~" .. Round(est) .. " mana (" .. KillsText(n, src) .. ")") or nil
    if not cur then
        a.kind, a.title, a.text, a.detail = "UNKNOWN", "?", "mana unreadable", estText
    elseif not est then
        a.kind, a.title, a.text, a.detail = "LEARNING", "Learning", "no kills yet", "kill one to start"
    elseif learning then
        a.kind, a.title, a.text, a.detail = "LEARNING", "Learning", estText, "advice after " .. s.minKills .. " kills"
    else
        local need = est * (1 + s.margin / 100)
        a.want = Round(need)
        local haveText = "have " .. Round(cur) .. ", want " .. a.want
        if cur >= need then
            a.kind, a.title, a.text, a.detail = "OK", "OK", estText, haveText
        elseif need > max and cur >= max * 0.98 then
            -- even full mana is short of the margin: drinking won't help
            a.kind, a.title, a.text, a.detail = "TIGHT", "OK (full)", estText, "costs more than your margin allows"
        else
            a.kind, a.title, a.text, a.detail = "DRINK", "Drink", estText, haveText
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
local current       -- the advice last handed out

SipCheck = type(SipCheck) == "table" and SipCheck or {}
SipCheck.API = 1

-- fn(advice) is called every time the advice may have changed. advice is nil when nothing should show; otherwise a
-- table with kind ("DRINK", "OK", "TIGHT", "LEARNING", "UNKNOWN"), title ("Drink"), text ("~420 mana (8 kills)"),
-- detail ("have 380, want 504"), r, g, b, estimate, kills, similar, learning, mana, maxMana, want, name, npc.
-- Return true when you displayed it: SipCheck then hides its own box. Return false (say, the target has no
-- nameplate on screen) and SipCheck shows its box instead.
function SipCheck.RegisterDisplay(owner, fn)
    if type(owner) ~= "string" or type(fn) ~= "function" then return false end
    displays[owner] = fn
    if ns.UpdateAdvice then ns.UpdateAdvice(false, true) end
    return true
end

function SipCheck.UnregisterDisplay(owner)
    displays[owner] = nil
    if ns.UpdateAdvice then ns.UpdateAdvice(false, true) end
end

-- Ask SipCheck to work the advice out again and hand it to every display (e.g. when your nameplate appeared).
function SipCheck.Refresh()
    if ns.UpdateAdvice then ns.UpdateAdvice(false, true) end
end

function SipCheck.GetAdvice() return current end

function ns.DisplayOwners()
    local list = {}
    for owner in pairs(displays) do list[#list + 1] = owner end
    table.sort(list)
    return list
end

-- newTarget: the target just changed (the Drink sound plays once per target).
-- force: hand the advice to other displays even when nothing changed.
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
        Show("LEARNING", "SipCheck", "drag to move", "/sc lock when done")
    elseif a and not elsewhere then
        Show(a.kind, a.title, a.text, a.detail)
    else
        frame:Hide()
    end

    -- the sound belongs to selecting a target only: other addons' refreshes run around the same time and must not
    -- use it up or repeat it
    if newTarget then
        local drink = a and a.kind == "DRINK"
        if drink and s.sound and lastWarned ~= a.key then PlayWarning() end
        lastWarned = drink and a.key or nil
    end
end

function ns.InitUI()
    frame = CreateFrame("Frame", "SipCheckIndicator", UIParent, "BackdropTemplate")
    frame:SetSize(130, 44)
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    frame:SetBackdropColor(0, 0, 0, 0.75)
    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        -- store as a plain offset from UIParent's bottom-left so it survives reloads
        ns.db.settings.point = { "TOPLEFT", "BOTTOMLEFT", Round(self:GetLeft()), Round(self:GetTop()) }
        ns.PlaceFrame()
    end)

    status = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    status:SetPoint("TOP", 0, -7)
    detail = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    detail:SetPoint("TOP", status, "BOTTOM", 0, -3)
    extra = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    extra:SetPoint("TOP", detail, "BOTTOM", 0, -2)
    frame.status, frame.detail, frame.extra = status, detail, extra

    frame:EnableMouse(not ns.db.settings.locked)
    frame:Hide()
    ns.PlaceFrame()
    ns.UpdateAdvice()
end
