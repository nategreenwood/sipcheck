-- SipCheck options panel (Esc > Options > AddOns > SipCheck) and slash commands (/sipcheck, /sc).
-- Every setting lives here, including how the advice reads (Look), which other addons that show it follow too.
-- Where another addon shows the advice (Nate's Toolkit under the target's nameplate), that addon owns where and how
-- big; this panel says where the advice goes and links to that addon's options.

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
ns.optionsPanel = panel
local controls = {}
local WIDTH = 560     -- text width
local LEFT = 16

local function Refresh()
    if not ns.db then return end
    for _, c in ipairs(controls) do c:Refresh() end
end
ns.RefreshOptions = function() if panel:IsShown() then Refresh() end end

-- The panel is laid out top to bottom: each helper places its widget at the cursor `y` and moves it down.
local y = -16
local function Space(px) y = y - px end

local function Label(template, text, x, width)
    local fs = panel:CreateFontString(nil, "ARTWORK", template)
    fs:SetPoint("TOPLEFT", x or LEFT, y)
    fs:SetJustifyH("LEFT")
    fs:SetWidth(width or WIDTH)
    fs:SetText(text or "")
    return fs
end

local function Heading(text)
    Space(10)
    local fs = Label("GameFontNormal", text)
    local line = panel:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 0.82, 0, 0.25)
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", LEFT, y - 16)
    line:SetWidth(WIDTH)
    Space(24)
    return fs
end

local function Check(label, key, hint, onChange)
    local cb = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb:SetPoint("TOPLEFT", LEFT - 2, y + 2)
    local text = type(cb.Text) == "table" and cb.Text or type(cb.text) == "table" and cb.text
        or cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    text:ClearAllPoints()
    text:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    text:SetFontObject("GameFontHighlight")
    text:SetText(label)
    cb:SetScript("OnClick", function(self)
        S()[key] = self:GetChecked() and true or false
        if onChange then onChange() end
        ns.UpdateAdvice()
    end)
    function cb:Refresh() self:SetChecked(S()[key] and true or false) end
    controls[#controls + 1] = cb
    Space(22)
    if hint then
        Label("GameFontDisableSmall", hint, LEFT + 28, WIDTH - 28)
        Space(16)
    end
    Space(6)
    return cb
end

local function Slider(label, key, minV, maxV, step, fmt, hint)
    local holder = CreateFrame("Frame", nil, panel)
    holder:SetSize(280, 36)
    holder:SetPoint("TOPLEFT", LEFT + 4, y)
    local title = holder:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    title:SetPoint("TOPLEFT")
    title:SetText(label)
    local value = holder:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    value:SetPoint("TOPRIGHT")

    local s = CreateFrame("Slider", nil, holder)
    s:SetOrientation("HORIZONTAL")
    s:SetSize(280, 18)
    s:SetPoint("TOPLEFT", 0, -16)
    s:SetMinMaxValues(minV, maxV)
    s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    s:GetThumbTexture():SetSize(32, 32)
    local edge = s:CreateTexture(nil, "BACKGROUND")
    edge:SetPoint("LEFT", -1, 0); edge:SetPoint("RIGHT", 1, 0); edge:SetHeight(8)
    edge:SetColorTexture(0.45, 0.45, 0.5, 0.6)
    local track = s:CreateTexture(nil, "BORDER")
    track:SetPoint("LEFT"); track:SetPoint("RIGHT"); track:SetHeight(6)
    track:SetColorTexture(0.1, 0.1, 0.12, 0.95)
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
    -- the hint sits to the right of the slider, so each slider takes one row
    if hint then
        local fs = Label("GameFontDisableSmall", hint, LEFT + 300, WIDTH - 300)
        fs:ClearAllPoints()
        fs:SetPoint("LEFT", s, "RIGHT", 16, 0)
    end
    Space(44)
    return holder
end

-- A row of buttons: { { label, onClick, width }, ... }. Returns the buttons.
local function Buttons(list)
    local x, out = LEFT, {}
    for _, b in ipairs(list) do
        local btn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        btn:SetSize(b[3] or 140, 22)
        btn:SetPoint("TOPLEFT", x, y)
        btn:SetText(b[1])
        btn:SetScript("OnClick", b[2])
        x = x + (b[3] or 140) + 8
        out[#out + 1] = btn
    end
    Space(30)
    return out
end

-- One row: the label, then a radio button per choice ({ { label, value }, ... }) for S()[key].
local function Choice(label, key, choices, onChange)
    local fs = Label("GameFontHighlight", label)
    fs:SetWidth(110)
    local x, buttons = LEFT + 116, {}
    for _, c in ipairs(choices) do
        local rb = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
        rb:SetSize(22, 22)
        rb:SetPoint("TOPLEFT", x, y + 4)
        local text = type(rb.Text) == "table" and rb.Text or type(rb.text) == "table" and rb.text
            or rb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        text:ClearAllPoints()
        text:SetPoint("LEFT", rb, "RIGHT", 2, 0)
        text:SetFontObject("GameFontHighlight")
        text:SetText(c[1])
        rb:SetScript("OnClick", function()
            S()[key] = c[2]
            if onChange then onChange() end
            Refresh()
        end)
        rb.value = c[2]
        buttons[#buttons + 1] = rb
        x = x + 80
    end
    controls[#controls + 1] = { Refresh = function()
        for _, rb in ipairs(buttons) do rb:SetChecked(S()[key] == rb.value) end
    end }
    Space(26)
    return buttons
end

-- A text box for S()[key]: saved on Enter or when you click away, Escape puts the saved text back. Returns the box.
local function Input(label, key, onChange, extraButton)
    local fs = Label("GameFontHighlight", label)
    fs:SetWidth(110)
    local box = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    box:SetSize(260, 20)
    box:SetPoint("TOPLEFT", LEFT + 122, y + 3)
    box:SetAutoFocus(false)
    box:SetMaxLetters(120)
    local function Save(self)
        local v = self:GetText()
        if type(v) ~= "string" then return end
        if S()[key] ~= v then
            S()[key] = v
            if onChange then onChange() end
        end
    end
    box:SetScript("OnEnterPressed", function(self) Save(self); self:ClearFocus() end)
    box:SetScript("OnEditFocusLost", Save)
    box:SetScript("OnEscapePressed", function(self) self:SetText(S()[key] or ""); self:ClearFocus() end)
    function box:Refresh()
        if not (self.HasFocus and self:HasFocus()) then self:SetText(S()[key] or "") end
    end
    controls[#controls + 1] = box
    if extraButton then
        local btn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        btn:SetSize(extraButton[3] or 80, 22)
        btn:SetPoint("LEFT", box, "RIGHT", 10, 0)
        btn:SetText(extraButton[1])
        btn:SetScript("OnClick", extraButton[2])
        box.button = btn
    end
    Space(26)
    return box
end

local function Version()
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    if type(get) ~= "function" then return nil end
    local ok, v = pcall(get, "SipCheck", "Version")
    return ok and type(v) == "string" and v or nil
end

local built = false
local function Build()
    if built then return end
    built = true
    local title = Label("GameFontNormalLarge", "SipCheck", LEFT, 200)
    local version = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    version:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 6, 1)
    version:SetText(Version() and ("v" .. Version()) or "")
    title:SetWidth(title:GetStringWidth() + 2)
    Space(24)
    Label("GameFontHighlightSmall", "Learns how much mana each mob costs you to kill, then says Drink or OK when you "
        .. "target the next one, out of combat. Saved per character.")
    Space(26)

    Heading("Advice")
    Check("Enabled", "enabled", "Off: SipCheck stops learning and shows nothing. /sc on and /sc off do the same.")
    Slider("Safety margin", "margin", 0, 100, 5, function(v) return v .. "%" end,
        "Mana wanted on top of the usual cost before it says OK.")
    Slider("Kills before advice", "minKills", 1, 10, 1, function(v) return tostring(v) end,
        "Until then it says Learning.")

    -- how the advice reads: in SipCheck's box and in other addons that show it (Nate's Toolkit)
    Heading("Look")
    local function LookChanged()
        S().lookSet = true
        ns.UpdateAdvice(false, true)
    end
    panel.look = Choice("Drink / OK as", "look", { { "Icon", "icon" }, { "Word", "word" }, { "None", "none" } },
        LookChanged)
    Label("GameFontDisableSmall", "Icon: a water bottle when you should drink, a green tick when you're fine, a yellow "
        .. "? while it's still learning. Also under Nate's Toolkit's nameplates and in its tooltips.")
    Space(30)
    panel.details = Check("Details: the cost after it", "details", "None always shows the details.", LookChanged)
    panel.format = Input("Details text", "format", LookChanged, { "Defaults", function()
        local s = S()
        s.look, s.details, s.format = ns.DEFAULTS.look, ns.DEFAULTS.details, ns.DEFAULTS.format
        LookChanged()
        Refresh()
    end, 90 })
    local help = {}
    for _, t in ipairs(ns.TOKENS) do help[#help + 1] = t[1] end
    Label("GameFontDisableSmall", "Filled in: " .. table.concat(help, " ") .. ". For example {cost}/{max} ({percent}).")
    Space(18)

    Heading("Where it shows")
    local where = Label("GameFontHighlightSmall", "")
    Space(30)
    local row = Buttons({
        { "Move box", function() ns.SetLocked(not S().locked) end, 120 },
        { "Reset position", function() ns.ResetPosition() end, 120 },
        { "", function(self) if self.open then pcall(self.open) end end, 170 },
    })
    local move, link = row[1], row[3]
    panel.where, panel.move, panel.link = where, move, link -- for the tests
    controls[#controls + 1] = { Refresh = function()
        move:SetText(S().locked and "Move box" or "Done moving")
        local on, off = {}, nil
        link.open = nil
        for _, d in ipairs(ns.Displays()) do
            if d.on then on[#on + 1] = d else off = off or d end
            if d.options and not link.open then
                link.open = d.options
                link:SetText(d.owner .. " options")
            end
        end
        if #on > 0 then
            local d = on[1]
            where:SetText(string.format("%s (%s); SipCheck's own box otherwise.",
                (d.where or "Shown by another addon"):gsub("^%l", string.upper), d.owner))
        elseif off then
            where:SetText("SipCheck's own box, beside the target frame until you move it. " .. off.owner
                .. " can show it " .. (off.where or "instead") .. ": turn that on in its options.")
        else
            where:SetText("SipCheck's own box, beside the target frame until you move it.")
        end
        link:SetShown(link.open ~= nil)
    end }

    Heading("Learning")
    Check("Chat line for each learned kill", "report", nil)
    local multi = Check("Learn from fights with several kills", "multi",
        "The mana is split evenly between the mobs that died. Off: those fights aren't learned.")
    multi:SetScript("OnClick", function(self) S().multi = self:GetChecked() and "split" or "skip" end)
    function multi:Refresh() self:SetChecked(S().multi ~= "skip") end

    Heading("Learned data")
    Buttons({
        { "List in chat", function() ns.PrintStatus() end, 120 },
        { "Forget everything...", function() StaticPopup_Show("SIPCHECK_RESET") end, 150 },
    })
    Label("GameFontDisableSmall", "/sc status <name> finds one mob. /sc debug says why a fight wasn't learned.")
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

-- One line on what this client lets SipCheck read, and how Drink / OK is decided.
function ns.ClientLine()
    local mana = (Enum and Enum.PowerType and Enum.PowerType.Mana) or 0
    local function State(fn)
        local ok, v = pcall(fn, "player", mana)
        return not ok and "error" or (ns.IsSecret(v) and "hidden" or ("readable (" .. tostring(v) .. ")"))
    end
    return string.format("%s: current mana %s, max mana %s. Drink / OK: %s.",
        ns.InCombat() and "In combat" or "Out of combat", State(UnitPower), State(UnitPowerMax), ns.VerdictMode())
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
    print("  " .. ns.ClientLine())
    local model = db.model
    if model and model.avg and (model.n or 0) >= s.minKills then
        print(string.format("  First-sight guess: ~%d mana for a normal mob of your level, from %d kills "
            .. "(+%d%% margin on a guess).", math.floor(model.avg + 0.5), model.n, ns.GUESS_EXTRA))
    else
        print(string.format("  First-sight guesses start after %d kills of anything.", s.minKills))
    end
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
    if #groups > 0 then print("  Similar mobs (used for mobs you haven't fought yet):") end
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
    "/sc on | off - turn SipCheck on or off",
    "/sc status [name] - what it has learned, and what this client lets it read",
    "/sc margin <0-100> - safety margin in %",
    "/sc move - move the box (/sc lock when done)",
    "/sc reset - forget what it has learned (asks first)",
    "/sc debug - say why a fight wasn't learned",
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
    elseif cmd == "move" or cmd == "unlock" or cmd == "lock" then
        -- /sc move toggles; unlock and lock (1.x) still work
        local lock = cmd == "lock" or (cmd == "move" and not s.locked)
        ns.SetLocked(lock)
        ns.Say(lock and "box locked." or "drag the box, then /sc lock.")
    elseif cmd == "reset" then
        StaticPopup_Show("SIPCHECK_RESET")
    elseif cmd == "probe" then
        ns.Say(ns.ClientLine()) -- also the second line of /sc status
    elseif cmd == "debug" then
        ns.db.debug = not ns.db.debug
        ns.Say("debug messages " .. (ns.db.debug and "on." or "off."))
    else
        for _, line in ipairs(HELP) do print("  " .. line) end
    end
end
