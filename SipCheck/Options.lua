-- SipCheck options panel (Esc > Options > AddOns > SipCheck) and slash commands (/sipcheck, /sc).

local _, ns = ...

local function S() return ns.db.settings end
local function Round(v) return math.floor(v + 0.5) end

StaticPopupDialogs["SIPCHECK_RESET"] = {
    text = "Forget every mana cost SipCheck has learned for this character?",
    button1 = YES or "Yes",
    button2 = NO or "No",
    OnAccept = function() ns.ResetData() end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

---------------------------------------------------------------------------
-- Panel
---------------------------------------------------------------------------

local panel = CreateFrame("Frame")
panel.name = "SipCheck"
local controls = {}

local function Refresh()
    for _, c in ipairs(controls) do c:Refresh() end
end

local function Check(y, label, key, tip, onChange)
    local cb = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    cb:SetPoint("TOPLEFT", 16, y)
    local text = cb.Text or cb.text or cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    text:ClearAllPoints()
    text:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    text:SetFontObject("GameFontHighlight")
    text:SetText(label)
    local hint = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -2)
    hint:SetText(tip or "")
    cb:SetScript("OnClick", function(self)
        S()[key] = self:GetChecked() and true or false
        if onChange then onChange() end
        ns.UpdateAdvice()
    end)
    function cb:Refresh() self:SetChecked(S()[key] and true or false) end
    controls[#controls + 1] = cb
    return cb
end

local function Slider(y, label, key, minV, maxV, step, fmt, tip)
    local holder = CreateFrame("Frame", nil, panel)
    holder:SetSize(260, 52)
    holder:SetPoint("TOPLEFT", 22, y)
    local title = holder:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    title:SetPoint("TOPLEFT")
    title:SetText(label)
    local value = holder:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    value:SetPoint("TOPRIGHT")
    local hint = holder:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", 0, -38)
    hint:SetText(tip or "")

    local s = CreateFrame("Slider", nil, holder)
    s:SetOrientation("HORIZONTAL")
    s:SetSize(260, 18)
    s:SetPoint("TOPLEFT", 0, -16)
    s:SetMinMaxValues(minV, maxV)
    s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    s:GetThumbTexture():SetSize(32, 32)
    local track = s:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("LEFT"); track:SetPoint("RIGHT"); track:SetHeight(6)
    track:SetColorTexture(0.15, 0.15, 0.18, 0.95)
    s:EnableMouseWheel(true)
    s:SetScript("OnMouseWheel", function(self, delta)
        self:SetValue(math.max(minV, math.min(maxV, self:GetValue() + delta * step)))
    end)
    s:SetScript("OnValueChanged", function(_, v)
        v = math.floor(v / step + 0.5) * step
        value:SetText(fmt(v))
        if not holder.updating and S()[key] ~= v then
            S()[key] = v
            ns.UpdateAdvice()
        end
    end)
    function holder:Refresh()
        self.updating = true
        s:SetValue(S()[key])
        value:SetText(fmt(S()[key]))
        self.updating = false
    end
    controls[#controls + 1] = holder
    return holder
end

local function Button(x, y, label, onClick)
    local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    b:SetSize(150, 24)
    b:SetPoint("TOPLEFT", x, y)
    b:SetText(label)
    b:SetScript("OnClick", onClick)
    return b
end

local built = false
local function Build()
    if built then return end
    built = true
    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("SipCheck")
    local sub = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    sub:SetWidth(560)
    sub:SetJustifyH("LEFT")
    sub:SetText("Learns how much mana each mob costs you to kill (from the spells you cast), then says Drink or OK "
        .. "when you target the next one. Data is saved per character. /sc status lists what it has learned.")

    Check(-64, "Enabled", "enabled", "Learn from fights and show the indicator.")
    Slider(-110, "Safety margin", "margin", 0, 100, 5, function(v) return v .. "%" end,
        "Mana wanted on top of the expected cost before it says OK.")
    Slider(-172, "Kills before advising", "minKills", 1, 10, 1, function(v) return tostring(v) end,
        "Until then the indicator says Learning.")
    Check(-236, "Report each learned kill in chat", "report", "One line per kill with the new average.")
    local multi = Check(-276, "Learn from fights with several kills", "multi", "The mana is split evenly between "
        .. "the mobs that died. Off: those fights are not recorded.")
    multi:SetScript("OnClick", function(self) S().multi = self:GetChecked() and "split" or "skip" end)
    function multi:Refresh() self:SetChecked(S().multi ~= "skip") end
    Check(-316, "Lock indicator position", "locked", "Untick to drag the indicator somewhere else.",
        function() ns.SetLocked(S().locked) end)

    Button(16, -364, "Reset position", function()
        S().point = nil
        ns.PlaceFrame()
    end)
    Button(176, -364, "Reset learned data", function() StaticPopup_Show("SIPCHECK_RESET") end)
    Button(336, -364, "Print status", function() ns.PrintStatus() end)

    local where = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    where:SetPoint("TOPLEFT", 16, -404)
    where:SetWidth(560)
    where:SetJustifyH("LEFT")
    controls[#controls + 1] = { Refresh = function()
        local owners = ns.DisplayOwners()
        if #owners == 0 then
            where:SetText("The advice shows in SipCheck's own box, beside the target frame unless you move it.")
        else
            where:SetText("The advice shows under your target's nameplate (" .. table.concat(owners, ", ")
                .. "). When the nameplate isn't on screen, it shows in SipCheck's own box instead.")
        end
    end }
end

panel:SetScript("OnShow", function()
    Build()
    Refresh()
end)

local category
if Settings and Settings.RegisterCanvasLayoutCategory then
    category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
    Settings.RegisterAddOnCategory(category)
elseif InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(panel)
end

function ns.OpenOptions()
    if category and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory((category.GetID and category:GetID()) or category.ID)
    elseif InterfaceOptionsFrame_OpenToCategory then
        InterfaceOptionsFrame_OpenToCategory(panel)
        InterfaceOptionsFrame_OpenToCategory(panel)
    end
end

function SipCheck_OnAddonCompartmentClick() ns.OpenOptions() end

---------------------------------------------------------------------------
-- Status
---------------------------------------------------------------------------

local function RelText(rel)
    if rel == "skull" then return "skull level" end
    local n = tonumber(rel)
    if not n then return "unknown level" end
    if n == 0 then return "your level" end
    return math.abs(n) .. (n > 0 and " above" or " below")
end

-- How Drink / OK gets decided on this client.
function ns.VerdictMode()
    if ns.ManaNow() then return "decided by SipCheck (your mana is readable)" end
    if ns.GateSupported() and ns.MaxMana() then return "shown by the game (your mana is hidden from addons)" end
    return "not available on this client, costs only"
end

function ns.PrintStatus(filter)
    local db, s = ns.db, ns.db.settings
    filter = filter and filter ~= "" and filter:lower() or nil
    local mobs = {}
    for id, r in pairs(db.npcs) do
        if not filter or (r.name and r.name:lower():find(filter, 1, true)) then
            mobs[#mobs + 1] = { id = id, r = r }
        end
    end
    table.sort(mobs, function(a, b)
        if a.r.n ~= b.r.n then return a.r.n > b.r.n end
        return (a.r.name or "") < (b.r.name or "")
    end)

    ns.Say(string.format("%s, margin %d%%, advice after %d kills, multi-mob fights %s.",
        s.enabled and "on" or "|cffff6060off|r", s.margin, s.minKills, s.multi == "skip" and "skipped" or "split"))
    print("  Max mana: " .. (ns.MaxMana() or "hidden") .. ". Drink / OK: " .. ns.VerdictMode() .. ".")
    if #mobs == 0 then
        print(filter and "  No learned mobs match that name." or "  No mobs learned yet: kill something.")
    end
    local limit = filter and 50 or 20
    for i, e in ipairs(mobs) do
        if i > limit then
            print(string.format("  ...and %d more (/sc status <name> to search)", #mobs - limit))
            break
        end
        local r = e.r
        print(string.format("  %s%s: ~%d mana (%d kill%s, last %d)", r.name or ("NPC " .. e.id),
            r.level and (" (" .. r.level .. ")") or "", Round(r.avg), r.n, r.n == 1 and "" or "s", Round(r.last or r.avg)))
    end
    if filter then return end

    local groups = {}
    for k, g in pairs(db.groups) do groups[#groups + 1] = { k = k, g = g } end
    table.sort(groups, function(a, b) return a.g.n > b.g.n end)
    if #groups > 0 then print("  Fallbacks for unknown mobs:") end
    for i, e in ipairs(groups) do
        if i > 10 then break end
        local ctype, class, rel = strsplit("|", e.k)
        print(string.format("    %s %s, %s: ~%d mana (%d kill%s)", ctype == "*" and "any" or ctype, class,
            RelText(rel), Round(e.g.avg), e.g.n, e.g.n == 1 and "" or "s"))
    end
end

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------

local HELP = {
    "/sc - options",
    "/sc status [name] - learned mobs and averages",
    "/sc on | off - turn SipCheck on or off",
    "/sc margin <0-100> - safety margin in %",
    "/sc unlock | lock - move the indicator",
    "/sc reset - forget learned data (asks first)",
    "/sc probe - what this client lets SipCheck read",
    "/sc debug - explain why a fight was not learned",
}

SLASH_SIPCHECK1 = "/sipcheck"
SLASH_SIPCHECK2 = "/sc"
SlashCmdList.SIPCHECK = function(msg)
    local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = (cmd or ""):lower()
    local s = S()
    if cmd == "" or cmd == "options" or cmd == "config" then
        ns.OpenOptions()
    elseif cmd == "status" or cmd == "list" then
        ns.PrintStatus(rest)
    elseif cmd == "on" or cmd == "off" then
        s.enabled = cmd == "on"
        ns.Say(s.enabled and "on." or "off.")
        ns.UpdateAdvice()
    elseif cmd == "margin" then
        local v = tonumber(rest)
        if v and v >= 0 and v <= 100 then
            s.margin = Round(v)
            ns.Say("safety margin " .. s.margin .. "%.")
            ns.UpdateAdvice()
        else
            ns.Say("margin is " .. s.margin .. "%. Use /sc margin <0-100>.")
        end
    elseif cmd == "unlock" or cmd == "move" then
        ns.SetLocked(false)
        ns.Say("drag the indicator, then /sc lock.")
    elseif cmd == "lock" then
        ns.SetLocked(true)
    elseif cmd == "reset" then
        StaticPopup_Show("SIPCHECK_RESET")
    elseif cmd == "probe" then
        local mana = (Enum and Enum.PowerType and Enum.PowerType.Mana) or 0
        local function State(fn)
            local ok, v = pcall(fn, "player", mana)
            return not ok and "error" or (ns.IsSecret(v) and "hidden" or ("readable (" .. tostring(v) .. ")"))
        end
        ns.Say(string.format("%s: current mana %s, max mana %s. Drink / OK: %s.",
            ns.InCombat() and "in combat" or "out of combat", State(UnitPower), State(UnitPowerMax), ns.VerdictMode()))
    elseif cmd == "debug" then
        ns.db.debug = not ns.db.debug
        ns.Say("debug messages " .. (ns.db.debug and "on." or "off."))
    else
        for _, line in ipairs(HELP) do print("  " .. line) end
    end
end
