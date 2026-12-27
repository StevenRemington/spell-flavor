local addonName, ns = ...
ns = ns or {}

ns.name = addonName or "SpellFlavor"
ns.version = "2.1.1"

local SCHEMA_VERSION = 2

local DEFAULT_DB = {
    schemaVersion = SCHEMA_VERSION,
    muted = false,
    defaults = {
        chance = ns.Engine.DEFAULT_CHANCE,
        channel = ns.Engine.DEFAULT_CHANNEL,
        cooldown = ns.Engine.DEFAULT_COOLDOWN,
        perCharacterMacro = true,
        requireReady = true,
        noRepeat = true,
        mouseover = false,
    },
    quietZones = {
        raid = false,
        dungeon = false,
        pvp = false,
        city = false,
        stealthed = true,
    },
    minimap = {
        show = true,
        angle = 220,
    },
    presets = {},
    windowPosition = {
        point = "CENTER",
        relativePoint = "CENTER",
        x = 0,
        y = 0,
    },
}

local function ApplyDefaults(target, defaults)
    if type(target) ~= "table" then
        target = {}
    end
    for k, v in pairs(defaults) do
        if type(v) == "table" then
            target[k] = ApplyDefaults(target[k], v)
        elseif target[k] == nil then
            target[k] = v
        end
    end
    return target
end

function ns:Print(msg)
    local prefix = "|cff33ccff[SpellFlavor]|r "
    if _G and _G.DEFAULT_CHAT_FRAME and _G.DEFAULT_CHAT_FRAME.AddMessage then
        _G.DEFAULT_CHAT_FRAME:AddMessage(prefix .. tostring(msg))
    else
        print("[SpellFlavor] " .. tostring(msg))
    end
end

function ns:InitDB()
    SpellFlavorDB = ApplyDefaults(SpellFlavorDB, DEFAULT_DB)
    SpellFlavorDB.schemaVersion = SCHEMA_VERSION

    if type(SpellFlavorCharDB) ~= "table" then
        SpellFlavorCharDB = {}
    end
    SpellFlavorCharDB.schemaVersion = SCHEMA_VERSION
    if type(SpellFlavorCharDB.spells) ~= "table" then
        SpellFlavorCharDB.spells = {}
    end

    -- Normalize loaded spell entries, prune corrupt non-table entries, and migrate v1 cleanly
    local invalidKeys = {}
    for key, entry in pairs(SpellFlavorCharDB.spells) do
        if type(entry) ~= "table" then
            invalidKeys[#invalidKeys + 1] = key
        else
            entry.key = entry.key or key
            entry.spellName = entry.spellName or key
            entry.icon = entry.icon or 134400
            if entry.enabled == nil then
                entry.enabled = true
            end
            entry.chance = ns.Engine.ClampChance(entry.chance)
            entry.channel = ns.Engine.SanitizeChannel(entry.channel)
            entry.cooldown = ns.Engine.ClampCooldown(entry.cooldown)
            if entry.requireReady == nil then
                entry.requireReady = true
            end
            if entry.noRepeat == nil then
                entry.noRepeat = true
            end
            if entry.fallbackToSay == nil then
                entry.fallbackToSay = false
            end
            if type(entry.phrases) ~= "table" then
                entry.phrases = {}
            end
            if type(entry.macro) ~= "table" then
                entry.macro = {
                    name = ns.MacroManager.DefaultMacroName(entry.spellName),
                    perCharacter = SpellFlavorDB.defaults.perCharacterMacro,
                    castLine = ns.MacroManager.DefaultCastLine(entry.spellName),
                    mouseover = false,
                }
            else
                entry.macro.name = ns.MacroManager.SanitizeMacroName(entry.macro.name, entry.spellName)
                if entry.macro.perCharacter == nil then
                    entry.macro.perCharacter = true
                end
                if type(entry.macro.castLine) ~= "string" or ns.Engine.Trim(entry.macro.castLine) == "" then
                    entry.macro.castLine = ns.MacroManager.DefaultCastLine(entry.spellName)
                end
                entry.macro.mouseover = ns.MacroManager.NormalizeMouseoverMode(entry.macro.mouseover)
            end
        end
    end
    for i = 1, #invalidKeys do
        SpellFlavorCharDB.spells[invalidKeys[i]] = nil
    end

    self.db = SpellFlavorDB
    self.charDB = SpellFlavorCharDB
end

function ns:IsMuted()
    return self.db and self.db.muted and true or false
end

function ns:SetMuted(val, silent)
    if not self.db then return end
    self.db.muted = val and true or false
    if not silent then
        if self.db.muted then
            self:Print("Global mute |cffff5555ENABLED|r — flavor phrases are silenced.")
        else
            self:Print("Global mute |cff44dd66DISABLED|r — flavor phrases are active.")
        end
    end
    if self.UI and self.UI.RefreshHeaderState then
        self.UI:RefreshHeaderState()
    end
    if self.MinimapButton and self.MinimapButton.Refresh then
        self.MinimapButton:Refresh()
    end
end

function ns:ToggleMute(silent)
    self:SetMuted(not self:IsMuted(), silent)
end

function ns:GetSpell(key)
    if not self.charDB or type(key) ~= "string" then
        return nil
    end
    return self.charDB.spells[key] or self.charDB.spells[key:lower()]
end

function ns:GetSpellCount()
    if not (self.charDB and self.charDB.spells) then
        return 0
    end
    local count = 0
    for _ in pairs(self.charDB.spells) do
        count = count + 1
    end
    return count
end

function ns:GetSortedSpells()
    local list = {}
    if not self.charDB then
        return list
    end
    for _, entry in pairs(self.charDB.spells) do
        list[#list + 1] = entry
    end
    table.sort(list, function(a, b)
        local an = (a.spellName or ""):lower()
        local bn = (b.spellName or ""):lower()
        if an == bn then
            return (a.key or "") < (b.key or "")
        end
        return an < bn
    end)
    return list
end

function ns:AddSpell(spellInfo)
    if not self.charDB then
        return nil, "Addon not initialized."
    end
    local entry, err = ns.Engine.CreateSpellEntry(spellInfo, self.charDB.spells, self.db and self.db.defaults)
    if not entry then
        return nil, err
    end
    self.charDB.spells[entry.key] = entry
    return entry
end

function ns:RemoveSpell(key, deleteMacro)
    if not self.charDB or not key then
        return false
    end
    local entry = self:GetSpell(key)
    if not entry then
        return false
    end
    local canonicalKey = entry.key or key

    local macroErr = nil
    if deleteMacro then
        local ok, err = ns.MacroManager.DeleteLinkedMacro(entry)
        if not ok and err ~= "Macro not found." then
            macroErr = err
        end
    end

    self.charDB.spells[canonicalKey] = nil
    ns.Engine.ResetCooldown(canonicalKey)
    ns.Engine.ResetShuffleBag(canonicalKey)
    return true, macroErr
end

-- Cross-character account-wide presets
function ns:GetSortedPresets()
    local list = {}
    if not (self.db and self.db.presets) then
        return list
    end
    for name, preset in pairs(self.db.presets) do
        list[#list + 1] = { name = name, data = preset }
    end
    table.sort(list, function(a, b)
        return a.name:lower() < b.name:lower()
    end)
    return list
end

function ns:SavePreset(presetName, entry)
    if not (self.db and entry) then
        return false, "Nothing to save."
    end
    local cleanName = ns.Engine.Trim(presetName or "")
    if cleanName == "" then
        return false, "Preset name cannot be empty."
    end

    local phrases = ns.Engine.GetValidPhrases(entry.phrases)
    self.db.presets[cleanName] = {
        name = cleanName,
        spellName = entry.spellName,
        chance = ns.Engine.ClampChance(entry.chance),
        channel = ns.Engine.SanitizeChannel(entry.channel),
        cooldown = ns.Engine.ClampCooldown(entry.cooldown),
        requireReady = entry.requireReady ~= false,
        noRepeat = entry.noRepeat ~= false,
        fallbackToSay = entry.fallbackToSay and true or false,
        phrases = phrases,
    }
    return true
end

function ns:ApplyPresetToSpell(presetName, entry, appendPhrases)
    if not (self.db and self.db.presets and entry) then
        return false, "Invalid preset or spell."
    end
    local preset = self.db.presets[presetName]
    if not preset then
        return false, "Preset not found."
    end

    local copy = ns.Engine.GetValidPhrases(preset.phrases)
    if appendPhrases then
        for i = 1, #copy do
            entry.phrases[#entry.phrases + 1] = copy[i]
        end
    else
        entry.chance = ns.Engine.ClampChance(preset.chance)
        entry.channel = ns.Engine.SanitizeChannel(preset.channel)
        entry.cooldown = ns.Engine.ClampCooldown(preset.cooldown)
        entry.requireReady = preset.requireReady ~= false
        entry.noRepeat = preset.noRepeat ~= false
        entry.fallbackToSay = preset.fallbackToSay and true or false
        entry.phrases = copy
    end
    ns.Engine.ResetShuffleBag(entry.key)
    return true
end

function ns:DeletePreset(presetName)
    if self.db and self.db.presets and presetName then
        self.db.presets[presetName] = nil
        return true
    end
    return false
end

-- Import parsed spells into current character (updates matching spellName or adds new)
function ns:ImportSpells(payloads, replaceMatching)
    if not self.charDB or type(payloads) ~= "table" then
        return 0, 0
    end

    local byLowerName = {}
    for _, existing in pairs(self.charDB.spells) do
        byLowerName[(existing.spellName or ""):lower()] = existing
    end

    local imported = 0
    local updated = 0
    local firstKey = nil

    for i = 1, #payloads do
        local p = payloads[i]
        local lower = (p.spellName or ""):lower()
        local existing = replaceMatching and byLowerName[lower] or nil
        if existing then
            existing.chance = ns.Engine.ClampChance(p.chance)
            existing.channel = ns.Engine.SanitizeChannel(p.channel)
            existing.cooldown = ns.Engine.ClampCooldown(p.cooldown)
            existing.requireReady = p.requireReady ~= false
            existing.noRepeat = p.noRepeat ~= false
            existing.fallbackToSay = p.fallbackToSay and true or false
            existing.phrases = ns.Engine.GetValidPhrases(p.phrases)
            if p.castLine and ns.Engine.Trim(p.castLine) ~= "" then
                existing.macro.castLine = ns.Engine.Trim(p.castLine)
            end
            if p.mouseover ~= nil then
                existing.macro.mouseover = ns.MacroManager.NormalizeMouseoverMode(p.mouseover)
            end
            ns.Engine.ResetShuffleBag(existing.key)
            updated = updated + 1
            firstKey = firstKey or existing.key
        else
            local info = ns.Compat.GetSpellInfo(p.spellName)
            p.spellID = (info and info.spellID) or p.spellID
            p.icon = (info and info.icon) or p.icon or 134400
            local created = self:AddSpell(p)
            if created then
                imported = imported + 1
                firstKey = firstKey or created.key
            end
        end
    end

    return imported, updated, firstKey
end

function ns:SyncAllMacros()
    self.isSyncingMacros = true
    local callOk, ok, summary = pcall(ns.MacroManager.SyncAllMacros, self:GetSortedSpells())
    self.isSyncingMacros = false
    if not callOk then
        return false, {
            error = tostring(ok),
            created = 0,
            updated = 0,
            alreadySynced = 0,
            failed = {},
        }
    end
    return ok, summary
end

function ns:SetAllSpellsMouseover(enable)
    if not self.charDB then
        return 0, 0, 0
    end
    local changed = 0
    local total = 0
    local skipped = 0
    for _, entry in pairs(self.charDB.spells) do
        if type(entry) == "table" and type(entry.macro) == "table" then
            total = total + 1
            if enable then
                if not entry.macro.mouseover then
                    local hasRange = ns.Compat and ns.Compat.SpellHasRange and ns.Compat.SpellHasRange(entry.spellName)
                    if hasRange == false then
                        skipped = skipped + 1
                    else
                        entry.macro.mouseover = ns.MacroManager.DetectDefaultMouseoverMode(entry.spellName)
                        changed = changed + 1
                    end
                end
            else
                if entry.macro.mouseover then
                    entry.macro.mouseover = false
                    changed = changed + 1
                end
            end
        end
    end
    return changed, total, skipped
end

function ns:TriggerSpell(key)
    local entry = self:GetSpell(key)
    if not entry then
        return nil
    end
    return ns.Engine.EvaluateTrigger(entry, {
        muted = self:IsMuted(),
        quietZones = self.db and self.db.quietZones,
    })
end

function ns:TestSpell(key, forceSpeak)
    local entry = self:GetSpell(key)
    if not entry then
        self:Print("Unknown spell key: " .. tostring(key))
        return
    end

    local validPhrases = ns.Engine.GetValidPhrases(entry.phrases)
    if #validPhrases == 0 then
        self:Print(string.format("%s has no flavor phrases configured yet.", entry.spellName))
        return
    end

    local note = ""
    if self:IsMuted() then
        note = " |cffff6666(Note: Global Mute is ON)|r"
    elseif self.db and self.db.quietZones then
        local ctx = ns.Compat.GetPlayerContext()
        local zoneMuted, zoneReason = ns.Engine.IsMutedByContext(self.db.quietZones, ctx)
        if zoneMuted then
            note = string.format(" |cffffcc44(Note: silenced here by %s)|r", tostring(zoneReason))
        end
    end

    if forceSpeak then
        local idx = math.random(1, #validPhrases)
        local phrase = ns.Engine.ExpandTokens(validPhrases[idx], entry)
        local label = ns.Engine.CHANNEL_LABELS[entry.channel] or entry.channel
        self:Print(string.format("Preview [%s] (%s): %s%s", label, entry.spellName, phrase, note))
        return
    end

    local result = ns.Engine.EvaluateTrigger(entry, { dryRun = true })
    if result.triggered then
        local label = ns.Engine.CHANNEL_LABELS[result.channel] or result.channel
        self:Print(string.format(
            "Test [%s] (%s — rolled %.1f < %g%%): %s%s",
            label,
            entry.spellName,
            result.roll or 0,
            result.chance or entry.chance,
            result.phrase,
            note
        ))
    else
        local reasonText = result.reason
        if result.reason == "missed" then
            reasonText = string.format("rolled %.1f >= %g%%", result.roll or 0, result.chance or entry.chance)
        elseif result.reason == "disabled" then
            reasonText = "spell is disabled"
        elseif result.reason == "chance_zero" then
            reasonText = "chance is 0%"
        end
        self:Print(string.format("Test (%s): no phrase spoken (%s).", entry.spellName, reasonText))
    end
end

function ns:PrintHelp()
    self:Print("Commands:")
    self:Print("  /sf — Open or close the SpellFlavor window")
    self:Print("  /sf mute | unmute — Toggle or set global mute")
    self:Print("  /sf sync — Sync all configured spell macros")
    self:Print("  /sf mouseover on | off — Enable or disable Mouseover Cast on all spells")
    self:Print("  /sf minimap — Show or hide the minimap button")
    self:Print("  /sf test <key> — Simulate a roll locally without sending public chat")
    self:Print("  /sf <key> — Trigger a configured spell's flavor phrase (used inside macros)")
end

function ns:HandleSlashCommand(msg)
    local trimmed = ns.Engine.Trim(msg or "")
    if trimmed == "" then
        if self.UI and self.UI.Toggle then
            self.UI:Toggle()
        end
        return
    end

    local cmd, rest = trimmed:match("^(%S+)%s*(.*)$")
    local lowerCmd = (cmd or ""):lower()

    if lowerCmd == "help" or lowerCmd == "?" then
        self:PrintHelp()
    elseif lowerCmd == "mute" then
        local arg = ns.Engine.Trim(rest or ""):lower()
        if arg == "on" then
            self:SetMuted(true)
        elseif arg == "off" then
            self:SetMuted(false)
        else
            self:ToggleMute()
        end
    elseif lowerCmd == "unmute" then
        self:SetMuted(false)
    elseif lowerCmd == "minimap" then
        if self.db and self.db.minimap then
            self.db.minimap.show = not self.db.minimap.show
            if self.MinimapButton and self.MinimapButton.Refresh then
                self.MinimapButton:Refresh()
            end
            self:Print("Minimap button " .. (self.db.minimap.show and "shown." or "hidden."))
        end
    elseif lowerCmd == "sync" then
        local ok, summary = self:SyncAllMacros()
        if not ok then
            self:Print(summary.error or "Failed to sync macros.")
        else
            self:Print(string.format(
                "Sync complete: %d created, %d updated, %d already up to date%s.",
                summary.created,
                summary.updated,
                summary.alreadySynced,
                (#summary.failed > 0) and (", " .. #summary.failed .. " failed") or ""
            ))
            if self.UI and self.UI.RefreshMacroState then
                self.UI:RefreshMacroState()
            end
        end
    elseif lowerCmd == "mouseover" then
        local arg = ns.Engine.Trim(rest or ""):lower()
        if arg == "on" or arg == "all" or arg == "enable" then
            local changed, total, skipped = self:SetAllSpellsMouseover(true)
            local skipNote = (skipped and skipped > 0) and string.format(" (skipped %d self/AoE)", skipped) or ""
            self:Print(string.format("Enabled Mouseover Cast on %d of %d spells%s. Run /sf sync or click 'Sync All Macros' to update WoW macros.", changed, total, skipNote))
            if self.UI and self.UI.RefreshAll then
                self.UI:RefreshAll()
            end
        elseif arg == "off" or arg == "disable" then
            local changed, total = self:SetAllSpellsMouseover(false)
            self:Print(string.format("Disabled Mouseover Cast on %d of %d spells. Run /sf sync or click 'Sync All Macros' to update WoW macros.", changed, total))
            if self.UI and self.UI.RefreshAll then
                self.UI:RefreshAll()
            end
        else
            self:Print("Usage: /sf mouseover on | off")
        end
    elseif lowerCmd == "test" then
        local key = ns.Engine.Trim(rest or "")
        if key == "" then
            self:Print("Usage: /sf test <key>")
        else
            self:TestSpell(key, false)
        end
    else
        -- Fast path: macro invocation `/sf <key>`
        self:TriggerSpell(trimmed)
    end
end

function ns:RegisterSettingsLauncher()
    if not (_G and _G.CreateFrame) then
        return
    end
    local panel = _G.CreateFrame("Frame")
    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("SpellFlavor")

    local desc = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    desc:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    desc:SetWidth(520)
    desc:SetJustifyH("LEFT")
    desc:SetText("Author spell macros with randomized flavor phrases, quiet zone filters, presets, and anti-spam cooldowns. Type /sf or click below to open the editor.")

    local openBtn = _G.CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    openBtn:SetSize(180, 28)
    openBtn:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -16)
    openBtn:SetText("Open SpellFlavor")
    openBtn:SetScript("OnClick", function()
        if ns.UI and ns.UI.Show then
            ns.UI:Show()
        end
    end)

    ns.Compat.RegisterSettingsPanel(panel, "SpellFlavor")
end

-- AddOn Compartment callbacks (global functions referenced in SpellFlavor.toc)
function SpellFlavor_OnAddonCompartmentClick(_, buttonName)
    if buttonName == "RightButton" then
        ns:ToggleMute()
    elseif ns.UI and ns.UI.Toggle then
        ns.UI:Toggle()
    end
end

function SpellFlavor_OnAddonCompartmentEnter(_, menuButtonFrame)
    if _G and _G.GameTooltip then
        _G.GameTooltip:SetOwner(menuButtonFrame, "ANCHOR_LEFT")
        _G.GameTooltip:SetText("SpellFlavor", 1, 1, 1)
        _G.GameTooltip:AddLine("Left-click: Open editor", 0.85, 0.85, 0.85)
        _G.GameTooltip:AddLine("Right-click: Toggle global mute", 0.85, 0.85, 0.85)
        if ns:IsMuted() then
            _G.GameTooltip:AddLine("Status: MUTED", 1, 0.35, 0.35)
        else
            _G.GameTooltip:AddLine("Status: Active", 0.35, 1, 0.45)
        end
        _G.GameTooltip:Show()
    end
end

function SpellFlavor_OnAddonCompartmentLeave()
    if _G and _G.GameTooltip then
        _G.GameTooltip:Hide()
    end
end

-- Event bootstrap (only runs inside WoW client)
if _G and _G.CreateFrame then
    local eventFrame = _G.CreateFrame("Frame")
    eventFrame:RegisterEvent("ADDON_LOADED")
    eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
    eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
    eventFrame:RegisterEvent("UPDATE_MACROS")

    eventFrame:SetScript("OnEvent", function(selfFrame, event, arg1)
        if event == "ADDON_LOADED" and arg1 == ns.name then
            selfFrame:UnregisterEvent("ADDON_LOADED")
            ns:InitDB()
            ns:RegisterSettingsLauncher()
            if ns.MinimapButton and ns.MinimapButton.Init then
                ns.MinimapButton:Init()
            end

            _G.SLASH_SPELLFLAVOR1 = "/sf"
            _G.SLASH_SPELLFLAVOR2 = "/spellflavor"
            _G.SlashCmdList["SPELLFLAVOR"] = function(msg)
                ns:HandleSlashCommand(msg)
            end
        elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" or event == "UPDATE_MACROS" then
            if event == "UPDATE_MACROS" and ns.isSyncingMacros then
                return
            end
            if ns.UI and ns.UI.RefreshMacroState then
                ns.UI:RefreshMacroState()
            end
        end
    end)
end

return ns
