local ADDON, ns = ...

-- Visual style copied from LaykovUI: flat dark panel, gold double border, flat buttons, custom dropdown menu.
local WHITE = "Interface\\Buttons\\WHITE8X8"
local BACKDROP = { bgFile = WHITE, edgeFile = WHITE, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } }
local WINDOW = { bgFile = WHITE, edgeFile = WHITE, edgeSize = 2, insets = { left = 2, right = 2, top = 2, bottom = 2 } }
local EDGE = { edgeFile = WHITE, edgeSize = 1 }

local wid = 0
local function N() wid = wid + 1; return "MOAW" .. wid end
local function Size(f, w, h) f:SetWidth(w); f:SetHeight(h) end

local function Label(parent, text, font)
    local f = parent:CreateFontString(nil, "OVERLAY", font or "GameFontNormal")
    f:SetText(text or "")
    return f
end

local function FitText(fs, maxW)
    if not fs.baseSize then
        local font, size, flags = fs:GetFont()
        fs.baseFont, fs.baseSize, fs.baseFlags = font, size, flags
    end
    local size = fs.baseSize
    if not size then return end
    fs:SetFont(fs.baseFont, size, fs.baseFlags)
    while size > 7 and fs:GetStringWidth() > maxW do
        size = size - 0.5
        fs:SetFont(fs.baseFont, size, fs.baseFlags)
    end
end

local function FlatButton(parent, text, w, h, onClick)
    local b = CreateFrame("Button", N(), parent)
    Size(b, w, h)
    b:SetBackdrop(BACKDROP)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("CENTER")
    b.text:SetText(text or "")
    FitText(b.text, w - 12)
    function b.Paint(self, hover)
        if self.disabled then
            self:SetBackdropColor(0.09, 0.08, 0.07, 1); self:SetBackdropBorderColor(0.25, 0.22, 0.15, 1)
            self.text:SetTextColor(0.45, 0.45, 0.45)
        elseif self.active then
            self:SetBackdropColor(0.26, 0.2, 0.08, 1); self:SetBackdropBorderColor(1, 0.82, 0, 1)
            self.text:SetTextColor(1, 0.82, 0)
        elseif hover then
            self:SetBackdropColor(0.2, 0.17, 0.1, 1); self:SetBackdropBorderColor(0.8, 0.66, 0.2, 1)
            self.text:SetTextColor(1, 1, 1)
        else
            self:SetBackdropColor(0.12, 0.105, 0.085, 1); self:SetBackdropBorderColor(0.36, 0.31, 0.19, 1)
            self.text:SetTextColor(0.85, 0.85, 0.85)
        end
    end
    function b:SetLabel(t) self.text:SetText(t or ""); FitText(self.text, self:GetWidth() - 12) end
    function b:SetActive(v) self.active = v and true or nil; self:Paint(false) end
    function b:SetOff(v) self.disabled = v and true or nil; self:Paint(false) end
    b:SetScript("OnEnter", function(self) self:Paint(true) end)
    b:SetScript("OnLeave", function(self) self:Paint(false) end)
    b:SetScript("OnClick", function(self, ...)
        if self.disabled then return end
        if onClick then onClick(self, ...) end
    end)
    b:Paint(false)
    return b
end

local function Check(parent, text, onClick)
    local c = CreateFrame("CheckButton", N(), parent, "UICheckButtonTemplate")
    Size(c, 24, 24)
    c.label = _G[c:GetName() .. "Text"]
    c.label:SetText(text)
    c.label:SetTextColor(1, 1, 1)
    c:SetScript("OnClick", function(self) if onClick then onClick(self:GetChecked() and true or false, self) end end)
    return c
end

local function Edit(parent, w, maxLetters)
    local e = CreateFrame("EditBox", N(), parent, "InputBoxTemplate")
    Size(e, w, 20)
    e:SetAutoFocus(false)
    if maxLetters then e:SetMaxLetters(maxLetters) end
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    return e
end

local function Header(parent, text, w)
    local h = CreateFrame("Frame", nil, parent)
    Size(h, w or 430, 18)
    h.text = h:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    h.text:SetPoint("TOPLEFT", 2, 0)
    h.text:SetText(text or "")
    h.line = h:CreateTexture(nil, "ARTWORK")
    h.line:SetTexture(WHITE)
    h.line:SetVertexColor(0.5, 0.42, 0.24, 0.8)
    h.line:SetHeight(1)
    h.line:SetPoint("BOTTOMLEFT", 2, 0)
    h.line:SetPoint("BOTTOMRIGHT", -2, 0)
    return h
end

local function Window(name, w, h, title)
    local f = CreateFrame("Frame", name, UIParent)
    Size(f, w, h)
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:SetBackdrop(WINDOW)
    f:SetBackdropColor(0.05, 0.04, 0.032, 0.97)
    f:SetBackdropBorderColor(0.5, 0.42, 0.24, 1)
    local inner = CreateFrame("Frame", nil, f)
    inner:SetPoint("TOPLEFT", 5, -5)
    inner:SetPoint("BOTTOMRIGHT", -5, 5)
    inner:SetBackdrop(EDGE)
    inner:SetBackdropBorderColor(0.22, 0.18, 0.1, 1)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    f.title = Label(f, title, "GameFontNormalLarge")
    f.title:SetPoint("TOP", 0, -12)
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 3, 3)
    f:Hide()
    return f
end

--------------------------------------------------------------------------
-- Dropdown (custom menu, version independent)
--------------------------------------------------------------------------
local menu, catcher
local function OpenMenu(anchor, items, current, onPick)
    if not menu then
        catcher = CreateFrame("Frame", nil, UIParent)
        catcher:SetAllPoints(UIParent)
        catcher:SetFrameStrata("TOOLTIP")
        catcher:SetFrameLevel(1)
        catcher:EnableMouse(true)
        catcher:Hide()
        menu = CreateFrame("Frame", nil, UIParent)
        menu:SetFrameStrata("TOOLTIP")
        menu:SetFrameLevel(10)
        menu:SetBackdrop(BACKDROP)
        menu:SetBackdropColor(0.05, 0.04, 0.032, 0.98)
        menu:SetBackdropBorderColor(0.5, 0.42, 0.24, 1)
        menu:Hide()
        menu.buttons = {}
        catcher:SetScript("OnMouseDown", function() menu:Hide(); catcher:Hide() end)
    end
    local w = anchor:GetWidth()
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    for i, it in ipairs(items) do
        local b = menu.buttons[i]
        if not b then
            b = CreateFrame("Button", nil, menu)
            b:SetHeight(20)
            b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            b.text:SetPoint("LEFT", 6, 0)
            b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
            menu.buttons[i] = b
        end
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", menu, "TOPLEFT", 4, -4 - (i - 1) * 20)
        b:SetWidth(w - 8)
        b.text:SetText(it.text)
        if it.value == current then b.text:SetTextColor(1, 0.82, 0) else b.text:SetTextColor(1, 1, 1) end
        b:SetScript("OnClick", function() menu:Hide(); catcher:Hide(); onPick(it) end)
        b:Show()
    end
    for i = #items + 1, #menu.buttons do menu.buttons[i]:Hide() end
    Size(menu, w, #items * 20 + 8)
    menu:Show()
    catcher:Show()
end

local function Dropdown(parent, width, items)
    local b = CreateFrame("Button", N(), parent)
    Size(b, width, 22)
    b:SetBackdrop(BACKDROP)
    b:SetBackdropColor(0.08, 0.07, 0.06, 0.95)
    b:SetBackdropBorderColor(0.45, 0.38, 0.22, 1)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("LEFT", 6, 0)
    b.text:SetPoint("RIGHT", -18, 0)
    b.text:SetJustifyH("LEFT")
    local arrow = b:CreateTexture(nil, "OVERLAY")
    arrow:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
    Size(arrow, 16, 16)
    arrow:SetPoint("RIGHT", -2, 0)
    b.items = items
    b:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(1, 0.82, 0, 1) end)
    b:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(0.45, 0.38, 0.22, 1) end)
    b:SetScript("OnClick", function(self)
        OpenMenu(self, self.items, self.value, function(it)
            self:SetValue(it.value)
            if self.handler then self.handler(it.value) end
        end)
    end)
    function b:SetValue(v)
        self.value = v
        local t = self.items[1] and self.items[1].text or tostring(v)
        for _, it in ipairs(self.items) do if it.value == v then t = it.text end end
        self.text:SetText(t)
    end
    return b
end

--------------------------------------------------------------------------
-- Spell picker (list of the spells of the spellbook)
--------------------------------------------------------------------------
local picker
local function GatherSpells()
    local seen, list = {}, {}
    for tab = 1, (GetNumSpellTabs() or 0) do
        local _, _, off, num = GetSpellTabInfo(tab)
        for i = off + 1, off + num do
            local name = GetSpellName(i, "spell")
            if name and not seen[name] and not IsPassiveSpell(i, "spell") then
                seen[name] = true
                list[#list + 1] = name
            end
        end
    end
    table.sort(list)
    return list
end

local function ShowPicker(anchor, callback)
    if not picker then
        picker = CreateFrame("Frame", "MouseoverAssistPicker", UIParent)
        Size(picker, 270, 380)
        picker:SetFrameStrata("FULLSCREEN_DIALOG")
        picker:SetFrameLevel(50)
        picker:EnableMouse(true)
        picker:SetBackdrop(BACKDROP)
        picker:SetBackdropColor(0.05, 0.04, 0.032, 0.98)
        picker:SetBackdropBorderColor(0.5, 0.42, 0.24, 1)
        picker.title = Label(picker, "Spellbook", "GameFontNormal")
        picker.title:SetPoint("TOPLEFT", 10, -8)
        local close = CreateFrame("Button", nil, picker, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", 3, 3)
        picker.search = Edit(picker, 220, 40)
        picker.search:SetPoint("TOPLEFT", 16, -28)
        local sf = CreateFrame("ScrollFrame", "MouseoverAssistPickerScroll", picker, "UIPanelScrollFrameTemplate")
        sf:SetPoint("TOPLEFT", 10, -56)
        sf:SetPoint("BOTTOMRIGHT", -30, 10)
        local child = CreateFrame("Frame", nil, sf)
        Size(child, 230, 10)
        sf:SetScrollChild(child)
        picker.child, picker.rows = child, {}
        function picker:Fill()
            local filter = (self.search:GetText() or ""):lower()
            local n = 0
            for _, name in ipairs(self.spells) do
                if filter == "" or name:lower():find(filter, 1, true) then
                    n = n + 1
                    local r = self.rows[n]
                    if not r then
                        r = CreateFrame("Button", nil, self.child)
                        Size(r, 228, 22)
                        r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
                        r.icon = r:CreateTexture(nil, "ARTWORK")
                        Size(r.icon, 18, 18)
                        r.icon:SetPoint("LEFT", 2, 0)
                        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                        r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        r.text:SetPoint("LEFT", 26, 0)
                        r.text:SetPoint("RIGHT", -2, 0)
                        r.text:SetJustifyH("LEFT")
                        r:SetScript("OnClick", function(s)
                            local cb = picker.callback
                            picker:Hide()
                            if cb then cb(s.spell) end
                        end)
                        self.rows[n] = r
                    end
                    r:ClearAllPoints()
                    r:SetPoint("TOPLEFT", self.child, "TOPLEFT", 0, -(n - 1) * 22)
                    r.spell = name
                    r.text:SetText(name)
                    r.icon:SetTexture(GetSpellTexture(name))
                    r:Show()
                end
            end
            for i = n + 1, #self.rows do self.rows[i]:Hide() end
            self.child:SetHeight(math.max(n * 22, 10))
        end
        picker.search:SetScript("OnTextChanged", function() picker:Fill() end)
        picker.search:SetScript("OnEscapePressed", function(s) s:ClearFocus(); picker:Hide() end)
        tinsert(UISpecialFrames, "MouseoverAssistPicker")
    end
    picker.callback = callback
    picker.spells = GatherSpells()
    picker.search:SetText("")
    picker:ClearAllPoints()
    picker:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 8, 40)
    picker:Fill()
    picker:Show()
end

--------------------------------------------------------------------------
-- Spell slot: icon (drop a spell from the spellbook / click to pick) + box (name, ID or shift-clicked link)
--------------------------------------------------------------------------
local activeEB
do
    local orig = ChatEdit_InsertLink
    ChatEdit_InsertLink = function(text, ...)
        if activeEB and activeEB:HasFocus() and text then
            activeEB:SetText(text)
            if activeEB.Commit then activeEB:Commit() end
            activeEB:ClearFocus()
            return true
        end
        return orig(text, ...)
    end
end

local function SpellSlot(parent, ebWidth, onChange)
    local s = CreateFrame("Frame", nil, parent)
    Size(s, 30 + ebWidth, 26)
    local ib = CreateFrame("Button", N(), s)
    Size(ib, 26, 26)
    ib:SetPoint("LEFT", 0, 0)
    ib:SetBackdrop(BACKDROP)
    ib:SetBackdropColor(0, 0, 0, 1)
    ib:SetBackdropBorderColor(0.45, 0.38, 0.22, 1)
    ib.tex = ib:CreateTexture(nil, "ARTWORK")
    ib.tex:SetPoint("TOPLEFT", 1, -1)
    ib.tex:SetPoint("BOTTOMRIGHT", -1, 1)
    ib.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    ib:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    s.icon = ib
    local eb = Edit(s, ebWidth - 6, 60)
    eb:SetPoint("LEFT", ib, "RIGHT", 10, 0)
    s.eb = eb

    function s:SetSpell(name)
        self.spell = name
        eb:SetText(name or "")
        eb:SetCursorPosition(0)
        local known = name and GetSpellInfo(name)
        if not name then
            ib.tex:SetTexture("Interface\\PaperDoll\\UI-Backpack-EmptySlot")
            eb:SetTextColor(1, 1, 1)
        else
            ib.tex:SetTexture(GetSpellTexture(name) or "Interface\\Icons\\INV_Misc_QuestionMark")
            if known then eb:SetTextColor(1, 1, 1) else eb:SetTextColor(1, 0.35, 0.35) end
        end
    end
    local function Set(name)
        s:SetSpell(name)
        if onChange then onChange(name) end
    end
    function eb:Commit()
        Set(ns:ResolveSpell(self:GetText()))
    end
    eb:SetScript("OnEditFocusGained", function(self) activeEB = self; self:HighlightText() end)
    eb:SetScript("OnEditFocusLost", function(self)
        if activeEB == self then activeEB = nil end
        self:HighlightText(0, 0)
        self:Commit()
    end)
    local function FromCursor()
        local t, idx, bt = GetCursorInfo()
        if t == "spell" then
            local name = GetSpellName(idx, bt or "spell")
            ClearCursor()
            if name then Set(name) end
            return true
        end
    end
    ib:SetScript("OnReceiveDrag", FromCursor)
    ib:SetScript("OnClick", function(self, btn)
        if FromCursor() then return end
        if btn == "RightButton" then Set(nil) return end
        ShowPicker(s, function(name) Set(name) end)
    end)
    ib:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(1, 0.82, 0, 1)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Spell", 1, 0.82, 0)
        GameTooltip:AddLine("Click: pick from the spellbook list", 1, 1, 1)
        GameTooltip:AddLine("Drop a spell from the spellbook here", 1, 1, 1)
        GameTooltip:AddLine("Right click: clear", 1, 1, 1)
        GameTooltip:AddLine("Or type a name / spell ID, or shift-click the spellbook while the box is focused", 0.7, 0.7, 0.7, 1)
        GameTooltip:Show()
    end)
    ib:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(0.45, 0.38, 0.22, 1); GameTooltip:Hide() end)
    s:SetSpell(nil)
    return s
end

--------------------------------------------------------------------------
-- Simple confirm popup
--------------------------------------------------------------------------
StaticPopupDialogs["MOA_CONFIRM"] = {
    text = "%s", button1 = YES, button2 = NO, timeout = 0, whileDead = 1, hideOnEscape = 1,
    OnAccept = function() local f = ns.confirmFn; ns.confirmFn = nil; if f then f() end end,
}
local function Confirm(text, fn)
    ns.confirmFn = fn
    StaticPopup_Show("MOA_CONFIRM", text)
end

--------------------------------------------------------------------------
-- Share window (export / import text)
--------------------------------------------------------------------------
local share
local function ShowShare(mode, text, title)
    if not share then
        share = CreateFrame("Frame", "MouseoverAssistShare", UIParent)
        Size(share, 520, 320)
        share:SetPoint("CENTER")
        share:SetFrameStrata("FULLSCREEN_DIALOG")
        share:SetFrameLevel(100)
        share:SetBackdrop(BACKDROP)
        share:SetBackdropColor(0.06, 0.055, 0.05, 0.98)
        share:SetBackdropBorderColor(0.55, 0.45, 0.2, 1)
        share:EnableMouse(true)
        share.title = Label(share, "", "GameFontNormalLarge")
        share.title:SetPoint("TOP", 0, -12)
        local close = CreateFrame("Button", nil, share, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", 2, 2)
        local sf = CreateFrame("ScrollFrame", "MouseoverAssistShareScroll", share, "UIPanelScrollFrameTemplate")
        sf:SetPoint("TOPLEFT", 16, -40)
        sf:SetPoint("BOTTOMRIGHT", -36, 56)
        local eb = CreateFrame("EditBox", nil, sf)
        eb:SetMultiLine(true)
        eb:SetFontObject(ChatFontNormal)
        eb:SetWidth(460)
        eb:SetAutoFocus(false)
        eb:SetScript("OnEscapePressed", function(s) s:ClearFocus() end)
        sf:SetScrollChild(eb)
        share.eb = eb
        share.go = FlatButton(share, "Import", 140, 22, function()
            local n, err = ns:ImportProfiles(share.eb:GetText())
            if n then
                ns.Print("Profiles imported: " .. n .. ".")
                share:Hide()
                if ns.RefreshProfiles then ns:RefreshProfiles() end
            else
                ns.Print(err or "Invalid import string.")
            end
        end)
        share.go:SetPoint("BOTTOMLEFT", 16, 16)
        local c = FlatButton(share, "Close", 140, 22, function() share:Hide() end)
        c:SetPoint("BOTTOMRIGHT", -16, 16)
        eb:SetScript("OnTextChanged", function(self, user)
            if share.mode == "export" and user then
                self:SetText(share.text or "")
                self:HighlightText()
            end
        end)
        tinsert(UISpecialFrames, "MouseoverAssistShare")
    end
    share.mode = mode
    share.title:SetText(title)
    if mode == "export" then
        share.text = text or ""
        share.eb:SetText(share.text)
        share.go:Hide()
        share:Show()
        share.eb:SetFocus()
        share.eb:HighlightText()
    else
        share.text = ""
        share.eb:SetText("")
        share.go:Show()
        share:Show()
        share.eb:SetFocus()
    end
end

--------------------------------------------------------------------------
-- Helpers
--------------------------------------------------------------------------
local function ClassColored(class, text)
    local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if c then return string.format("|cff%02x%02x%02x%s|r", c.r * 255, c.g * 255, c.b * 255, text) end
    return text
end
local function ClassName(class)
    return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class]) or class
end
local function KeyText(key)
    if not key then return "Not bound" end
    return (key:gsub("BUTTON(%d+)", "Mouse%1"))
end

--------------------------------------------------------------------------
-- Main window
--------------------------------------------------------------------------
local f, pages, tabs
local ed = {}   -- editor widgets

local function Sel() return ns.selected end

local function Touch()
    ns:Apply()
    if ed.preview then
        local m = Sel()
        local text = m and ns:MacroText(m) or ""
        ed.preview.text = text or "(add at least one spell)"
        ed.preview:SetText(ed.preview.text)
        ed.preview:SetCursorPosition(0)
    end
    if ns.RefreshList then ns:RefreshList() end
end

local function BuildMacrosPage(pg)
    -- left: list
    local box = CreateFrame("Frame", nil, pg)
    box:SetPoint("TOPLEFT", 14, -6)
    Size(box, 200, 410)
    box:SetBackdrop(BACKDROP)
    box:SetBackdropColor(0.03, 0.03, 0.03, 0.9)
    box:SetBackdropBorderColor(0.4, 0.34, 0.2, 1)
    local sf = CreateFrame("ScrollFrame", "MouseoverAssistListScroll", box, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", 4, -4)
    sf:SetPoint("BOTTOMRIGHT", -26, 4)
    local child = CreateFrame("Frame", nil, sf)
    Size(child, 168, 10)
    sf:SetScrollChild(child)
    local rows = {}
    -- drag to reorder: a gold line shows where the macro will land
    local ind = child:CreateTexture(nil, "OVERLAY")
    ind:SetTexture(WHITE)
    ind:SetVertexColor(1, 0.82, 0, 1)
    ind:SetHeight(2)
    ind:SetWidth(168)
    ind:Hide()
    local driver = CreateFrame("Frame")
    driver:Hide()
    ns.dragDriver = driver
    driver:SetScript("OnUpdate", function()
        local list = ns.char.macros
        if not ns.dragMacro then driver:Hide() return end
        local _, cy = GetCursorPosition()
        cy = cy / child:GetEffectiveScale()
        local idx = math.floor((child:GetTop() - cy) / 36) + 1
        idx = math.max(1, math.min(#list, idx))
        ns.dragTarget = idx
        local from
        for k, x in ipairs(list) do if x == ns.dragMacro then from = k break end end
        local y = -(idx - 1) * 36
        if from and idx > from then y = y - 34 end   -- moving down: lands below that row
        ind:ClearAllPoints()
        ind:SetPoint("TOPLEFT", child, "TOPLEFT", 0, y + 1)
        ind:Show()
        -- scroll the list while the cursor is near its top or bottom edge
        local top, bottom = sf:GetTop(), sf:GetBottom()
        local range = sf:GetVerticalScrollRange()
        local cur = sf:GetVerticalScroll()
        if cy > top - 12 then sf:SetVerticalScroll(math.max(0, cur - 6))
        elseif cy < bottom + 12 then sf:SetVerticalScroll(math.min(range, cur + 6)) end
    end)
    function ns:StopDrag()
        local m, to = self.dragMacro, self.dragTarget
        self.dragMacro, self.dragTarget = nil, nil
        driver:Hide()
        ind:Hide()
        if m and to then
            local list = self.char.macros
            for k, x in ipairs(list) do
                if x == m then
                    if k ~= to then
                        table.remove(list, k)
                        table.insert(list, to, m)
                        self:Apply()
                    end
                    break
                end
            end
        end
        self:RefreshList()
    end

    function ns:RefreshList()
        local list = self.char.macros
        for i, m in ipairs(list) do
            local r = rows[i]
            if not r then
                r = CreateFrame("Button", nil, child)
                Size(r, 168, 34)
                r:SetBackdrop(BACKDROP)
                r.icon = r:CreateTexture(nil, "ARTWORK")
                Size(r.icon, 26, 26)
                r.icon:SetPoint("LEFT", 4, 0)
                r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                r.name:SetPoint("TOPLEFT", 36, -4)
                r.name:SetPoint("RIGHT", -4, 0)
                r.name:SetJustifyH("LEFT")
                r.key = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
                r.key:SetPoint("BOTTOMLEFT", 36, 4)
                r:RegisterForDrag("LeftButton")
                r:SetScript("OnDragStart", function(btn)
                    ns.dragMacro = btn.macro
                    ns.dragTarget = nil
                    btn:SetAlpha(0.45)
                    ns.dragDriver:Show()
                end)
                r:SetScript("OnDragStop", function() ns:StopDrag() end)
                r:SetScript("OnClick", function(s) ns:Select(s.macro) end)
                r:SetScript("OnEnter", function(s) if ns.selected ~= s.macro then s:SetBackdropBorderColor(0.8, 0.66, 0.2, 1) end end)
                r:SetScript("OnLeave", function(s) ns:RefreshList() end)
                rows[i] = r
            end
            r.macro = m
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -(i - 1) * 36)
            r.name:SetText(m.name)
            r.key:SetText(KeyText(m.key))
            local sp = (m.help and m.help.spell) or (m.harm and m.harm.spell)
            r.icon:SetTexture((sp and GetSpellTexture(sp)) or "Interface\\Icons\\INV_Misc_QuestionMark")
            r:SetAlpha(ns.dragMacro == m and 0.45 or 1)
            if m.enabled == false then r.name:SetTextColor(0.5, 0.5, 0.5) else r.name:SetTextColor(1, 1, 1) end
            if ns.selected == m then
                r:SetBackdropColor(0.26, 0.2, 0.08, 1); r:SetBackdropBorderColor(1, 0.82, 0, 1)
            else
                r:SetBackdropColor(0.1, 0.09, 0.08, 1); r:SetBackdropBorderColor(0.3, 0.26, 0.16, 1)
            end
            r:Show()
        end
        for i = #list + 1, #rows do rows[i]:Hide() end
        child:SetHeight(math.max(#list * 36, 10))
    end

    local bNew = FlatButton(pg, "New", 62, 22, function()
        if #ns.char.macros >= 60 then ns.Print("Maximum of 60 macros.") return end
        local m = ns:NewMacro("Macro " .. (#ns.char.macros + 1))
        table.insert(ns.char.macros, m)
        ns:Select(m)
        ns:Apply()
    end)
    bNew:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -8)
    local bDup = FlatButton(pg, "Duplicate", 62, 22, function()
        local m = ns.selected
        if not m then return end
        if #ns.char.macros >= 60 then ns.Print("Maximum of 60 macros.") return end
        local c = ns.Copy(m)
        c.name = (m.name or "Macro") .. " (copy)"
        c.key = nil   -- a key can only belong to one macro
        for i, x in ipairs(ns.char.macros) do
            if x == m then table.insert(ns.char.macros, i + 1, c) break end
        end
        ns:Select(c)
        ns:Apply()
    end)
    bDup:SetPoint("LEFT", bNew, "RIGHT", 7, 0)
    local bDel = FlatButton(pg, "Delete", 62, 22, function()
        local m = ns.selected
        if not m then return end
        Confirm("Delete the macro \"" .. m.name .. "\"?", function()
            for i, x in ipairs(ns.char.macros) do if x == m then table.remove(ns.char.macros, i) break end end
            ns:Select(ns.char.macros[1])
            ns:Apply()
        end)
    end)
    bDel:SetPoint("LEFT", bDup, "RIGHT", 7, 0)

    -- right: editor
    local esf = CreateFrame("ScrollFrame", "MouseoverAssistEditScroll", pg, "UIPanelScrollFrameTemplate")
    esf:SetPoint("TOPLEFT", 228, -6)
    esf:SetPoint("BOTTOMRIGHT", -30, 8)
    local c = CreateFrame("Frame", nil, esf)
    Size(c, 424, 800)
    esf:SetScrollChild(c)
    ed.content = c

    -- name + enabled
    local sName = CreateFrame("Frame", nil, c)
    Size(sName, 430, 48)
    local l = Label(sName, "Name", "GameFontNormalSmall"); l:SetPoint("TOPLEFT", 2, 0)
    ed.name = Edit(sName, 230, 40)
    ed.name:SetPoint("TOPLEFT", 8, -16)
    ed.name:SetScript("OnTextChanged", function(self, user)
        if user and Sel() then Sel().name = self:GetText(); ns:RefreshList() end
    end)
    ed.enabled = Check(sName, "Enabled", function(v) if Sel() then Sel().enabled = v; Touch() end end)
    ed.enabled:SetPoint("TOPLEFT", 270, -14)

    -- help
    local sHelp = CreateFrame("Frame", nil, c)
    Size(sHelp, 430, 78)
    local h = Header(sHelp, "Help  (friendly mouseover)"); h:SetPoint("TOPLEFT", 0, 0)
    -- the macro takes the name of its spell, unless the player gave it a name of their own
    local function AutoName(m, old, new)
        if not new then return end
        local n = m.name or ""
        if n == "" or n == old or n == "New macro" or n:match("^Macro %d+$") then
            m.name = new
            ed.name:SetText(new)
            ed.name:SetCursorPosition(0)
        end
    end
    ed.helpSlot = SpellSlot(sHelp, 220, function(name)
        local m = Sel()
        if m then AutoName(m, m.help.spell, name); m.help.spell = name; Touch() end
    end)
    ed.helpSlot:SetPoint("TOPLEFT", 4, -24)
    local l2 = Label(sHelp, "If no friendly mouseover:", "GameFontHighlightSmall"); l2:SetPoint("TOPLEFT", 4, -56)
    ed.helpFb = Dropdown(sHelp, 190, ns.HELP_FALLBACK)
    ed.helpFb:SetPoint("LEFT", l2, "RIGHT", 8, 0)
    ed.helpFb.handler = function(v) if Sel() then Sel().help.fallback = v; Touch() end end

    -- harm
    local sHarm = CreateFrame("Frame", nil, c)
    Size(sHarm, 430, 78)
    local h2 = Header(sHarm, "Harm  (hostile mouseover)"); h2:SetPoint("TOPLEFT", 0, 0)
    ed.harmSlot = SpellSlot(sHarm, 220, function(name)
        local m = Sel()
        if m then
            if not m.help.spell then AutoName(m, m.harm.spell, name) end
            m.harm.spell = name
            Touch()
        end
    end)
    ed.harmSlot:SetPoint("TOPLEFT", 4, -24)
    local l3 = Label(sHarm, "If no hostile mouseover:", "GameFontHighlightSmall"); l3:SetPoint("TOPLEFT", 4, -56)
    ed.harmFb = Dropdown(sHarm, 190, ns.HARM_FALLBACK)
    ed.harmFb:SetPoint("LEFT", l3, "RIGHT", 8, 0)
    ed.harmFb.handler = function(v) if Sel() then Sel().harm.fallback = v; Touch() end end

    -- modifiers
    local sMods = CreateFrame("Frame", nil, c)
    Size(sMods, 430, 60)
    local h3 = Header(sMods, "Modifier  (Alt / Ctrl / Shift)"); h3:SetPoint("TOPLEFT", 0, 0)
    ed.modRows = {}
    for i = 1, 12 do
        local r = CreateFrame("Frame", nil, sMods)
        Size(r, 430, 28)
        r:SetPoint("TOPLEFT", 0, -22 - (i - 1) * 30)
        r.mod = Dropdown(r, 86, ns.MODIFIERS)
        r.mod:SetPoint("LEFT", 4, 0)
        r.mod.handler = function(v) local e = Sel() and Sel().mods[i]; if e then e.mod = v; Touch() end end
        r.slot = SpellSlot(r, 118, function(name)
            local m = Sel(); local e = m and m.mods[i]
            if e then e.spell = name; Touch() end
        end)
        r.slot:SetPoint("LEFT", r.mod, "RIGHT", 6, 0)
        r.unit = Dropdown(r, 100, ns.UNITS)
        r.unit:SetPoint("LEFT", r.slot, "RIGHT", 6, 0)
        r.unit.handler = function(v) local e = Sel() and Sel().mods[i]; if e then e.unit = v; Touch() end end
        r.del = FlatButton(r, "x", 20, 22, function()
            local m = Sel()
            if m then table.remove(m.mods, i); ns:RefreshEditor(); Touch() end
        end)
        r.del:SetPoint("LEFT", r.unit, "RIGHT", 4, 0)
        ed.modRows[i] = r
    end
    ed.addMod = FlatButton(sMods, "Add modifier", 120, 22, function()
        local m = Sel()
        if m and #m.mods < 12 then
            table.insert(m.mods, { mod = "alt", unit = "player" })
            ns:RefreshEditor()
        end
    end)

    -- keybind
    local sKey = CreateFrame("Frame", nil, c)
    Size(sKey, 430, 52)
    local h4 = Header(sKey, "Keybind  (separate from the game's bindings)"); h4:SetPoint("TOPLEFT", 0, 0)
    local listening
    local function Stop()
        listening = nil
        ed.keyBtn:EnableKeyboard(false)
        ed.keyBtn:SetActive(false)
        local m = Sel()
        ed.keyBtn:SetLabel(m and KeyText(m.key) or "Not bound")
    end
    local function Bind(key)
        local m = Sel()
        if not m then Stop() return end
        local prefix = ""
        if IsAltKeyDown() then prefix = prefix .. "ALT-" end
        if IsControlKeyDown() then prefix = prefix .. "CTRL-" end
        if IsShiftKeyDown() then prefix = prefix .. "SHIFT-" end
        key = prefix .. key
        local other = ns:KeyOwner(key, m)
        if other then other.key = nil; ns.Print(key .. " was used by \"" .. other.name .. "\": removed from it.") end
        m.key = key
        Stop()
        Touch()
    end
    ed.keyBtn = FlatButton(sKey, "Not bound", 210, 22, function(self, btn)
        if GetTime() - (self.justBound or 0) < 0.3 then return end
        if listening then Stop() return end
        -- a text box with focus would keep eating the keys
        if ed.name then ed.name:ClearFocus() end
        if activeEB then activeEB:ClearFocus() end
        listening = true
        self:SetActive(true)
        self:SetLabel("Press a key...  (Esc cancels)")
        self:EnableKeyboard(true)
    end)
    ed.keyBtn:RegisterForClicks("LeftButtonUp")
    ed.keyBtn:SetPoint("TOPLEFT", 4, -24)
    ed.keyBtn:SetScript("OnKeyDown", function(self, key)
        if not listening then return end
        if key == "ESCAPE" then Stop() return end
        if key == "UNKNOWN" or key == "LSHIFT" or key == "RSHIFT" or key == "LCTRL" or key == "RCTRL" or key == "LALT" or key == "RALT" then return end
        self.justBound = GetTime()
        Bind(key)
    end)
    ed.keyBtn:SetScript("OnMouseDown", function(self, btn)
        if not listening or btn == "LeftButton" then return end
        local k
        if btn == "RightButton" then k = "BUTTON2" elseif btn == "MiddleButton" then k = "BUTTON3"
        else k = btn:gsub("^Button(%d+)$", "BUTTON%1") end
        self.justBound = GetTime()
        Bind(k)
    end)
    ed.keyBtn:SetScript("OnHide", function() if listening then Stop() end end)
    ed.keyStop = Stop
    local clear = FlatButton(sKey, "Clear key", 90, 22, function()
        local m = Sel()
        if m then m.key = nil; Stop(); Touch() end
    end)
    clear:SetPoint("LEFT", ed.keyBtn, "RIGHT", 8, 0)

    -- preview
    local sPrev = CreateFrame("Frame", nil, c)
    Size(sPrev, 430, 120)
    local h6 = Header(sPrev, "Generated macro text"); h6:SetPoint("TOPLEFT", 0, 0)
    local pe = CreateFrame("EditBox", N(), sPrev)
    pe:SetMultiLine(true)
    pe:SetFontObject(ChatFontNormal)
    Size(pe, 420, 90)
    pe:SetPoint("TOPLEFT", 4, -24)
    pe:SetAutoFocus(false)
    pe:SetScript("OnEscapePressed", function(s) s:ClearFocus() end)
    pe:SetScript("OnTextChanged", function(self, user) if user then self:SetText(self.text or "") end end)
    pe:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    ed.preview = pe

    ed.sections = { sName, sHelp, sHarm, sMods, sKey, sPrev }
    ed.sMods = sMods

    function ns:LayoutEditor()
        local nm = Sel() and #Sel().mods or 0
        for i, r in ipairs(ed.modRows) do if i <= nm then r:Show() else r:Hide() end end
        ed.addMod:ClearAllPoints()
        ed.addMod:SetPoint("TOPLEFT", sMods, "TOPLEFT", 4, -22 - nm * 30 - 2)
        if nm >= 12 then ed.addMod:SetOff(true) else ed.addMod:SetOff(false) end
        sMods:SetHeight(22 + nm * 30 + 30)
        local y = 0
        for _, s in ipairs(ed.sections) do
            s:ClearAllPoints()
            s:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -y)
            y = y + s:GetHeight() + 8
        end
        c:SetHeight(y)
    end

    function ns:RefreshEditor()
        local m = Sel()
        if ed.keyStop then ed.keyStop() end
        for _, s in ipairs(ed.sections) do if m then s:Show() else s:Hide() end end
        if not m then return end
        ed.name:SetText(m.name or "")
        ed.name:SetCursorPosition(0)
        ed.enabled:SetChecked(m.enabled ~= false)
        ed.helpSlot:SetSpell(m.help.spell)
        ed.helpFb:SetValue(m.help.fallback)
        ed.harmSlot:SetSpell(m.harm.spell)
        ed.harmFb:SetValue(m.harm.fallback)
        for i, e in ipairs(m.mods) do
            local r = ed.modRows[i]
            if r then
                r.mod:SetValue(e.mod or "alt")
                r.slot:SetSpell(e.spell)
                r.unit:SetValue(e.unit or "player")
            end
        end
        ed.keyBtn:SetLabel(KeyText(m.key))
        self:LayoutEditor()
        ed.preview.text = ns:MacroText(m) or "(add at least one spell)"
        ed.preview:SetText(ed.preview.text)
        ed.preview:SetCursorPosition(0)
    end

    function ns:Select(m)
        self.selected = m
        self:RefreshList()
        self:RefreshEditor()
        esf:SetVerticalScroll(0)
    end
end

local function BuildActivationPage(pg)
    local t = Label(pg, "Where should Mouseover Assist be active?", "GameFontNormalLarge")
    t:SetPoint("TOPLEFT", 20, -14)
    local d = Label(pg, "Unchecked zones: none of your macros are bound there (the game's own keys work normally).", "GameFontHighlightSmall")
    d:SetPoint("TOPLEFT", 20, -40)
    d:SetWidth(600); d:SetJustifyH("LEFT")
    ns.actChecks = {}
    for i, md in ipairs(ns.MODES) do
        local ck = Check(pg, md.text, function(v)
            if v then ns.acc.activation[md.key] = nil else ns.acc.activation[md.key] = false end
            ns:Apply()
            ns:RefreshActivation()
        end)
        ck:SetPoint("TOPLEFT", 20, -68 - (i - 1) * 28)
        ns.actChecks[md.key] = ck
    end
    ns.curZone = Label(pg, "", "GameFontHighlight")
    ns.curZone:SetPoint("TOPLEFT", 20, -68 - #ns.MODES * 28 - 14)
    local allOn = FlatButton(pg, "Enable all", 110, 22, function()
        for _, md in ipairs(ns.MODES) do ns.acc.activation[md.key] = nil end
        ns:Apply(); ns:RefreshActivation()
    end)
    allOn:SetPoint("TOPLEFT", 300, -68)
    function ns:RefreshActivation()
        for _, md in ipairs(ns.MODES) do
            ns.actChecks[md.key]:SetChecked(ns:ModeAllowed(md.key))
        end
        local cur = ns:CurrentMode()
        ns.curZone:SetText("Current zone: |cffffd100" .. ns.MODE_TEXT[cur] .. "|r  -  " ..
            (ns:ModeAllowed(cur) and "|cff44ff44active|r" or "|cffff4444inactive|r"))
    end
end

local function BuildProfilesPage(pg)
    local t = Label(pg, "Class Profile", "GameFontNormalLarge")
    t:SetPoint("TOPLEFT", 20, -14)
    local d = Label(pg, "Saved on the account: every character of that class can load them. Export / import to share with other accounts.", "GameFontHighlightSmall")
    d:SetPoint("TOPLEFT", 20, -40)
    d:SetWidth(620); d:SetJustifyH("LEFT")

    local box = CreateFrame("Frame", nil, pg)
    box:SetPoint("TOPLEFT", 20, -64)
    Size(box, 360, 330)
    box:SetBackdrop(BACKDROP)
    box:SetBackdropColor(0.03, 0.03, 0.03, 0.9)
    box:SetBackdropBorderColor(0.4, 0.34, 0.2, 1)
    local sf = CreateFrame("ScrollFrame", "MouseoverAssistProfileScroll", box, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", 4, -4)
    sf:SetPoint("BOTTOMRIGHT", -26, 4)
    local child = CreateFrame("Frame", nil, sf)
    Size(child, 326, 10)
    sf:SetScrollChild(child)
    local rows = {}
    ns.profSel = nil
    function ns:RefreshProfiles()
        local list = {}
        for class, profiles in pairs(self.acc.classProfiles) do
            for name, p in pairs(profiles) do
                list[#list + 1] = { class = class, name = name, p = p }
            end
        end
        table.sort(list, function(a, b)
            if a.class ~= b.class then
                if a.class == ns.CLASS then return true elseif b.class == ns.CLASS then return false end
                return a.class < b.class
            end
            return a.name < b.name
        end)
        local selValid
        for i, e in ipairs(list) do
            local r = rows[i]
            if not r then
                r = CreateFrame("Button", nil, child)
                Size(r, 326, 32)
                r:SetBackdrop(BACKDROP)
                r.icon = r:CreateTexture(nil, "ARTWORK")
                Size(r.icon, 26, 26)
                r.icon:SetPoint("LEFT", 4, 0)
                r.icon:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
                r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                r.name:SetPoint("TOPLEFT", 36, -4)
                r.info = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
                r.info:SetPoint("BOTTOMLEFT", 36, 3)
                r:SetScript("OnClick", function(s)
                    ns.profSel = { class = s.e.class, name = s.e.name }
                    ns.profName:SetText(s.e.name)
                    ns:RefreshProfiles()
                end)
                rows[i] = r
            end
            r.e = e
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -(i - 1) * 34)
            local tc = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[e.class]
            if tc then r.icon:SetTexCoord(tc[1], tc[2], tc[3], tc[4]) else r.icon:SetTexCoord(0, 1, 0, 1) end
            r.name:SetText(e.name)
            r.info:SetText((#e.p.macros) .. " macros   " .. (e.p.time or ""))
            local sel = ns.profSel and ns.profSel.class == e.class and ns.profSel.name == e.name
            if sel then selValid = true; r:SetBackdropColor(0.26, 0.2, 0.08, 1); r:SetBackdropBorderColor(1, 0.82, 0, 1)
            else r:SetBackdropColor(0.1, 0.09, 0.08, 1); r:SetBackdropBorderColor(0.3, 0.26, 0.16, 1) end
            r:Show()
        end
        for i = #list + 1, #rows do rows[i]:Hide() end
        child:SetHeight(math.max(#list * 34, 10))
        if not selValid then ns.profSel = nil end
    end

    local l = Label(pg, "Profile name", "GameFontNormalSmall")
    l:SetPoint("TOPLEFT", 400, -68)
    ns.profName = Edit(pg, 220, 30)
    ns.profName:SetPoint("TOPLEFT", 406, -86)
    local y = -122
    local function Btn(text, fn)
        local b = FlatButton(pg, text, 226, 24, fn)
        b:SetPoint("TOPLEFT", 400, y)
        y = y - 30
        return b
    end
    Btn("Save current macros as profile", function()
        local ok, err = ns:SaveProfile(ns.profName:GetText())
        if not ok then ns.Print(err) return end
        ns.profSel = { class = ns.CLASS, name = ns.profName:GetText() }
        ns:RefreshProfiles()
        ns.Print("Profile saved.")
    end)
    Btn("Load selected (replaces macros)", function()
        local s = ns.profSel
        if not s then ns.Print("Select a profile first.") return end
        if s.class ~= ns.CLASS then ns.Print("That profile belongs to another class.") return end
        Confirm("Replace the macros of this character with the profile \"" .. s.name .. "\"?", function()
            ns:LoadProfile(s.class, s.name)
            ns:Select(ns.char.macros[1])
            ns.Print("Profile loaded.")
        end)
    end)
    Btn("Rename selected (new name above)", function()
        local sel = ns.profSel
        if not sel then ns.Print("Select a profile first.") return end
        local ok, res = ns:RenameProfile(sel.class, sel.name, ns.profName:GetText())
        if not ok then ns.Print(res) return end
        ns.profSel = { class = sel.class, name = res }
        ns.profName:SetText(res)
        ns:RefreshProfiles()
    end)
    Btn("Delete selected", function()
        local s = ns.profSel
        if not s then ns.Print("Select a profile first.") return end
        Confirm("Delete the profile \"" .. s.name .. "\"?", function()
            ns:DeleteProfile(s.class, s.name)
            ns.profSel = nil
            ns:RefreshProfiles()
        end)
    end)
    y = y - 10
    Btn("Export selected", function()
        local s = ns.profSel
        if not s then ns.Print("Select a profile first.") return end
        ShowShare("export", ns:ExportProfiles(s.class, s.name), "Export profile: " .. s.name)
    end)
    Btn("Export all profiles", function()
        ShowShare("export", ns:ExportProfiles(), "Export all class profiles")
    end)
    Btn("Import", function() ShowShare("import", nil, "Import class profiles") end)
end

local function SwitchTab(i)
    for k, p in ipairs(pages) do
        if k == i then p:Show() else p:Hide() end
        tabs[k]:SetActive(k == i)
    end
    if i == 2 then ns:RefreshActivation() elseif i == 3 then ns:RefreshProfiles() end
end

local function Build()
    f = Window("MouseoverAssistFrame", 700, 540, "Mouseover Assist")
    f:SetPoint("CENTER")
    tinsert(UISpecialFrames, "MouseoverAssistFrame")
    pages, tabs = {}, {}
    local names = { "Macros", "Activation", "Class Profile" }
    for i, n in ipairs(names) do
        local pg = CreateFrame("Frame", nil, f)
        pg:SetPoint("TOPLEFT", 8, -64)
        pg:SetPoint("BOTTOMRIGHT", -8, 8)
        pages[i] = pg
        local tb = FlatButton(f, n, 130, 24, function() SwitchTab(i) end)
        tb:SetPoint("TOPLEFT", 16 + (i - 1) * 136, -36)
        tabs[i] = tb
    end
    -- ON / OFF pill (top left)
    local pill = CreateFrame("Button", nil, f)
    Size(pill, 58, 22)
    pill:SetPoint("TOPLEFT", 16, -10)
    pill:SetBackdrop(BACKDROP)
    pill.text = pill:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pill.knob = pill:CreateTexture(nil, "OVERLAY")
    pill.knob:SetTexture(WHITE)
    pill.knob:SetVertexColor(1, 1, 1, 1)
    Size(pill.knob, 16, 16)
    pill:SetScript("OnClick", function() ns:SetEnabled(ns.acc.disabled and true or false) end)
    pill:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("Mouseover Assist", 1, 0.82, 0)
        GameTooltip:AddLine("Click to turn all macro bindings on / off", 1, 1, 1)
        GameTooltip:Show()
    end)
    pill:SetScript("OnLeave", function() GameTooltip:Hide() end)
    function ns:RefreshPill()
        if ns.minimapBtn then ns.minimapBtn:Paint() end
        pill.knob:ClearAllPoints()
        pill.text:ClearAllPoints()
        if ns.acc.disabled then
            pill:SetBackdropColor(0.5, 0.08, 0.08, 1); pill:SetBackdropBorderColor(0.85, 0.2, 0.2, 1)
            pill.knob:SetPoint("LEFT", 3, 0)
            pill.text:SetPoint("RIGHT", -8, 0)
            pill.text:SetText("OFF")
        else
            pill:SetBackdropColor(0.08, 0.45, 0.12, 1); pill:SetBackdropBorderColor(0.25, 0.85, 0.3, 1)
            pill.knob:SetPoint("RIGHT", -3, 0)
            pill.text:SetPoint("LEFT", 8, 0)
            pill.text:SetText("ON")
        end
    end
    ns:RefreshPill()
    BuildMacrosPage(pages[1])
    BuildActivationPage(pages[2])
    BuildProfilesPage(pages[3])
    f:SetScript("OnShow", function()
        ns:RefreshList()
        ns:RefreshEditor()
    end)
end

function ns:ToggleUI()
    if not self.acc then return end
    if not f then
        Build()
        self.selected = self.char.macros[1]
    end
    if f:IsShown() then
        f:Hide()
    else
        f:Show()
        SwitchTab(1)
        self:Select(self.selected)
    end
end

--------------------------------------------------------------------------
-- Minimap button
--------------------------------------------------------------------------
function ns:InitMinimap()
    if self.minimapBtn then return end
    local db = self.acc
    db.minimap = db.minimap or { angle = 200 }
    local b = CreateFrame("Button", "MouseoverAssistMinimapButton", Minimap)
    Size(b, 31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local icon = b:CreateTexture(nil, "BACKGROUND")
    Size(icon, 20, 20)
    icon:SetPoint("CENTER", 0, 1)
    icon:SetTexture("Interface\\Icons\\Spell_Holy_Renew")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local border = b:CreateTexture(nil, "OVERLAY")
    Size(border, 53, 53)
    border:SetPoint("TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    b.icon = icon
    local function Place()
        local a = math.rad(db.minimap.angle or 200)
        b:ClearAllPoints()
        b:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * 80, math.sin(a) * 80)
    end
    function b:Paint() icon:SetDesaturated(ns.acc.disabled and true or false) end
    b:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local sc = Minimap:GetEffectiveScale()
            db.minimap.angle = math.deg(math.atan2(cy / sc - my, cx / sc - mx))
            Place()
        end)
    end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    b:SetScript("OnClick", function(self, btn)
        if btn == "RightButton" then ns:SetEnabled(ns.acc.disabled and true or false) else ns:ToggleUI() end
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("Mouseover Assist", 1, 0.82, 0)
        GameTooltip:AddLine("Left click: open", 1, 1, 1)
        GameTooltip:AddLine("Right click: turn " .. (ns.acc.disabled and "|cff44ff44on|r" or "|cffff4444off|r"), 1, 1, 1)
        GameTooltip:AddLine("Drag: move", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    Place()
    self.minimapBtn = b
    b:Paint()
end
