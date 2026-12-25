local _, ns = ...
ns = ns or {}

local Engine = {}
ns.Engine = Engine

Engine.DEFAULT_CHANCE = 25
Engine.DEFAULT_CHANNEL = "SAY"
Engine.DEFAULT_COOLDOWN = 10
Engine.MAX_PHRASE_BYTES = 255

Engine.VALID_CHANNELS = {
    SAY = true,
    YELL = true,
    EMOTE = true,
}

Engine.CHANNEL_LIST = { "SAY", "YELL", "EMOTE" }

Engine.CHANNEL_LABELS = {
    SAY = "Say (/s)",
    YELL = "Yell (/y)",
    EMOTE = "Emote (/e)",
}

function Engine.Trim(str)
    if type(str) ~= "string" then
        return ""
    end
    return (str:gsub("^%s+", ""):gsub("%s+$", ""))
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

Engine.RESERVED_KEYS = {
    help = true,
    test = true,
}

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

function Engine.ClampChance(chance)
    local n = tonumber(chance)
    if not n or n ~= n then -- nil or NaN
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
    if not n or n ~= n then
        return Engine.DEFAULT_COOLDOWN
    end
    if n < 0 then
        return 0
    end
    return n
end

function Engine.ValidatePhrase(text)
    if type(text) ~= "string" then
        return false, "Phrase must be text."
    end
    -- Strip newlines so chat messages are single-line and safe
    local cleaned = Engine.Trim(text:gsub("[\r\n]+", " "))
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

    local macroName
    if ns.MacroManager and ns.MacroManager.DefaultMacroName then
        macroName = ns.MacroManager.DefaultMacroName(spellName)
    else
        macroName = ("SF: " .. spellName):sub(1, 16)
    end

    local castLine
    if ns.MacroManager and ns.MacroManager.DefaultCastLine then
        castLine = ns.MacroManager.DefaultCastLine(spellName)
    else
        castLine = "/cast " .. spellName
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
        phrases = {},
        macro = {
            name = macroName,
            perCharacter = perChar and true or false,
            castLine = castLine,
        },
    }
end

local defaultCooldownState = {}

function Engine.ResetCooldown(key, cooldownState)
    local state = cooldownState or defaultCooldownState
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

function Engine.EvaluateTrigger(entry, opts)
    opts = opts or {}

    if type(entry) ~= "table" then
        return { triggered = false, reason = "missing" }
    end

    if entry.enabled == false then
        return { triggered = false, reason = "disabled" }
    end

    local validPhrases = Engine.GetValidPhrases(entry.phrases)
    if #validPhrases == 0 then
        return { triggered = false, reason = "no_phrases" }
    end

    local nowFn = opts.nowFn or (ns.Compat and ns.Compat.GetTime) or os.clock
    local randomFn = opts.randomFn or math.random
    local sendFn = opts.sendFn or (ns.Compat and ns.Compat.SendChatMessage)
    local cooldownState = opts.cooldownState or defaultCooldownState
    local dryRun = opts.dryRun and true or false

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

    local chance = Engine.ClampChance(entry.chance)
    if chance <= 0 then
        return { triggered = false, reason = "chance_zero", chance = 0 }
    end

    local roll = nil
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
    else
        roll = 0
    end

    local idx = math.floor(randomFn() * #validPhrases) + 1
    if idx < 1 then
        idx = 1
    elseif idx > #validPhrases then
        idx = #validPhrases
    end

    local phrase = validPhrases[idx]
    local channel = Engine.SanitizeChannel(entry.channel)

    if not dryRun then
        cooldownState[key] = now
        if sendFn then
            sendFn(phrase, channel)
        end
    end

    return {
        triggered = true,
        phrase = phrase,
        channel = channel,
        roll = roll,
        chance = chance,
    }
end

return Engine
