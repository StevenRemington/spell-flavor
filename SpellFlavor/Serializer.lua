local _, ns = ...
ns = ns or {}

local Serializer = {}
ns.Serializer = Serializer

local PREFIX = "SF1:"
local B64_CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64_LOOKUP = {}
for i = 1, #B64_CHARS do
    B64_LOOKUP[B64_CHARS:sub(i, i)] = i - 1
end

-- Pure Lua 5.1-compatible Base64 encode/decode (no bitwise operators required)
function Serializer.Base64Encode(data)
    local out = {}
    local len = #data
    local i = 1
    while i <= len do
        local b1 = data:byte(i) or 0
        local b2 = data:byte(i + 1)
        local b3 = data:byte(i + 2)

        local n = b1 * 65536 + (b2 or 0) * 256 + (b3 or 0)
        local c1 = math.floor(n / 262144) % 64
        local c2 = math.floor(n / 4096) % 64
        local c3 = math.floor(n / 64) % 64
        local c4 = n % 64

        out[#out + 1] = B64_CHARS:sub(c1 + 1, c1 + 1)
        out[#out + 1] = B64_CHARS:sub(c2 + 1, c2 + 1)
        out[#out + 1] = b2 and B64_CHARS:sub(c3 + 1, c3 + 1) or "="
        out[#out + 1] = b3 and B64_CHARS:sub(c4 + 1, c4 + 1) or "="
        i = i + 3
    end
    return table.concat(out)
end

function Serializer.Base64Decode(str)
    if type(str) ~= "string" then
        return nil, "Input must be a string."
    end
    local cleaned = str:gsub("%s+", "")
    if #cleaned == 0 or (#cleaned % 4) ~= 0 then
        return nil, "Invalid Base64 length."
    end

    local out = {}
    local i = 1
    local len = #cleaned
    while i <= len do
        local s1 = cleaned:sub(i, i)
        local s2 = cleaned:sub(i + 1, i + 1)
        local s3 = cleaned:sub(i + 2, i + 2)
        local s4 = cleaned:sub(i + 3, i + 3)

        local isLast = (i + 3 == len)
        if s1 == "=" or s2 == "=" then
            return nil, "Invalid Base64 padding."
        end
        if not isLast and (s3 == "=" or s4 == "=") then
            return nil, "Invalid Base64 padding position."
        end
        if s3 == "=" and s4 ~= "=" then
            return nil, "Malformed Base64 padding."
        end

        local v1 = B64_LOOKUP[s1]
        local v2 = B64_LOOKUP[s2]
        local v3 = (s3 == "=") and 0 or B64_LOOKUP[s3]
        local v4 = (s4 == "=") and 0 or B64_LOOKUP[s4]

        if not v1 or not v2 or not v3 or not v4 then
            return nil, "Invalid character in import string."
        end

        local n = v1 * 262144 + v2 * 4096 + v3 * 64 + v4
        local b1 = math.floor(n / 65536) % 256
        local b2 = math.floor(n / 256) % 256
        local b3 = n % 256

        out[#out + 1] = string.char(b1)
        if s3 ~= "=" then
            out[#out + 1] = string.char(b2)
        end
        if s4 ~= "=" then
            out[#out + 1] = string.char(b3)
        end
        i = i + 4
    end
    return table.concat(out)
end

local function EscapeField(str)
    str = tostring(str or "")
    return (str:gsub("%%", "%%25"):gsub("|", "%%7C"):gsub("\n", "%%0A"):gsub("\r", ""))
end

local function UnescapeField(str)
    str = tostring(str or "")
    return (str:gsub("%%(%x%x)", function(hex)
        return string.char(tonumber(hex, 16))
    end))
end

local function SerializeEntries(entries)
    local lines = { "V1" }
    for i = 1, #entries do
        local e = entries[i]
        if type(e) == "table" and e.spellName then
            local moMode = ""
            if e.macro and e.macro.mouseover then
                if ns.MacroManager and ns.MacroManager.NormalizeMouseoverMode then
                    moMode = ns.MacroManager.NormalizeMouseoverMode(e.macro.mouseover) or ""
                elseif type(e.macro.mouseover) == "string" then
                    moMode = e.macro.mouseover
                end
            end
            local header = table.concat({
                "S",
                EscapeField(e.spellName),
                tostring(ns.Engine.ClampChance(e.chance)),
                ns.Engine.SanitizeChannel(e.channel),
                tostring(ns.Engine.ClampCooldown(e.cooldown)),
                (e.requireReady ~= false) and "1" or "0",
                (e.noRepeat ~= false) and "1" or "0",
                e.fallbackToSay and "1" or "0",
                EscapeField((e.macro and e.macro.castLine) or ""),
                EscapeField((e.macro and e.macro.name) or ""),
                moMode,
            }, "|")
            lines[#lines + 1] = header

            local phrases = ns.Engine.GetValidPhrases(e.phrases)
            for p = 1, #phrases do
                lines[#lines + 1] = "P|" .. EscapeField(phrases[p])
            end
        end
    end
    return table.concat(lines, "\n")
end

function Serializer.ExportSpell(entry)
    if type(entry) ~= "table" then
        return nil, "No spell selected to export."
    end
    local raw = SerializeEntries({ entry })
    return PREFIX .. Serializer.Base64Encode(raw)
end

function Serializer.ExportProfile(entries)
    if type(entries) ~= "table" or #entries == 0 then
        return nil, "No spells configured to export."
    end
    local raw = SerializeEntries(entries)
    return PREFIX .. Serializer.Base64Encode(raw)
end

local function SplitPipe(line)
    local parts = {}
    for field in (line .. "|"):gmatch("([^|]*)|") do
        parts[#parts + 1] = field
    end
    return parts
end

function Serializer.SanitizeImportedCastLine(rawCastLine)
    if type(rawCastLine) ~= "string" then
        return ""
    end
    -- Reject multi-line injection attempts or ASCII control chars
    if rawCastLine:find("[\r\n%z\1-\31\127]") then
        return ""
    end
    local cleaned = ns.Engine.Trim(rawCastLine)
    if cleaned == "" then
        return ""
    end
    local lower = cleaned:lower()
    if lower:match("^/cast%s+") or lower:match("^/use%s+") or lower:match("^/castsequence%s+") then
        return cleaned
    end
    return ""
end

function Serializer.ImportString(str)
    if type(str) ~= "string" then
        return false, "Import string is empty."
    end
    local trimmed = ns.Engine.Trim(str):gsub("%s+", "")
    if trimmed:sub(1, #PREFIX) ~= PREFIX then
        return false, "Invalid SpellFlavor string (must start with 'SF1:')."
    end

    local decoded, err = Serializer.Base64Decode(trimmed:sub(#PREFIX + 1))
    if not decoded then
        return false, err
    end

    local spells = {}
    local current = nil
    local sawVersion = false

    for line in (decoded .. "\n"):gmatch("([^\n]*)\n") do
        if line ~= "" then
            if not sawVersion then
                if line ~= "V1" then
                    return false, "Unsupported SpellFlavor export version."
                end
                sawVersion = true
            else
                local fields = SplitPipe(line)
                local tag = fields[1]
                if tag == "S" then
                    local spellName = ns.Engine.Trim(UnescapeField(fields[2] or ""))
                    if spellName ~= "" then
                        local moMode = nil
                        if fields[11] ~= nil then
                            moMode = false
                            local rawMo = UnescapeField(fields[11])
                            if rawMo ~= "" then
                                if ns.MacroManager and ns.MacroManager.NormalizeMouseoverMode then
                                    moMode = ns.MacroManager.NormalizeMouseoverMode(rawMo)
                                elseif rawMo == "help" or rawMo == "harm" or rawMo == "any" or rawMo == "dead" then
                                    moMode = rawMo
                                end
                            end
                        end
                        current = {
                            spellName = spellName,
                            chance = ns.Engine.ClampChance(tonumber(fields[3])),
                            channel = ns.Engine.SanitizeChannel(fields[4]),
                            cooldown = ns.Engine.ClampCooldown(tonumber(fields[5])),
                            requireReady = (fields[6] ~= "0"),
                            noRepeat = (fields[7] ~= "0"),
                            fallbackToSay = (fields[8] == "1"),
                            castLine = Serializer.SanitizeImportedCastLine(UnescapeField(fields[9] or "")),
                            macroName = UnescapeField(fields[10] or ""),
                            mouseover = moMode,
                            phrases = {},
                        }
                        spells[#spells + 1] = current
                    end
                elseif tag == "P" and current then
                    local phrase = UnescapeField(fields[2] or "")
                    local ok, cleaned = ns.Engine.ValidatePhrase(phrase)
                    if ok then
                        current.phrases[#current.phrases + 1] = cleaned
                    end
                end
            end
        end
    end

    if not sawVersion or #spells == 0 then
        return false, "No valid spells found in import string."
    end

    return true, spells
end

return Serializer
