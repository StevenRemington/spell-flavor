local addonName, ns = ...
ns = ns or {}

ns.name = addonName or "SpellFlavor"
ns.version = "1.0.0"

local SCHEMA_VERSION = 1

local DEFAULT_DB = {
    schemaVersion = SCHEMA_VERSION,
    defaults = {
        chance = ns.Engine.DEFAULT_CHANCE,
        channel = ns.Engine.DEFAULT_CHANNEL,
        cooldown = ns.Engine.DEFAULT_COOLDOWN,
        perCharacterMacro = true,
    },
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

    -- Normalize loaded entries so older/edited data stays valid
    for key, entry in pairs(SpellFlavorCharDB.spells) do
        if type(entry) == "table" then
            entry.key = entry.key or key
            entry.spellName = entry.spellName or key
            entry.icon = entry.icon or 134400
            if entry.enabled == nil then
                entry.enabled = true
            end
            entry.chance = ns.Engine.ClampChance(entry.chance)
            entry.channel = ns.Engine.SanitizeChannel(entry.channel)
            entry.cooldown = ns.Engine.ClampCooldown(entry.cooldown)
            if type(entry.phrases) ~= "table" then
                entry.phrases = {}
            end
            if type(entry.macro) ~= "table" then
                entry.macro = {
                    name = ns.MacroManager.DefaultMacroName(entry.spellName),
                    perCharacter = SpellFlavorDB.defaults.perCharacterMacro,
                    castLine = ns.MacroManager.DefaultCastLine(entry.spellName),
                }
            else
                entry.macro.name = ns.MacroManager.SanitizeMacroName(entry.macro.name, entry.spellName)
                if entry.macro.perCharacter == nil then
                    entry.macro.perCharacter = true
                end
                if type(entry.macro.castLine) ~= "string" or ns.Engine.Trim(entry.macro.castLine) == "" then
                    entry.macro.castLine = ns.MacroManager.DefaultCastLine(entry.spellName)
                end
            end
        end
    end

    self.db = SpellFlavorDB
    self.charDB = SpellFlavorCharDB
end

function ns:GetSpell(key)
    if not self.charDB or not key then
        return nil
    end
    return self.charDB.spells[key]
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
    local entry = self.charDB.spells[key]
    if not entry then
        return false
    end

    local macroErr = nil
    if deleteMacro then
        local ok, err = ns.MacroManager.DeleteLinkedMacro(entry)
        if not ok and err ~= "Macro not found." then
            macroErr = err
        end
    end

    self.charDB.spells[key] = nil
    ns.Engine.ResetCooldown(key)
    return true, macroErr
end

function ns:TriggerSpell(key)
    local entry = self:GetSpell(key)
    if not entry then
        return nil
    end
    return ns.Engine.EvaluateTrigger(entry)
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

    if forceSpeak then
        local idx = math.random(1, #validPhrases)
        local phrase = validPhrases[idx]
        local label = ns.Engine.CHANNEL_LABELS[entry.channel] or entry.channel
        self:Print(string.format("Preview [%s] (%s): %s", label, entry.spellName, phrase))
        return
    end

    local result = ns.Engine.EvaluateTrigger(entry, { dryRun = true })
    if result.triggered then
        local label = ns.Engine.CHANNEL_LABELS[result.channel] or result.channel
        self:Print(string.format(
            "Test [%s] (%s — rolled %.1f < %g%%): %s",
            label,
            entry.spellName,
            result.roll or 0,
            result.chance or entry.chance,
            result.phrase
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
    self:Print("  /sf <key> — Trigger a configured spell's flavor phrase (used inside macros)")
    self:Print("  /sf test <key> — Simulate a roll locally without sending public chat")
    self:Print("  /sf help — Show this help message")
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
    desc:SetText("Author spell macros with randomized flavor phrases, custom trigger chance, and anti-spam cooldowns. Type /sf or click below to open the editor.")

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
function SpellFlavor_OnAddonCompartmentClick()
    if ns.UI and ns.UI.Toggle then
        ns.UI:Toggle()
    end
end

function SpellFlavor_OnAddonCompartmentEnter(_, menuButtonFrame)
    if _G and _G.GameTooltip then
        _G.GameTooltip:SetOwner(menuButtonFrame, "ANCHOR_LEFT")
        _G.GameTooltip:SetText("SpellFlavor", 1, 1, 1)
        _G.GameTooltip:AddLine("Click to open the SpellFlavor macro editor.", 0.8, 0.8, 0.8)
        _G.GameTooltip:AddLine("Slash command: /sf", 0.5, 0.8, 1)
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

    eventFrame:SetScript("OnEvent", function(_, event, arg1)
        if event == "ADDON_LOADED" and arg1 == ns.name then
            ns:InitDB()
            ns:RegisterSettingsLauncher()

            _G.SLASH_SPELLFLAVOR1 = "/sf"
            _G.SLASH_SPELLFLAVOR2 = "/spellflavor"
            _G.SlashCmdList["SPELLFLAVOR"] = function(msg)
                ns:HandleSlashCommand(msg)
            end
        elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" or event == "UPDATE_MACROS" then
            if ns.UI and ns.UI.RefreshMacroState then
                ns.UI:RefreshMacroState()
            end
        end
    end)
end

return ns
