local _, ns = ...
ns = ns or {}

local MacroManager = {}
ns.MacroManager = MacroManager

MacroManager.MAX_NAME_LENGTH = 16
MacroManager.MAX_BODY_LENGTH = 255
MacroManager.DEFAULT_ICON = "INV_MISC_QUESTIONMARK"

local function Trim(str)
    if ns.Engine and ns.Engine.Trim then
        return ns.Engine.Trim(str)
    end
    if type(str) ~= "string" then
        return ""
    end
    return (str:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function GetAPI(api)
    return api or ns.Compat
end

local function Truncate(str, maxBytes)
    if ns.Engine and ns.Engine.TruncateUTF8 then
        return ns.Engine.TruncateUTF8(str, maxBytes)
    end
    return str:sub(1, maxBytes)
end

MacroManager.MOUSEOVER_MODES = { "help", "harm", "any", "dead" }

MacroManager.MOUSEOVER_LABELS = {
    help = "Help",
    harm = "Harm",
    any = "Any",
    dead = "Dead",
}

MacroManager.MOUSEOVER_CONDITIONS = {
    help = "@mouseover,help,nodead",
    harm = "@mouseover,harm,nodead",
    any = "@mouseover,exists,nodead",
    dead = "@mouseover,help,dead",
}

MacroManager.MOUSEOVER_TOOLTIPS = {
    help = "[@mouseover,help,nodead][] — Living allies (heals, shields, buffs).",
    harm = "[@mouseover,harm,nodead][] — Living enemies (damage, DoTs, interrupts).",
    any = "[@mouseover,exists,nodead][] — Any living unit (Penance, Dispel, Holy Shock).",
    dead = "[@mouseover,help,dead][] — Dead allies (Resurrection, Rebirth, Redemption).",
}

function MacroManager.NormalizeMouseoverMode(mode)
    if mode == false or mode == nil then
        return false
    end
    if mode == true then
        return "any"
    end
    if type(mode) == "string" then
        local lower = Trim(mode):lower()
        if MacroManager.MOUSEOVER_CONDITIONS[lower] then
            return lower
        end
    end
    return false
end

function MacroManager.DetectDefaultMouseoverMode(spellNameOrID, api)
    api = GetAPI(api)
    if api and api.GetSpellTargetKind then
        local kind = api.GetSpellTargetKind(spellNameOrID)
        return MacroManager.NormalizeMouseoverMode(kind) or "any"
    end
    return "any"
end

local function ApplyMouseoverToClause(clause, cond)
    local trimmed = Trim(clause)
    if trimmed == "" then
        return ""
    end

    if trimmed:sub(1, 1) ~= "[" then
        return "[" .. cond .. "][] " .. trimmed
    end

    local out = {}
    local pos = 1
    local len = #trimmed
    local sawBracket = false

    while pos <= len do
        local nextPos = pos
        if sawBracket then
            while nextPos <= len and trimmed:sub(nextPos, nextPos):match("%s") do
                nextPos = nextPos + 1
            end
        end
        if nextPos > len or trimmed:sub(nextPos, nextPos) ~= "[" then
            break
        end
        pos = nextPos
        local closePos = trimmed:find("]", pos + 1, true)
        if not closePos then
            -- Malformed unclosed bracket; return clause unmodified
            return trimmed
        end
        sawBracket = true
        local inner = Trim(trimmed:sub(pos + 1, closePos - 1))
        local lowerInner = inner:lower()
        if lowerInner:find("@", 1, true) or lowerInner:find("target=", 1, true) then
            out[#out + 1] = "[" .. inner .. "]"
        elseif inner == "" then
            out[#out + 1] = "[" .. cond .. "][]"
        else
            out[#out + 1] = "[" .. cond .. "," .. inner .. "][" .. inner .. "]"
        end
        pos = closePos + 1
    end

    if not sawBracket then
        return "[" .. cond .. "][] " .. trimmed
    end

    return table.concat(out) .. trimmed:sub(pos)
end

function MacroManager.ApplyMouseoverToCastLine(castLine, mouseoverMode)
    local cleaned = Trim((type(castLine) == "string" and castLine or ""):gsub("[\r\n]+", " "))
    local mode = MacroManager.NormalizeMouseoverMode(mouseoverMode)
    if not mode or cleaned == "" then
        return cleaned
    end

    local lowerLine = cleaned:lower()
    if lowerLine:find("@mouseover", 1, true) or lowerLine:find("target=mouseover", 1, true) then
        return cleaned
    end

    local cmd, space, rest = cleaned:match("^(%S+)(%s+)(.+)$")
    if not cmd then
        return cleaned
    end
    local lowerCmd = cmd:lower()
    if lowerCmd ~= "/cast" and lowerCmd ~= "/use" and lowerCmd ~= "/castsequence" then
        return cleaned
    end

    local cond = MacroManager.MOUSEOVER_CONDITIONS[mode]
    local clauses = {}
    for clause in (rest .. ";"):gmatch("([^;]*);") do
        clauses[#clauses + 1] = ApplyMouseoverToClause(clause, cond)
    end

    return cmd .. space .. table.concat(clauses, "; ")
end

function MacroManager.GetEffectiveCastLine(entry)
    if type(entry) ~= "table" then
        return ""
    end
    local rawCastLine = Trim(((entry.macro and entry.macro.castLine) or ""):gsub("[\r\n]+", " "))
    if rawCastLine == "" then
        rawCastLine = MacroManager.DefaultCastLine(entry.spellName or "")
    end
    local mode = entry.macro and entry.macro.mouseover
    if mode then
        return MacroManager.ApplyMouseoverToCastLine(rawCastLine, mode)
    end
    return rawCastLine
end

function MacroManager.SanitizeMacroName(name, fallbackSpellName)
    local cleaned = Trim(((type(name) == "string" and name or ""):gsub("[\r\n]+", " ")):gsub("[%z\1-\31\127]", ""))
    if cleaned == "" then
        local fallback = Trim(((type(fallbackSpellName) == "string" and fallbackSpellName or "Spell"):gsub("[\r\n]+", " ")):gsub("[%z\1-\31\127]", ""))
        if fallback == "" then
            fallback = "Spell"
        end
        cleaned = "SF: " .. fallback
    end
    if #cleaned > MacroManager.MAX_NAME_LENGTH then
        cleaned = Trim(Truncate(cleaned, MacroManager.MAX_NAME_LENGTH))
    end
    return cleaned
end

function MacroManager.DefaultMacroName(spellName)
    return MacroManager.SanitizeMacroName("", spellName)
end

function MacroManager.GenerateUniqueMacroName(spellName, existingSpells, preferredName)
    local base
    if type(preferredName) == "string" and Trim(preferredName) ~= "" then
        base = MacroManager.SanitizeMacroName(preferredName, spellName)
    else
        base = MacroManager.DefaultMacroName(spellName)
    end
    if type(existingSpells) ~= "table" then
        return base
    end

    local used = {}
    for _, entry in pairs(existingSpells) do
        if type(entry) == "table" and entry.macro and type(entry.macro.name) == "string" then
            used[entry.macro.name:lower()] = true
        end
    end

    if not used[base:lower()] then
        return base
    end

    local suffix = 2
    while true do
        local tag = " " .. tostring(suffix)
        local stem = Trim(Truncate(base, MacroManager.MAX_NAME_LENGTH - #tag))
        local candidate = stem .. tag
        if not used[candidate:lower()] then
            return candidate
        end
        suffix = suffix + 1
    end
end

function MacroManager.IsSpellFlavorMacro(body)
    if type(body) ~= "string" then
        return false
    end
    local lower = body:lower()
    return (lower:find("^/sf%s") ~= nil)
        or (lower:find("\n/sf%s") ~= nil)
        or (lower:find("^/spellflavor%s") ~= nil)
        or (lower:find("\n/spellflavor%s") ~= nil)
end

function MacroManager.DefaultCastLine(spellName)
    local cleaned = Trim((type(spellName) == "string" and spellName or ""):gsub("[\r\n]+", " "))
    return "/cast " .. cleaned
end

function MacroManager.BuildMacroBody(entry)
    if type(entry) ~= "table" then
        return "", 0, false, "Invalid spell entry."
    end

    local key = Trim(entry.key or "")
    if key == "" then
        return "", 0, false, "Missing spell key."
    end

    local castLine = MacroManager.GetEffectiveCastLine(entry)

    -- Place /sf before /cast so spell readiness checks evaluate prior to triggering GCD/cooldown
    local body = table.concat({
        "#showtooltip",
        "/sf " .. key,
        castLine,
    }, "\n")

    local byteLen = #body
    if byteLen > MacroManager.MAX_BODY_LENGTH then
        return body, byteLen, false, string.format(
            "Macro body exceeds %d characters (%d chars). Shorten the cast line.",
            MacroManager.MAX_BODY_LENGTH,
            byteLen
        )
    end

    return body, byteLen, true, nil
end

function MacroManager.GetSlotUsage(perCharacter, api)
    api = GetAPI(api)
    local maxAccount, maxCharacter = api.GetMaxMacros()
    local numGlobal, numPerChar = api.GetNumMacros()
    if perCharacter then
        return numPerChar or 0, maxCharacter
    end
    return numGlobal or 0, maxAccount
end

function MacroManager.FindMacroInScope(macroName, perCharacter, api)
    api = GetAPI(api)
    if type(macroName) ~= "string" or macroName == "" then
        return nil
    end

    local maxAccount = api.GetMaxMacros()
    local numGlobal, numPerChar = api.GetNumMacros()
    numGlobal = numGlobal or 0
    numPerChar = numPerChar or 0

    local startIdx, endIdx
    if perCharacter then
        startIdx = maxAccount + 1
        endIdx = maxAccount + numPerChar
    else
        startIdx = 1
        endIdx = numGlobal
    end

    for idx = startIdx, endIdx do
        local name, icon, body = api.GetMacroInfo(idx)
        if name == macroName then
            return idx, name, icon, body
        end
    end

    return nil
end

function MacroManager.GetSyncStatus(entry, api)
    api = GetAPI(api)
    if type(entry) ~= "table" or type(entry.macro) ~= "table" then
        return "INVALID", nil, ""
    end

    local body, _, valid = MacroManager.BuildMacroBody(entry)
    if not valid then
        return "INVALID", nil, body
    end

    local macroName = MacroManager.SanitizeMacroName(entry.macro.name, entry.spellName)
    local perChar = entry.macro.perCharacter and true or false
    local idx, _, _, existingBody = MacroManager.FindMacroInScope(macroName, perChar, api)

    if not idx then
        return "NOT_CREATED", nil, body
    end

    if existingBody == body then
        return "SYNCED", idx, body
    end

    if not MacroManager.IsSpellFlavorMacro(existingBody) then
        return "CONFLICT", idx, body
    end

    return "OUT_OF_SYNC", idx, body
end

function MacroManager.SaveMacro(entry, api)
    api = GetAPI(api)
    if api.InCombatLockdown() then
        return false, "Cannot create or edit macros during combat."
    end

    if type(entry) ~= "table" or type(entry.macro) ~= "table" then
        return false, "Invalid spell configuration."
    end

    local macroName = MacroManager.SanitizeMacroName(entry.macro.name, entry.spellName)
    if macroName == "" then
        return false, "Macro name cannot be empty."
    end
    entry.macro.name = macroName

    local body, _, valid, err = MacroManager.BuildMacroBody(entry)
    if not valid then
        return false, err
    end

    local perChar = entry.macro.perCharacter and true or false
    local existingIdx, _, _, existingBody = MacroManager.FindMacroInScope(macroName, perChar, api)

    if existingIdx then
        if not MacroManager.IsSpellFlavorMacro(existingBody) then
            return false, string.format("Macro '%s' already exists and is not managed by SpellFlavor. Rename this macro first.", macroName)
        end
        local updatedIdx = api.EditMacro(existingIdx, macroName, MacroManager.DEFAULT_ICON, body)
        return true, "updated", updatedIdx or existingIdx
    end

    local used, maxSlots = MacroManager.GetSlotUsage(perChar, api)
    if used >= maxSlots then
        local scopeLabel = perChar and "Character" or "Account"
        return false, string.format("%s macro slots are full (%d/%d).", scopeLabel, used, maxSlots)
    end

    local createdIdx = api.CreateMacro(macroName, MacroManager.DEFAULT_ICON, body, perChar)
    if not createdIdx then
        return false, "WoW could not create the macro."
    end

    return true, "created", createdIdx
end

function MacroManager.SyncAllMacros(entries, api)
    api = GetAPI(api)
    if api.InCombatLockdown() then
        return false, {
            error = "Cannot sync macros during combat.",
            created = 0,
            updated = 0,
            alreadySynced = 0,
            failed = {},
        }
    end

    local summary = {
        created = 0,
        updated = 0,
        alreadySynced = 0,
        failed = {},
    }

    local seenTargets = {}

    for i = 1, #(entries or {}) do
        local entry = entries[i]
        local macroName = MacroManager.SanitizeMacroName(entry.macro and entry.macro.name, entry.spellName)
        local perChar = entry.macro and entry.macro.perCharacter and true or false
        local targetKey = (perChar and "C:" or "A:") .. macroName:lower()

        if seenTargets[targetKey] then
            summary.failed[#summary.failed + 1] = {
                spellName = entry.spellName or entry.key or "?",
                reason = string.format("Duplicate macro name '%s' conflicts with %s.", macroName, seenTargets[targetKey]),
            }
        else
            seenTargets[targetKey] = entry.spellName or entry.key or "?"
            local status = MacroManager.GetSyncStatus(entry, api)
            if status == "SYNCED" then
                summary.alreadySynced = summary.alreadySynced + 1
            else
                local ok, actionOrErr = MacroManager.SaveMacro(entry, api)
                if ok then
                    if actionOrErr == "created" then
                        summary.created = summary.created + 1
                    else
                        summary.updated = summary.updated + 1
                    end
                else
                    summary.failed[#summary.failed + 1] = {
                        spellName = entry.spellName or entry.key or "?",
                        reason = actionOrErr or "Failed",
                    }
                end
            end
        end
    end

    return true, summary
end

function MacroManager.DeleteLinkedMacro(entry, api)
    api = GetAPI(api)
    if api.InCombatLockdown() then
        return false, "Cannot delete macros during combat."
    end
    if type(entry) ~= "table" or type(entry.macro) ~= "table" then
        return false, "Invalid spell configuration."
    end

    local macroName = MacroManager.SanitizeMacroName(entry.macro.name, entry.spellName)
    local perChar = entry.macro.perCharacter and true or false
    local idx, _, _, existingBody = MacroManager.FindMacroInScope(macroName, perChar, api)
    if not idx then
        return false, "Macro not found."
    end
    if not MacroManager.IsSpellFlavorMacro(existingBody) then
        return false, string.format("Refusing to delete non-SpellFlavor macro '%s'.", macroName)
    end

    api.DeleteMacro(idx)
    return true, "deleted"
end

function MacroManager.PickupLinkedMacro(entry, api)
    api = GetAPI(api)
    if type(entry) ~= "table" or type(entry.macro) ~= "table" then
        return false, "Invalid spell configuration."
    end

    local macroName = MacroManager.SanitizeMacroName(entry.macro.name, entry.spellName)
    local perChar = entry.macro.perCharacter and true or false
    local idx, _, _, existingBody = MacroManager.FindMacroInScope(macroName, perChar, api)
    if not idx then
        return false, "Create the macro first before dragging it to your action bar."
    end
    if not MacroManager.IsSpellFlavorMacro(existingBody) then
        return false, string.format("Macro '%s' is not managed by SpellFlavor. Rename this macro first.", macroName)
    end

    api.PickupMacro(idx)
    return true, idx
end

return MacroManager
