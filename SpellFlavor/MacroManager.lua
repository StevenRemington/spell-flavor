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

function MacroManager.SanitizeMacroName(name, fallbackSpellName)
    local cleaned = Trim((type(name) == "string" and name or ""):gsub("[\r\n]+", " "))
    if cleaned == "" then
        local fallback = Trim((type(fallbackSpellName) == "string" and fallbackSpellName or "Spell"):gsub("[\r\n]+", " "))
        if fallback == "" then
            fallback = "Spell"
        end
        cleaned = "SF: " .. fallback
    end
    if #cleaned > MacroManager.MAX_NAME_LENGTH then
        cleaned = Trim(cleaned:sub(1, MacroManager.MAX_NAME_LENGTH))
    end
    return cleaned
end

function MacroManager.DefaultMacroName(spellName)
    return MacroManager.SanitizeMacroName("", spellName)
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

    local castLine = Trim(((entry.macro and entry.macro.castLine) or ""):gsub("[\r\n]+", " "))
    if castLine == "" then
        castLine = MacroManager.DefaultCastLine(entry.spellName or "")
    end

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
    local existingIdx = MacroManager.FindMacroInScope(macroName, perChar, api)

    if existingIdx then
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

    for i = 1, #(entries or {}) do
        local entry = entries[i]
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
    local idx = MacroManager.FindMacroInScope(macroName, perChar, api)
    if not idx then
        return false, "Macro not found."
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
    local idx = MacroManager.FindMacroInScope(macroName, perChar, api)
    if not idx then
        return false, "Create the macro first before dragging it to your action bar."
    end

    api.PickupMacro(idx)
    return true, idx
end

return MacroManager
