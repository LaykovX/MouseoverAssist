local ADDON, ns = ...
MouseoverAssist = ns

local floor = math.floor
local _, CLASS = UnitClass("player")
ns.CLASS = CLASS

--------------------------------------------------------------------------
-- Activation modes (where the addon works)
--------------------------------------------------------------------------
ns.MODES = {
    { key = "world",    text = "Outside instances" },
    { key = "bg",       text = "Battleground" },
    { key = "arena",    text = "Arena" },
    { key = "dungeon5", text = "5 man dungeon" },
    { key = "dungeon5h",text = "5 man dungeon (Heroic)" },
    { key = "raid10",   text = "10 man raid" },
    { key = "raid10h",  text = "10 man raid (Heroic)" },
    { key = "raid25",   text = "25 man raid" },
    { key = "raid25h",  text = "25 man raid (Heroic)" },
    { key = "raidold",  text = "Old raid (20 / 40 man)" },
}
ns.MODE_TEXT = {}
for _, m in ipairs(ns.MODES) do ns.MODE_TEXT[m.key] = m.text end


function ns:CurrentMode()
    local inInst, itype = IsInInstance()
    if not inInst then return "world" end
    if itype == "pvp" then return "bg" end
    if itype == "arena" then return "arena" end
    local _, _, diff, _, maxP = GetInstanceInfo()
    local d = GetInstanceDifficulty and GetInstanceDifficulty() or diff or 1
    if itype == "party" then
        return (d == 2) and "dungeon5h" or "dungeon5"
    end
    if itype == "raid" then
        maxP = tonumber(maxP) or 0
        if maxP > 25 or (maxP == 20) then return "raidold" end
        local heroic = (d == 3 or d == 4)
        if maxP > 10 then return heroic and "raid25h" or "raid25" end
        if maxP > 0 then return heroic and "raid10h" or "raid10" end
        -- unknown size: fall back to the difficulty index
        if d == 2 then return "raid25" elseif d == 3 then return "raid10h" elseif d == 4 then return "raid25h" end
        return "raid10"
    end
    return "world"
end

--------------------------------------------------------------------------
-- Database
--------------------------------------------------------------------------
local function Copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = Copy(x) end
    return t
end
ns.Copy = Copy

function ns:NewMacro(name)
    local m = {
        name = name or "New macro",
        key = nil,
        help = { spell = nil, fallback = "target" },       -- fallback: none / target / self / default
        harm = { spell = nil, fallback = "target" },       -- fallback: none / target
        mods = {},                                          -- { mod = "alt", spell = "Name", unit = "player" }
        modes = {},                                         -- [modeKey] = 0 / 1 / 2 (nil = 2)
        enabled = true,
    }
    return m
end

function ns:InitDB()
    MouseoverAssistDB = MouseoverAssistDB or {}
    local a = MouseoverAssistDB
    a.classProfiles = a.classProfiles or {}      -- [CLASS][profileName] = { macros = {...}, time = "..." }
    a.activation = a.activation or {}            -- [modeKey] = false to disable
    MouseoverAssistCharDB = MouseoverAssistCharDB or {}
    local c = MouseoverAssistCharDB
    c.macros = c.macros or {}
    self.acc, self.char = a, c
end

function ns:ModeAllowed(mode)
    return self.acc.activation[mode] ~= false
end

--------------------------------------------------------------------------
-- Spell helpers
--------------------------------------------------------------------------
-- accepts a spell link, an ID or a name; returns the spell name (nil if unknown)
function ns:ResolveSpell(text)
    if not text then return nil end
    text = tostring(text):gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return nil end
    local id = text:match("|Hspell:(%d+)")
    if not id and text:match("^%d+$") then id = text end
    if id then
        local name = GetSpellInfo(tonumber(id))
        return name
    end
    text = text:gsub("^%[", ""):gsub("%]$", "")
    local name = GetSpellInfo(text)
    return name or text   -- unknown names are kept (talents / rank-less names that GetSpellInfo may not return)
end

--------------------------------------------------------------------------
-- Macro text
--------------------------------------------------------------------------
local MODS = { "alt", "ctrl", "shift" }
ns.MODIFIERS = {
    { value = "alt", text = "Alt" }, { value = "ctrl", text = "Ctrl" }, { value = "shift", text = "Shift" },
    { value = "alt,mod:ctrl", text = "Alt + Ctrl" }, { value = "alt,mod:shift", text = "Alt + Shift" },
    { value = "ctrl,mod:shift", text = "Ctrl + Shift" }, { value = "alt,mod:ctrl,mod:shift", text = "Alt + Ctrl + Shift" },
}
ns.UNITS = {
    { value = "player", text = "Self" }, { value = "mouseover", text = "Mouseover" }, { value = "target", text = "Target" },
    { value = "focus", text = "Focus" }, { value = "targettarget", text = "Target's target" }, { value = "pet", text = "Pet" },
    { value = "default", text = "Current / default" },
}
ns.HELP_FALLBACK = {
    { value = "none", text = "None (mouseover only)" }, { value = "target", text = "Friendly target" },
    { value = "self", text = "Self" }, { value = "default", text = "Default (no condition)" },
}
ns.HARM_FALLBACK = { { value = "none", text = "None (mouseover only)" }, { value = "target", text = "Hostile target" } }

function ns:MacroText(m)
    local clauses = {}
    -- modifiers first (most specific)
    for _, e in ipairs(m.mods or {}) do
        local sp = self:ResolveSpell(e.spell)
        if sp and e.mod then
            local cond = "mod:" .. e.mod
            if e.unit == "mouseover" then
                cond = cond .. ",@mouseover,exists,nodead"
            elseif e.unit and e.unit ~= "default" then
                cond = cond .. ",@" .. e.unit
            end
            clauses[#clauses + 1] = "[" .. cond .. "]" .. sp
        end
    end
    local help = self:ResolveSpell(m.help and m.help.spell)
    local harm = self:ResolveSpell(m.harm and m.harm.spell)
    -- order matters: mouseover (friendly, then hostile) wins over the target, so a hostile mouseover
    -- gets the harm spell even when a friendly unit (or yourself) is targeted
    if help then clauses[#clauses + 1] = "[@mouseover,help,nodead]" .. help end
    if harm then clauses[#clauses + 1] = "[@mouseover,harm,nodead]" .. harm end
    -- then the target: friendly target -> help, hostile target -> harm
    if help and m.help.fallback == "target" then clauses[#clauses + 1] = "[@target,help,nodead]" .. help end
    if harm and m.harm.fallback == "target" then clauses[#clauses + 1] = "[@target,harm,nodead]" .. harm end
    if help and m.help.fallback == "self" then clauses[#clauses + 1] = "[@player]" .. help end
    if help and m.help.fallback == "default" then clauses[#clauses + 1] = help end
    if #clauses == 0 then return nil end
    local first = help or harm
    if not first then
        for _, e in ipairs(m.mods or {}) do first = first or self:ResolveSpell(e.spell) end
    end
    return "#showtooltip " .. (harm or help or first) .. "\n/cast " .. table.concat(clauses, "; ")
end

--------------------------------------------------------------------------
-- Secure buttons and bindings
--------------------------------------------------------------------------
local owner = CreateFrame("Frame", "MouseoverAssistOwner", UIParent)
local buttons = {}

local function GetButton(i)
    local b = buttons[i]
    if not b then
        b = CreateFrame("Button", "MouseoverAssistButton" .. i, UIParent, "SecureActionButtonTemplate")
        -- Key press instead of key release: the same trick SnowfallKeyPress uses (and SnowfallKeyPress
        -- also converts any CLICK override binding by itself when it is installed)
        b:RegisterForClicks("AnyDown")
        b:SetAttribute("type", "macro")
        buttons[i] = b
    end
    return b
end

ns.pending = false

function ns:Apply()
    if InCombatLockdown() then self.pending = true return end
    self.pending = false
    ClearOverrideBindings(owner)
    for _, b in ipairs(buttons) do b:SetAttribute("macrotext", nil) end
    if not self.char then return end
    local mode = self:CurrentMode()
    self.activeMode = mode
    if self.acc.disabled or not self:ModeAllowed(mode) then return end
    for i, m in ipairs(self.char.macros) do
        local b = GetButton(i)
        local text = self:MacroText(m)
        b:SetAttribute("macrotext", text or "")
        if m.enabled ~= false and m.key and text then
            SetOverrideBindingClick(owner, true, m.key, b:GetName(), "LeftButton")
        end
    end
end

function ns:Refresh() self:Apply() end

function ns:SetEnabled(on)
    self.acc.disabled = (not on) or nil
    self:Apply()
    if self.minimapBtn then self.minimapBtn:Paint() end
    if self.RefreshPill then self:RefreshPill() end
    self.Print(on and "|cff44ff44enabled|r" or "|cffff4444disabled|r")
end

-- which macro already uses this key (other than `except`)
function ns:KeyOwner(key, except)
    for i, m in ipairs(self.char.macros) do
        if m ~= except and m.key == key then return m end
    end
end

--------------------------------------------------------------------------
-- Profiles
--------------------------------------------------------------------------
function ns:SaveProfile(name)
    name = (name or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then return false, "Write a profile name." end
    local cp = self.acc.classProfiles
    cp[CLASS] = cp[CLASS] or {}
    cp[CLASS][name] = { macros = Copy(self.char.macros), time = date("%Y-%m-%d %H:%M") }
    return true
end

function ns:LoadProfile(class, name)
    local p = self.acc.classProfiles[class] and self.acc.classProfiles[class][name]
    if not p then return false end
    if class ~= CLASS then return false, "That profile belongs to another class." end
    self.char.macros = Copy(p.macros)
    self:Apply()
    return true
end

function ns:RenameProfile(class, old, new)
    new = (new or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local cp = self.acc.classProfiles[class]
    if not (cp and cp[old]) then return false, "Select a profile first." end
    if new == "" then return false, "Write the new name in the Profile name box." end
    if new == old then return false, "That is already its name." end
    if cp[new] then return false, "A profile with that name already exists for this class." end
    cp[new] = cp[old]
    cp[old] = nil
    return true, new
end

function ns:DeleteProfile(class, name)
    local cp = self.acc.classProfiles[class]
    if cp then
        cp[name] = nil
        if not next(cp) then self.acc.classProfiles[class] = nil end
    end
end

--------------------------------------------------------------------------
-- Events and slash command
--------------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("UPDATE_INSTANCE_INFO")
ev:RegisterEvent("PLAYER_DIFFICULTY_CHANGED")
ev:RegisterEvent("RAID_ROSTER_UPDATE")
ev:RegisterEvent("SPELLS_CHANGED")
ev:RegisterEvent("UPDATE_BINDINGS")

-- re-apply a moment after other addons (SnowfallKeyPress, LaykovUI) finished touching the bindings
local delay = CreateFrame("Frame")
delay:Hide()
delay:SetScript("OnUpdate", function(self, el)
    self.t = (self.t or 0) - el
    if self.t <= 0 then self:Hide(); ns:Apply() end
end)
local function ApplyLater() delay.t = 0.5; delay:Show() end

ev:SetScript("OnEvent", function(_, e)
    if e == "PLAYER_LOGIN" then
        ns:InitDB()
        ns:Apply()
        if ns.InitMinimap then ns:InitMinimap() end
        return
    end
    if not ns.acc then return end
    if e == "UPDATE_BINDINGS" then
        ApplyLater()
    elseif e == "PLAYER_REGEN_ENABLED" then
        ns:Apply()
    elseif e == "RAID_ROSTER_UPDATE" or e == "SPELLS_CHANGED" then
        if ns:CurrentMode() ~= ns.activeMode then ns:Apply() end
    else
        ns:Apply()
    end
end)

SLASH_MOUSEOVERASSIST1 = "/moa"
SLASH_MOUSEOVERASSIST2 = "/mouseoverassist"
SlashCmdList["MOUSEOVERASSIST"] = function(arg)
    if arg and arg:lower():find("debug") then
        ns.Print("combat=" .. tostring(InCombatLockdown()) .. " mode=" .. tostring(ns:CurrentMode()) ..
            " applied=" .. tostring(ns.activeMode) .. " pending=" .. tostring(ns.pending))
        for i, m in ipairs(ns.char.macros) do
            local b = buttons[i]
            ns.Print(i .. " " .. m.name .. " key=" .. tostring(m.key) .. " bound=" .. tostring(m.key and GetBindingAction(m.key)) ..
                " text=" .. tostring(b and b:GetAttribute("macrotext") and "yes" or "NO"))
        end
        return
    end
    if ns.ToggleUI then ns:ToggleUI() end
end

function ns.Print(msg) DEFAULT_CHAT_FRAME:AddMessage("|cffffd100Mouseover Assist:|r " .. tostring(msg)) end
