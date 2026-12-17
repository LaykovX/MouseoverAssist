local ADDON, ns = ...
local floor = math.floor

-- Safe own serializer (no loadstring on user input)
local function ser(v, out)
    local tv = type(v)
    if tv == "string" then
        out[#out + 1] = "s" .. #v .. ":" .. v
    elseif tv == "number" then
        out[#out + 1] = "n" .. string.format("%.10g", v) .. ";"
    elseif tv == "boolean" then
        out[#out + 1] = v and "T" or "F"
    elseif tv == "table" then
        out[#out + 1] = "{"
        for k, val in pairs(v) do
            if type(k) ~= "table" and type(val) ~= "function" and type(val) ~= "userdata" then
                ser(k, out)
                ser(val, out)
            end
        end
        out[#out + 1] = "}"
    end
end

local function parse(s, i, depth)
    if depth > 12 then error("depth") end
    local c = s:sub(i, i)
    if c == "s" then
        local colon = s:find(":", i, true)
        local len = colon and tonumber(s:sub(i + 1, colon - 1))
        if not len or len < 0 or len > 20000 then error("str") end
        if colon + len > #s then error("str") end
        return s:sub(colon + 1, colon + len), colon + len + 1
    elseif c == "n" then
        local e = s:find(";", i, true)
        local v = e and tonumber(s:sub(i + 1, e - 1))
        if not v then error("num") end
        return v, e + 1
    elseif c == "T" then return true, i + 1
    elseif c == "F" then return false, i + 1
    elseif c == "{" then
        local t = {}
        i = i + 1
        while s:sub(i, i) ~= "}" do
            if i > #s then error("eof") end
            local k, v
            k, i = parse(s, i, depth + 1)
            if type(k) == "table" then error("key") end
            v, i = parse(s, i, depth + 1)
            t[k] = v
        end
        return t, i + 1
    end
    error("token")
end

local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64R = {}
for i = 1, 64 do B64R[B64:sub(i, i)] = i - 1 end

local function enc(data)
    local out = {}
    for i = 1, #data, 3 do
        local a, b, c = data:byte(i, i + 2)
        local n = a * 65536 + (b or 0) * 256 + (c or 0)
        local i1, i2, i3, i4 = floor(n / 262144), floor(n / 4096) % 64, floor(n / 64) % 64, n % 64
        out[#out + 1] = B64:sub(i1 + 1, i1 + 1) .. B64:sub(i2 + 1, i2 + 1) ..
            (b and B64:sub(i3 + 1, i3 + 1) or "=") .. (c and B64:sub(i4 + 1, i4 + 1) or "=")
    end
    return table.concat(out)
end

local function dec(s)
    s = s:gsub("[^%w%+/=]", "")
    local out = {}
    for i = 1, #s, 4 do
        local c1, c2, c3, c4 = s:sub(i, i), s:sub(i + 1, i + 1), s:sub(i + 2, i + 2), s:sub(i + 3, i + 3)
        local v1, v2 = B64R[c1], B64R[c2]
        if not v1 or not v2 then return nil end
        local v3, v4 = B64R[c3] or 0, B64R[c4] or 0
        local n = v1 * 262144 + v2 * 4096 + v3 * 64 + v4
        out[#out + 1] = string.char(floor(n / 65536))
        if c3 ~= "=" and c3 ~= "" then out[#out + 1] = string.char(floor(n / 256) % 256) end
        if c4 ~= "=" and c4 ~= "" then out[#out + 1] = string.char(n % 256) end
    end
    return table.concat(out)
end

local PREFIX = "MOA1:"
local CLASSES = { WARRIOR = 1, PALADIN = 1, HUNTER = 1, ROGUE = 1, PRIEST = 1, DEATHKNIGHT = 1, SHAMAN = 1, MAGE = 1, WARLOCK = 1, DRUID = 1 }
local VALID_MOD = { alt = 1, ctrl = 1, shift = 1, ["alt,mod:ctrl"] = 1, ["alt,mod:shift"] = 1, ["ctrl,mod:shift"] = 1, ["alt,mod:ctrl,mod:shift"] = 1 }
local VALID_UNIT = { player = 1, mouseover = 1, target = 1, focus = 1, targettarget = 1, pet = 1, default = 1 }
local VALID_HFB = { none = 1, target = 1, self = 1, default = 1 }
local VALID_GFB = { none = 1, target = 1 }

local function Str(v, max) if type(v) == "string" then return v:sub(1, max or 80) end end

local function CleanMacro(m)
    if type(m) ~= "table" then return nil end
    local c = { name = Str(m.name, 40) or "Macro", key = Str(m.key, 40), enabled = m.enabled ~= false,
        help = { spell = nil, fallback = "target" }, harm = { spell = nil, fallback = "target" }, mods = {}, modes = {} }
    if type(m.help) == "table" then
        c.help.spell = Str(m.help.spell, 60)
        if VALID_HFB[m.help.fallback] then c.help.fallback = m.help.fallback end
    end
    if type(m.harm) == "table" then
        c.harm.spell = Str(m.harm.spell, 60)
        if VALID_GFB[m.harm.fallback] then c.harm.fallback = m.harm.fallback end
    end
    if type(m.mods) == "table" then
        for _, e in ipairs(m.mods) do
            if type(e) == "table" and VALID_MOD[e.mod] and Str(e.spell, 60) then
                c.mods[#c.mods + 1] = { mod = e.mod, spell = e.spell:sub(1, 60), unit = VALID_UNIT[e.unit] and e.unit or "player" }
            end
            if #c.mods >= 12 then break end
        end
    end
    if type(m.modes) == "table" then
        for k, v in pairs(m.modes) do
            if ns.MODE_TEXT[k] and (v == 0 or v == 1 or v == 2) then c.modes[k] = v end
        end
    end
    return c
end

-- classes: nil = every class stored in the account
function ns:ExportProfiles(onlyClass, onlyName)
    local out = {}
    local data = {}
    for class, list in pairs(self.acc.classProfiles) do
        if not onlyClass or class == onlyClass then
            if onlyName then
                if list[onlyName] then data[class] = { [onlyName] = list[onlyName] } end
            else
                data[class] = list
            end
        end
    end
    ser({ profiles = data }, out)
    return PREFIX .. enc(table.concat(out))
end

-- merges an import string into the account's class profiles; returns count or false, error
function ns:ImportProfiles(str)
    str = (str or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if str:sub(1, #PREFIX) ~= PREFIX then return false, "Invalid import string." end
    local raw = dec(str:sub(#PREFIX + 1))
    if not raw or raw == "" then return false, "Invalid import string." end
    local ok, data = pcall(function() local v = parse(raw, 1, 0) return v end)
    if not ok or type(data) ~= "table" or type(data.profiles) ~= "table" then return false, "Invalid import string." end
    local added = 0
    for class, list in pairs(data.profiles) do
        if CLASSES[class] and type(list) == "table" then
            for name, p in pairs(list) do
                if type(name) == "string" and type(p) == "table" and type(p.macros) == "table" then
                    local macros = {}
                    for _, m in ipairs(p.macros) do
                        local c = CleanMacro(m)
                        if c then macros[#macros + 1] = c end
                        if #macros >= 60 then break end
                    end
                    local dst = self.acc.classProfiles[class] or {}
                    self.acc.classProfiles[class] = dst
                    local n, i = name:sub(1, 30), 1
                    local base = n
                    while dst[n] do i = i + 1; n = base .. " " .. i end
                    dst[n] = { macros = macros, time = Str(p.time, 20) or date("%Y-%m-%d %H:%M") }
                    added = added + 1
                end
            end
        end
    end
    if added == 0 then return false, "Nothing to import." end
    return added
end
