local _, ns = ...
ns = ns or {}

local Engine = {}
ns.Engine = Engine

Engine.DEFAULT_CHANCE = 25
Engine.DEFAULT_CHANNEL = "SAY"
Engine.DEFAULT_COOLDOWN = 10
Engine.MAX_COOLDOWN = 3600
Engine.MAX_PHRASE_BYTES = 255

Engine.VALID_CHANNELS = {
    SAY = true,
    YELL = true,
    EMOTE = true,
    PARTY = true,
    RAID = true,
    INSTANCE_CHAT = true,
}

Engine.CHANNEL_LIST = { "SAY", "YELL", "EMOTE", "PARTY", "RAID", "INSTANCE_CHAT" }

Engine.CHANNEL_LABELS = {
    SAY = "Say (/s)",
    YELL = "Yell (/y)",
    EMOTE = "Emote (/e)",
    PARTY = "Party (/p)",
    RAID = "Raid (/ra)",
    INSTANCE_CHAT = "Instance (/i)",
}

Engine.CHANNEL_SHORT_LABELS = {
    SAY = "Say",
    YELL = "Yell",
    EMOTE = "Emote",
    PARTY = "Party",
    RAID = "Raid",
    INSTANCE_CHAT = "Instance",
}

Engine.RESERVED_KEYS = {
    help = true,
    test = true,
    mute = true,
    unmute = true,
    minimap = true,
    sync = true,
    export = true,
    import = true,
    mouseover = true,
}

function Engine.Trim(str)
    if type(str) ~= "string" then
        return ""
    end
    return (str:gsub("^%s+", ""):gsub("%s+$", ""))
end

function Engine.TruncateUTF8(str, maxBytes)
    if type(str) ~= "string" or maxBytes <= 0 then
        return ""
    end
    if #str <= maxBytes then
        return str
    end
    local i = 1
    local lastValid = 0
    local len = #str
    while i <= len do
        local b = str:byte(i)
        local charLen
        if b < 128 then
            charLen = 1
        elseif b < 224 then
            charLen = 2
        elseif b < 240 then
            charLen = 3
        else
            charLen = 4
        end
        if (i + charLen - 1) > maxBytes then
            break
        end
        lastValid = i + charLen - 1
        i = i + charLen
    end
    return str:sub(1, lastValid)
end

function Engine.NormalizeKey(spellName)
    local cleaned = Engine.Trim(spellName):lower()
    cleaned = cleaned:gsub("[^a-z0-9]+", "_")
    cleaned = cleaned:gsub("^_+", ""):gsub("_+$", "")
    if cleaned == "" then
        return "spell"
    end
    return cleaned
end

function Engine.GenerateUniqueKey(spellName, existingSpells)
    local base = Engine.NormalizeKey(spellName)
    if Engine.RESERVED_KEYS[base] then
        base = base .. "_spell"
    end
    if not existingSpells or not existingSpells[base] then
        return base
    end

    local suffix = 2
    while existingSpells[base .. "_" .. suffix] do
        suffix = suffix + 1
    end
    return base .. "_" .. suffix
end

function Engine.SanitizeChannel(channel)
    if type(channel) == "string" then
        local upper = Engine.Trim(channel):upper()
        if Engine.VALID_CHANNELS[upper] then
            return upper
        end
    end
    return Engine.DEFAULT_CHANNEL
end

local function IsFiniteNumber(n)
    return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

function Engine.ClampChance(chance)
    local n = tonumber(chance)
    if not IsFiniteNumber(n) then
        return Engine.DEFAULT_CHANCE
    end
    if n < 0 then
        return 0
    elseif n > 100 then
        return 100
    end
    return n
end

function Engine.ClampCooldown(cooldown)
    local n = tonumber(cooldown)
    if not IsFiniteNumber(n) then
        return Engine.DEFAULT_COOLDOWN
    end
    if n < 0 then
        return 0
    elseif n > Engine.MAX_COOLDOWN then
        return Engine.MAX_COOLDOWN
    end
    return n
end

function Engine.SanitizeChatText(text)
    if type(text) ~= "string" then
        return ""
    end
    local s = text:gsub("[\r\n]+", " ")
    -- Strip ASCII control characters (NUL..US, DEL)
    s = s:gsub("[%z\1-\31\127]", "")
    -- Multi-pass strip of WoW UI escape codes (skip regex loop when no '|' is present)
    if s:find("|", 1, true) then
        for _ = 1, 3 do
            local prev = s
            s = s:gsub("|[cC]%x%x%x%x%x%x%x%x", "")
            s = s:gsub("|[cC][nN][^:]+:", "")
            s = s:gsub("|[rR]", "")
            s = s:gsub("|[Hh][^|]*|[Hh]([^|]*)|[Hh]", "%1")
            s = s:gsub("|[TtAaKk][^|]*|[TtAaKk]", "")
            s = s:gsub("|[nN]", " ")
            s = s:gsub("|[cCrRhHtTaAkK]", "")
            if s == prev then
                break
            end
        end
    end
    return Engine.Trim(s)
end

function Engine.ValidatePhrase(text)
    if type(text) ~= "string" then
        return false, "Phrase must be text."
    end
    local cleaned = Engine.SanitizeChatText(text)
    if cleaned == "" then
        return false, "Phrase cannot be empty."
    end
    if #cleaned > Engine.MAX_PHRASE_BYTES then
        return false, string.format("Phrase exceeds %d bytes (%d bytes).", Engine.MAX_PHRASE_BYTES, #cleaned)
    end
    return true, cleaned
end

function Engine.GetValidPhrases(phrases)
    local valid = {}
    if type(phrases) ~= "table" then
        return valid
    end
    for i = 1, #phrases do
        local ok, cleaned = Engine.ValidatePhrase(phrases[i])
        if ok then
            valid[#valid + 1] = cleaned
        end
    end
    return valid
end

function Engine.ParseBulkPhrases(multilineText)
    local added = {}
    local errors = {}
    if type(multilineText) ~= "string" then
        return added, errors
    end

    local normalized = multilineText:gsub("\r\n", "\n"):gsub("\r", "\n")
    local lineNum = 0
    for line in (normalized .. "\n"):gmatch("([^\n]*)\n") do
        lineNum = lineNum + 1
        local trimmed = Engine.Trim(line)
        if trimmed ~= "" then
            local ok, cleanedOrErr = Engine.ValidatePhrase(trimmed)
            if ok then
                added[#added + 1] = cleanedOrErr
            else
                errors[#errors + 1] = { line = lineNum, reason = cleanedOrErr }
            end
        end
    end

    return added, errors
end

function Engine.ResolveChannel(channel, context, fallbackToSay)
    local ch = Engine.SanitizeChannel(channel)
    if ch == "SAY" or ch == "YELL" or ch == "EMOTE" then
        return ch
    end

    context = context or {}
    if ch == "INSTANCE_CHAT" then
        if context.inInstanceGroup then
            return "INSTANCE_CHAT"
        elseif context.inRaid then
            return "RAID"
        elseif context.inGroup then
            return "PARTY"
        end
    elseif ch == "RAID" then
        if context.inInstanceGroup then
            return "INSTANCE_CHAT"
        elseif context.inRaid then
            return "RAID"
        elseif context.inGroup then
            return "PARTY"
        end
    elseif ch == "PARTY" then
        if context.inInstanceGroup then
            return "INSTANCE_CHAT"
        elseif context.inGroup then
            return "PARTY"
        end
    end

    if fallbackToSay then
        return "SAY"
    end
    return nil
end

function Engine.IsMutedByContext(quietZones, context)
    if type(quietZones) ~= "table" or type(context) ~= "table" then
        return false, nil
    end

    local iType = context.instanceType or "none"
    if quietZones.raid and iType == "raid" then
        return true, "quiet_raid"
    end
    if quietZones.dungeon and iType == "party" then
        return true, "quiet_dungeon"
    end
    if quietZones.pvp and (iType == "pvp" or iType == "arena") then
        return true, "quiet_pvp"
    end
    if quietZones.city and context.isResting then
        return true, "quiet_city"
    end
    if quietZones.stealthed and context.isStealthed then
        return true, "quiet_stealthed"
    end

    return false, nil
end

function Engine.InferMouseoverModeFromCastLine(castLine)
    if type(castLine) ~= "string" then
        return nil
    end
    local lower = castLine:lower()
    if not (lower:find("@mouseover", 1, true) or lower:find("target=mouseover", 1, true)) then
        return nil
    end
    for bracket in lower:gmatch("%[([^%]]+)%]") do
        if bracket:find("@mouseover", 1, true) or bracket:find("target=mouseover", 1, true) then
            local hasHelp = bracket:find("help", 1, true) ~= nil
            local hasHarm = bracket:find("harm", 1, true) ~= nil
            local hasNoDead = bracket:find("nodead", 1, true) ~= nil
            local hasDead = (not hasNoDead) and (bracket:find("dead", 1, true) ~= nil)
            if hasHelp and hasDead then
                return "dead"
            elseif hasHelp and not hasHarm then
                return "help"
            elseif hasHarm and not hasHelp then
                return "harm"
            end
            return "any"
        end
    end
    return "any"
end

local function ResolveUnitToken(lower, entry, unitNameFn, moMode)
    local getUnit = unitNameFn or (ns.Compat and ns.Compat.GetUnitName) or function() return nil end
    if lower == "t" then
        if moMode then
            local moName
            local targetName
            if unitNameFn then
                moName = unitNameFn("mouseover", moMode)
                targetName = unitNameFn("target", moMode)
            elseif ns.Compat and ns.Compat.GetUnitNameForMode then
                moName = ns.Compat.GetUnitNameForMode("mouseover", moMode)
                targetName = ns.Compat.GetUnitNameForMode("target", moMode)
            else
                moName = getUnit("mouseover")
                targetName = getUnit("target")
            end
            local allowSelfCast = (moMode == "help")
                or (moMode == "any" and ns.Compat and ns.Compat.IsSpellHelpful and ns.Compat.IsSpellHelpful(entry and (entry.spellName or entry.spellID)))
            if allowSelfCast then
                return moName or targetName or getUnit("player")
            end
            return moName or targetName
        end
        return getUnit("target") or getUnit("mouseover")
    elseif lower == "m" then
        return getUnit("mouseover")
    elseif lower == "f" then
        return getUnit("focus")
    elseif lower == "p" then
        return getUnit("player")
    end
    return nil
end

local function GetEntryMouseoverMode(entry)
    local moMode = entry and entry.macro and entry.macro.mouseover
    if moMode == true then
        return "any"
    elseif not moMode then
        return Engine.InferMouseoverModeFromCastLine(entry and entry.macro and entry.macro.castLine)
    end
    return moMode
end

function Engine.FilterResolvablePhrases(validPhrases, entry, unitNameFn)
    if type(validPhrases) ~= "table" or #validPhrases <= 1 then
        return validPhrases
    end

    local moMode = GetEntryMouseoverMode(entry)
    local resolved = {}
    local function CanResolve(token)
        if resolved[token] == nil then
            resolved[token] = (ResolveUnitToken(token, entry, unitNameFn, moMode) ~= nil)
        end
        return resolved[token]
    end

    local preferred = {}
    for i = 1, #validPhrases do
        local p = validPhrases[i]
        local ok = true
        if p:find("%%") then
            if p:find("%%[tT]") and not CanResolve("t") then
                ok = false
            elseif p:find("%%[mM]") and not CanResolve("m") then
                ok = false
            elseif p:find("%%[fF]") and not CanResolve("f") then
                ok = false
            end
        end
        if ok then
            preferred[#preferred + 1] = p
        end
    end

    if #preferred > 0 then
        return preferred
    end
    return validPhrases
end

function Engine.ExpandTokens(phrase, entry, unitNameFn)
    if type(phrase) ~= "string" then
        return ""
    end
    if not phrase:find("%%") then
        return phrase
    end

    local spellName = (entry and entry.spellName) or "a spell"
    local moMode = GetEntryMouseoverMode(entry)

    local cache = {}
    local function Lookup(token)
        local lower = token:lower()
        if cache[lower] ~= nil then
            return cache[lower]
        end
        local value
        if lower == "t" or lower == "m" or lower == "f" then
            value = ResolveUnitToken(lower, entry, unitNameFn, moMode) or "someone"
        elseif lower == "p" then
            value = ResolveUnitToken("p", entry, unitNameFn, moMode) or "I"
        elseif lower == "s" then
            value = spellName
        else
            return "%" .. token
        end
        cache[lower] = value
        return value
    end

    local expanded = phrase:gsub("%%([tTfFsSpPmM])", Lookup)
    if #expanded > Engine.MAX_PHRASE_BYTES then
        expanded = Engine.TruncateUTF8(expanded, Engine.MAX_PHRASE_BYTES)
    end
    return expanded
end

function Engine.CreateSpellEntry(params, existingSpells, defaults)
    defaults = defaults or {}
    local spellName = Engine.Trim(params and params.spellName or "")
    if spellName == "" then
        return nil, "Spell name cannot be empty."
    end

    local key = Engine.GenerateUniqueKey(spellName, existingSpells)
    local perChar = defaults.perCharacterMacro
    if perChar == nil then
        perChar = true
    end

    local preferredMacroName = params and type(params.macroName) == "string" and Engine.Trim(params.macroName) or ""
    local macroName
    if ns.MacroManager and ns.MacroManager.GenerateUniqueMacroName then
        macroName = ns.MacroManager.GenerateUniqueMacroName(
            spellName,
            existingSpells,
            preferredMacroName ~= "" and preferredMacroName or nil
        )
    elseif ns.MacroManager and ns.MacroManager.DefaultMacroName then
        macroName = preferredMacroName ~= ""
            and ns.MacroManager.SanitizeMacroName(preferredMacroName, spellName)
            or ns.MacroManager.DefaultMacroName(spellName)
    else
        macroName = Engine.TruncateUTF8(preferredMacroName ~= "" and preferredMacroName or ("SF: " .. spellName), 16)
    end

    local castLine
    if ns.MacroManager and ns.MacroManager.DefaultCastLine then
        castLine = ns.MacroManager.DefaultCastLine(spellName)
    else
        castLine = "/cast " .. spellName
    end

    local requireReady = params and params.requireReady
    if requireReady == nil then
        requireReady = defaults.requireReady
    end
    if requireReady == nil then
        requireReady = true
    end

    local noRepeat = params and params.noRepeat
    if noRepeat == nil then
        noRepeat = defaults.noRepeat
    end
    if noRepeat == nil then
        noRepeat = true
    end

    local fallbackToSay = params and params.fallbackToSay
    if fallbackToSay == nil then
        fallbackToSay = false
    end

    local phrases = {}
    if params and type(params.phrases) == "table" then
        phrases = Engine.GetValidPhrases(params.phrases)
    end

    local finalCastLine = (params and params.castLine and Engine.Trim(params.castLine) ~= "" and Engine.Trim(params.castLine)) or castLine

    local mouseover = false
    local rawMouseover = params and params.mouseover
    if rawMouseover == true then
        if ns.MacroManager and ns.MacroManager.DetectDefaultMouseoverMode then
            mouseover = ns.MacroManager.DetectDefaultMouseoverMode(spellName)
        else
            mouseover = "any"
        end
    elseif rawMouseover ~= nil then
        if ns.MacroManager and ns.MacroManager.NormalizeMouseoverMode then
            mouseover = ns.MacroManager.NormalizeMouseoverMode(rawMouseover)
        elseif type(rawMouseover) == "string" and rawMouseover ~= "" then
            mouseover = rawMouseover:lower()
        end
    elseif defaults.mouseover and not Engine.InferMouseoverModeFromCastLine(finalCastLine) then
        local hasRange = ns.Compat and ns.Compat.SpellHasRange and ns.Compat.SpellHasRange(spellName)
        if hasRange ~= false then
            if ns.MacroManager and ns.MacroManager.DetectDefaultMouseoverMode then
                mouseover = ns.MacroManager.DetectDefaultMouseoverMode(spellName)
            else
                mouseover = "any"
            end
        end
    end

    return {
        key = key,
        spellName = spellName,
        spellID = params and params.spellID or nil,
        icon = (params and params.icon) or 134400,
        enabled = true,
        chance = Engine.ClampChance(params and params.chance or defaults.chance),
        channel = Engine.SanitizeChannel(params and params.channel or defaults.channel),
        cooldown = Engine.ClampCooldown(params and params.cooldown or defaults.cooldown),
        requireReady = requireReady and true or false,
        noRepeat = noRepeat and true or false,
        fallbackToSay = fallbackToSay and true or false,
        phrases = phrases,
        macro = {
            name = macroName,
            perCharacter = perChar and true or false,
            castLine = finalCastLine,
            mouseover = mouseover,
        },
    }
end

local defaultCooldownState = {}
local defaultBagState = {}

function Engine.ResetCooldown(key, cooldownState)
    local state = cooldownState or defaultCooldownState
    if key then
        state[key] = nil
    end
end

function Engine.ResetShuffleBag(key, bagState)
    local state = bagState or defaultBagState
    if key then
        state[key] = nil
    end
end

function Engine.ClearAllCooldowns(cooldownState)
    local state = cooldownState or defaultCooldownState
    for k in pairs(state) do
        state[k] = nil
    end
end

local function RandomIndex(randomFn, count)
    local idx = math.floor(randomFn() * count) + 1
    if idx < 1 then
        idx = 1
    elseif idx > count then
        idx = count
    end
    return idx
end

function Engine.PickPhrase(key, validPhrases, noRepeat, randomFn, bagState, dryRun, deferCommit)
    if #validPhrases == 0 then
        return nil
    end
    if #validPhrases == 1 or not noRepeat or dryRun then
        return validPhrases[RandomIndex(randomFn, #validPhrases)], nil
    end

    local bags = bagState or defaultBagState
    local bag = bags[key]
    if not bag then
        bag = { remaining = {}, lastPhrase = nil }
        bags[key] = bag
    end

    -- Keep only entries still present in validPhrases
    local validSet = {}
    for i = 1, #validPhrases do
        validSet[validPhrases[i]] = true
    end
    local filteredRemaining = {}
    for i = 1, #bag.remaining do
        if validSet[bag.remaining[i]] then
            filteredRemaining[#filteredRemaining + 1] = bag.remaining[i]
        end
    end
    bag.remaining = filteredRemaining

    -- Refill shuffle bag when exhausted
    if #bag.remaining == 0 then
        for i = 1, #validPhrases do
            bag.remaining[i] = validPhrases[i]
        end
    end

    -- Avoid picking the immediately previous phrase across reshuffle boundaries
    local candidateIndices = {}
    for i = 1, #bag.remaining do
        if bag.remaining[i] ~= bag.lastPhrase then
            candidateIndices[#candidateIndices + 1] = i
        end
    end

    local chosenBagPos
    if #candidateIndices > 0 then
        chosenBagPos = candidateIndices[RandomIndex(randomFn, #candidateIndices)]
    else
        chosenBagPos = RandomIndex(randomFn, #bag.remaining)
    end

    local phrase = bag.remaining[chosenBagPos]
    local function Commit()
        table.remove(bag.remaining, chosenBagPos)
        bag.lastPhrase = phrase
    end

    if deferCommit then
        return phrase, Commit
    end

    Commit()
    return phrase, nil
end

function Engine.EvaluateTrigger(entry, opts)
    opts = opts or {}

    if type(entry) ~= "table" then
        return { triggered = false, reason = "missing" }
    end

    if entry.enabled == false then
        return { triggered = false, reason = "disabled" }
    end

    local dryRun = opts.dryRun and true or false

    if not dryRun and opts.muted then
        return { triggered = false, reason = "muted" }
    end

    local contextFn = opts.contextFn or (ns.Compat and ns.Compat.GetPlayerContext)
    local context = opts.context or (contextFn and contextFn()) or {}

    if not dryRun and opts.quietZones then
        local mutedByZone, zoneReason = Engine.IsMutedByContext(opts.quietZones, context)
        if mutedByZone then
            return { triggered = false, reason = zoneReason }
        end
    end

    if type(entry.phrases) ~= "table" or #entry.phrases == 0 then
        return { triggered = false, reason = "no_phrases" }
    end

    local resolvedChannel
    if dryRun then
        resolvedChannel = Engine.SanitizeChannel(entry.channel)
    else
        resolvedChannel = Engine.ResolveChannel(entry.channel, context, entry.fallbackToSay)
        if not resolvedChannel then
            return { triggered = false, reason = "not_in_group" }
        end
    end

    local nowFn = opts.nowFn or (ns.Compat and ns.Compat.GetTime) or os.clock
    local randomFn = opts.randomFn or math.random
    local sendFn = opts.sendFn or (ns.Compat and ns.Compat.SendChatMessage)
    local readyFn = opts.readyFn or (ns.Compat and ns.Compat.IsSpellReady)
    local unitNameFn = opts.unitNameFn
    local cooldownState = opts.cooldownState or defaultCooldownState
    local bagState = opts.bagState or defaultBagState

    local now = nowFn()
    local cooldown = Engine.ClampCooldown(entry.cooldown)
    local key = entry.key or Engine.NormalizeKey(entry.spellName)

    if not dryRun and cooldown > 0 and cooldownState[key] ~= nil then
        local elapsed = now - cooldownState[key]
        if elapsed < cooldown then
            return {
                triggered = false,
                reason = "cooldown",
                remaining = cooldown - elapsed,
            }
        end
    end

    if not dryRun and entry.requireReady ~= false and readyFn then
        local effectiveCastLine = (ns.MacroManager and ns.MacroManager.GetEffectiveCastLine and ns.MacroManager.GetEffectiveCastLine(entry))
            or (entry.macro and entry.macro.castLine)
        local effectiveMouseover = (entry.macro and entry.macro.mouseover)
            or Engine.InferMouseoverModeFromCastLine(effectiveCastLine)
            or false
        local ready, readyReason = readyFn(entry.spellName or entry.spellID, {
            spellID = entry.spellID,
            castLine = effectiveCastLine,
            mouseover = effectiveMouseover,
        })
        if not ready then
            return {
                triggered = false,
                reason = readyReason or "not_ready",
            }
        end
    end

    local chance = Engine.ClampChance(entry.chance)
    if chance <= 0 then
        return { triggered = false, reason = "chance_zero", chance = 0 }
    end

    local validPhrases = Engine.GetValidPhrases(entry.phrases)
    if #validPhrases == 0 then
        return { triggered = false, reason = "no_phrases" }
    end

    local roll = 0
    if chance < 100 then
        roll = randomFn() * 100
        if roll >= chance then
            return {
                triggered = false,
                reason = "missed",
                roll = roll,
                chance = chance,
            }
        end
    end

    local candidatePhrases = Engine.FilterResolvablePhrases(validPhrases, entry, unitNameFn)
    local rawPhrase, commitBag = Engine.PickPhrase(key, candidatePhrases, entry.noRepeat ~= false, randomFn, bagState, dryRun, true)
    local phrase = Engine.ExpandTokens(rawPhrase, entry, unitNameFn)

    if not dryRun then
        if sendFn then
            local sent = sendFn(phrase, resolvedChannel)
            if sent == false then
                return {
                    triggered = false,
                    reason = "send_failed",
                    channel = resolvedChannel,
                }
            end
        end
        if commitBag then
            commitBag()
        end
        cooldownState[key] = now
    end

    return {
        triggered = true,
        phrase = phrase,
        channel = resolvedChannel,
        roll = roll,
        chance = chance,
    }
end

return Engine
