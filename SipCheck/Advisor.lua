-- SipCheck indicator: when you target a living mob out of combat, says Drink, OK or Learning.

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

-- newTarget: the target just changed (the Drink sound plays once per target).
function ns.UpdateAdvice(newTarget)
    if not frame then return end
    local s = ns.db.settings
    if not s.locked then
        return Show("LEARNING", "SipCheck", "drag to move", "/sc lock when done")
    end
    if not s.enabled or not ns.hasMana or ns.InCombat() then
        frame:Hide()
        return
    end
    local d = ns.Describe("target")
    if not d then
        frame:Hide()
        lastWarned = nil
        return
    end

    local cur, max = ns.ManaNow()
    local est, n, src, learning = ns.Estimate(d)
    if not cur then
        return Show("UNKNOWN", "?", "mana unreadable",
            est and ("~" .. Round(est) .. " mana (" .. KillsText(n, src) .. ")") or nil)
    end
    if not est then
        return Show("LEARNING", "Learning", "no kills yet", "kill one to start")
    end
    local estText = "~" .. Round(est) .. " mana (" .. KillsText(n, src) .. ")"
    if learning then
        return Show("LEARNING", "Learning", estText, "advice after " .. s.minKills .. " kills")
    end

    local need = est * (1 + s.margin / 100)
    local haveText = "have " .. Round(cur) .. ", want " .. Round(need)
    if cur >= need then
        Show("OK", "OK", estText, haveText)
    elseif need > max and cur >= max * 0.98 then
        -- even full mana is short of the margin: drinking won't help
        Show("TIGHT", "OK (full)", estText, "costs more than your margin allows")
    else
        Show("DRINK", "Drink", estText, haveText)
        if s.sound and newTarget and lastWarned ~= d.key then PlayWarning() end
        lastWarned = d.key
        return
    end
    if newTarget then lastWarned = nil end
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
