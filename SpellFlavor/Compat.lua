local _, ns = ...
ns = ns or {}

local Compat = {}
ns.Compat = Compat

local DEFAULT_ICON = 134400 -- INV_Misc_QuestionMark
local SPELL_QUEUE_GRACE = 0.2 -- seconds

local function IsSecret(val)
    if _G and _G.issecretvalue then
        return _G.issecretvalue(val) and true or false
    end
    return false
end

function Compat.GetTime()
    if _G and _G.GetTime then
        return _G.GetTime()
    end
    return os.clock()
end

function Compat.InCombatLockdown()
    if _G and _G.InCombatLockdown then
        return _G.InCombatLockdown() and true or false
    end
    return false
end

function Compat.GetBackdropTemplate()
    if _G and _G.BackdropTemplateMixin then
        return "BackdropTemplate"
    end
    return nil
end

function Compat.GetSpellInfo(spellIDOrName)
    if not spellIDOrName then
        return nil
    end

    if _G and _G.C_Spell and _G.C_Spell.GetSpellInfo then
        local ok, info = pcall(_G.C_Spell.GetSpellInfo, spellIDOrName)
        if ok and info and info.name then
            return {
                name = info.name,
                icon = info.iconID or DEFAULT_ICON,
                spellID = info.spellID,
            }
        end
        return nil
    end

    if _G and _G.GetSpellInfo then
        local name, _, icon, _, _, _, spellID = _G.GetSpellInfo(spellIDOrName)
        if name then
            return {
                name = name,
                icon = icon or DEFAULT_ICON,
                spellID = spellID,
            }
        end
    end

    return nil
end

function Compat.IsSpellPassive(spellID, slot, bookType)
    if _G and _G.C_Spell and _G.C_Spell.IsSpellPassive and spellID then
        local ok, res = pcall(_G.C_Spell.IsSpellPassive, spellID)
        return ok and res and true or false
    end
    if _G and _G.IsPassiveSpell then
        if slot and bookType then
            return _G.IsPassiveSpell(slot, bookType) and true or false
        end
        if spellID then
            return _G.IsPassiveSpell(spellID) and true or false
        end
    end
    return false
end

local function CastLineHasStopCasting(castLine)
    if type(castLine) ~= "string" then
        return false
    end
    local lower = castLine:lower()
    return (lower:find("/stopcasting", 1, true) ~= nil)
        or (lower:find("/stopchanneling", 1, true) ~= nil)
end

local function CastLineHasNonTargetUnit(castLine)
    if type(castLine) ~= "string" then
        return false
    end
    local lower = castLine:lower()
    if lower:find("target=", 1, true) then
        return true
    end
    for unit in lower:gmatch("@([a-z0-9_]+)") do
        if unit ~= "target" then
            return true
        end
    end
    return false
end

local function CheckSpellInRange(query, unit)
    if _G and _G.C_Spell and _G.C_Spell.IsSpellInRange then
        local ok, inRange = pcall(_G.C_Spell.IsSpellInRange, query, unit)
        if ok and not IsSecret(inRange) and (inRange == false or inRange == 0) then
            return false
        end
    elseif _G and _G.IsSpellInRange and type(query) == "string" then
        local ok, inRange = pcall(_G.IsSpellInRange, query, unit)
        if ok and not IsSecret(inRange) and (inRange == 0 or inRange == false) then
            return false
        end
    end
    return true
end

function Compat.SpellHasRange(spellNameOrID)
    if not spellNameOrID then
        return nil
    end
    if _G and _G.C_Spell and _G.C_Spell.SpellHasRange then
        local ok, hasRange = pcall(_G.C_Spell.SpellHasRange, spellNameOrID)
        if ok and not IsSecret(hasRange) and hasRange ~= nil then
            return hasRange and true or false
        end
    elseif _G and _G.SpellHasRange then
        local ok, hasRange = pcall(_G.SpellHasRange, spellNameOrID)
        if ok and not IsSecret(hasRange) and hasRange ~= nil then
            return hasRange and true or false
        end
    end
    return nil
end

-- Returns: isReady (boolean), reason (string|nil)
function Compat.IsSpellReady(spellNameOrID, opts)
    if not spellNameOrID then
        return true, nil
    end
    opts = opts or {}
    local castLine = opts.castLine
    local query = spellNameOrID
    local now = Compat.GetTime()

    -- Check if player is currently casting or channeling (respecting spell-queue grace & /stopcasting)
    if not CastLineHasStopCasting(castLine) then
        if _G and _G.UnitCastingInfo then
            local ok, castName, _, _, _, endTimeMS = pcall(_G.UnitCastingInfo, "player")
            if ok and castName and not IsSecret(castName) then
                if type(endTimeMS) == "number" and not IsSecret(endTimeMS) then
                    if ((endTimeMS / 1000) - now) > SPELL_QUEUE_GRACE then
                        return false, "casting"
                    end
                else
                    return false, "casting"
                end
            end
        end
        if _G and _G.UnitChannelInfo then
            local ok, chanName, _, _, _, endTimeMS = pcall(_G.UnitChannelInfo, "player")
            if ok and chanName and not IsSecret(chanName) then
                if type(endTimeMS) == "number" and not IsSecret(endTimeMS) then
                    if ((endTimeMS / 1000) - now) > SPELL_QUEUE_GRACE then
                        return false, "channeling"
                    end
                else
                    return false, "channeling"
                end
            end
        end
    end

    -- Check usability (mana/rage/energy, form, etc.)
    if _G and _G.C_Spell and _G.C_Spell.IsSpellUsable then
        local ok, usable, noMana = pcall(_G.C_Spell.IsSpellUsable, query)
        if ok and not IsSecret(usable) and usable == false then
            local oom = (not IsSecret(noMana)) and noMana
            return false, oom and "no_resource" or "unusable"
        end
    elseif _G and _G.IsUsableSpell then
        local ok, usable, noMana = pcall(_G.IsUsableSpell, query)
        if ok and not IsSecret(usable) and usable == false then
            local oom = (not IsSecret(noMana)) and noMana
            return false, oom and "no_resource" or "unusable"
        end
    end

    -- Check unit validity & range against the actual unit the macro will cast on
    local moMode = type(opts.mouseover) == "string" and opts.mouseover or nil
    if not moMode and ns.Engine and ns.Engine.InferMouseoverModeFromCastLine then
        moMode = ns.Engine.InferMouseoverModeFromCastLine(castLine)
    end
    if moMode then
        if Compat.UnitMatchesMode("mouseover", moMode) then
            if not CheckSpellInRange(query, "mouseover") then
                return false, "out_of_range"
            end
        elseif moMode == "harm" or moMode == "dead" then
            if Compat.UnitMatchesMode("target", moMode) then
                if not CheckSpellInRange(query, "target") then
                    return false, "out_of_range"
                end
            elseif Compat.SpellHasRange(query) == true then
                return false, "no_target"
            end
        elseif moMode == "help" then
            if Compat.UnitMatchesMode("target", "help") then
                if not CheckSpellInRange(query, "target") then
                    return false, "out_of_range"
                end
            end
            -- Otherwise Auto Self-Cast targets "player" (always in range)
        else
            -- "any": check target range if a living target exists
            if Compat.UnitMatchesMode("target", "any") then
                if not CheckSpellInRange(query, "target") then
                    return false, "out_of_range"
                end
            end
        end
    elseif not opts.mouseover and not CastLineHasNonTargetUnit(castLine) then
        if not CheckSpellInRange(query, "target") then
            return false, "out_of_range"
        end
        if Compat.SpellHasRange(query) == true and Compat.GetSpellTargetKind(query) == "harm" then
            if _G and _G.UnitExists and not Compat.UnitMatchesMode("target", "harm") then
                return false, "no_target"
            end
        end
    end

    -- Check cooldown (including GCD and paused-cooldown active buffs)
    local start, duration, isEnabled
    if _G and _G.C_Spell and _G.C_Spell.GetSpellCooldown then
        local ok, cd = pcall(_G.C_Spell.GetSpellCooldown, query)
        if ok and type(cd) == "table" and not IsSecret(cd.startTime) and not IsSecret(cd.duration) then
            start = cd.startTime
            duration = cd.duration
            if not IsSecret(cd.isEnabled) then
                isEnabled = cd.isEnabled
            end
        end
    elseif _G and _G.GetSpellCooldown then
        local ok, s, d, e = pcall(_G.GetSpellCooldown, query)
        if ok and not IsSecret(s) and not IsSecret(d) then
            start = s
            duration = d
            if not IsSecret(e) then
                isEnabled = (e ~= 0)
            end
        end
    end

    if isEnabled == false then
        return false, "spell_cooldown"
    end

    if start and duration and start > 0 and duration > 0 then
        local remaining = (start + duration) - now
        if remaining > SPELL_QUEUE_GRACE then
            return false, "spell_cooldown"
        end
    end

    return true, nil
end

function Compat.GetUnitName(unit)
    if not (_G and _G.UnitName) then
        return nil
    end
    local ok, name = pcall(_G.UnitName, unit)
    if ok and not IsSecret(name) and type(name) == "string" and name ~= "" then
        return name
    end
    return nil
end

function Compat.IsSpellHelpful(spellNameOrID)
    if not spellNameOrID then
        return false
    end
    if _G and _G.C_Spell and _G.C_Spell.IsSpellHelpful then
        local ok, val = pcall(_G.C_Spell.IsSpellHelpful, spellNameOrID)
        return ok and not IsSecret(val) and val and true or false
    elseif _G and _G.IsHelpfulSpell then
        local ok, val = pcall(_G.IsHelpfulSpell, spellNameOrID)
        return ok and not IsSecret(val) and val and true or false
    end
    return false
end

function Compat.IsSpellHarmful(spellNameOrID)
    if not spellNameOrID then
        return false
    end
    if _G and _G.C_Spell and _G.C_Spell.IsSpellHarmful then
        local ok, val = pcall(_G.C_Spell.IsSpellHarmful, spellNameOrID)
        return ok and not IsSecret(val) and val and true or false
    elseif _G and _G.IsHarmfulSpell then
        local ok, val = pcall(_G.IsHarmfulSpell, spellNameOrID)
        return ok and not IsSecret(val) and val and true or false
    end
    return false
end

-- Detects whether a spell is helpful ("help"), harmful ("harm"), or dual-use/unknown ("any")
function Compat.GetSpellTargetKind(spellNameOrID)
    if not spellNameOrID then
        return "any"
    end
    local isHelpful = Compat.IsSpellHelpful(spellNameOrID)
    local isHarmful = Compat.IsSpellHarmful(spellNameOrID)

    if isHelpful and not isHarmful then
        return "help"
    elseif isHarmful and not isHelpful then
        return "harm"
    end
    return "any"
end

-- Returns true if `unit` exists and satisfies the macro conditional mode ("help", "harm", "dead", "any"),
-- independent of whether UnitName(unit) is a secret value.
function Compat.UnitMatchesMode(unit, mode)
    if not (_G and unit) then
        return false
    end
    if _G.UnitExists then
        local ok, exists = pcall(_G.UnitExists, unit)
        if not ok or IsSecret(exists) or not exists then
            return false
        end
    elseif not Compat.GetUnitName(unit) then
        return false
    end

    local isDead = false
    if _G.UnitIsDeadOrGhost then
        local ok, dead = pcall(_G.UnitIsDeadOrGhost, unit)
        if ok and not IsSecret(dead) and dead then
            isDead = true
        end
    elseif _G.UnitIsDead then
        local ok, dead = pcall(_G.UnitIsDead, unit)
        if ok and not IsSecret(dead) and dead then
            isDead = true
        end
    end

    local function IsFriendlyUnit()
        if _G.UnitIsFriend then
            local ok, isFriend = pcall(_G.UnitIsFriend, "player", unit)
            if ok and not IsSecret(isFriend) then
                return isFriend and true or false
            end
        end
        if _G.UnitCanAssist then
            local ok, canAssist = pcall(_G.UnitCanAssist, "player", unit)
            if ok and not IsSecret(canAssist) then
                return canAssist and true or false
            end
        end
        return true
    end

    local function IsHelpfulUnit()
        if _G.UnitCanAssist then
            local ok, canAssist = pcall(_G.UnitCanAssist, "player", unit)
            if ok and not IsSecret(canAssist) then
                return canAssist and true or false
            end
        end
        return IsFriendlyUnit()
    end

    local function IsHarmfulUnit()
        if _G.UnitCanAttack then
            local ok, canAttack = pcall(_G.UnitCanAttack, "player", unit)
            if ok and not IsSecret(canAttack) then
                return canAttack and true or false
            end
        end
        return true
    end

    if mode == "dead" then
        -- Use UnitIsFriend rather than UnitCanAssist, since UnitCanAssist returns false on dead/ghost allies
        if not isDead or not IsFriendlyUnit() then
            return false
        end
    elseif mode == "help" then
        if isDead or not IsHelpfulUnit() then
            return false
        end
    elseif mode == "harm" then
        if isDead or not IsHarmfulUnit() then
            return false
        end
    else
        -- "any" or unspecified: living unit
        if isDead then
            return false
        end
    end

    return true
end

-- Resolves unit name only when the unit satisfies the macro conditional mode ("help", "harm", "dead", "any")
function Compat.GetUnitNameForMode(unit, mode)
    if not Compat.UnitMatchesMode(unit, mode) then
        return nil
    end
    return Compat.GetUnitName(unit)
end

-- Resolves "mouseover" unit name only when the unit satisfies the macro conditional mode
function Compat.GetMouseoverTargetName(mode)
    return Compat.GetUnitNameForMode("mouseover", mode)
end

function Compat.GetPlayerContext()
    local instanceType = "none"
    if _G and _G.IsInInstance then
        local ok, _, iType = pcall(_G.IsInInstance)
        if ok and type(iType) == "string" then
            instanceType = iType
        end
    end

    local isResting = false
    if _G and _G.IsResting then
        local ok, val = pcall(_G.IsResting)
        isResting = ok and val and true or false
    end

    local isStealthed = false
    if _G and _G.IsStealthed then
        local ok, val = pcall(_G.IsStealthed)
        isStealthed = ok and val and true or false
    end

    local inRaid = false
    if _G and _G.IsInRaid then
        local ok, val = pcall(_G.IsInRaid)
        inRaid = ok and val and true or false
    end

    local inGroup = false
    if _G and _G.IsInGroup then
        local ok, val = pcall(_G.IsInGroup)
        inGroup = ok and val and true or false
    end

    local inInstanceGroup = false
    if _G and _G.IsInGroup and _G.LE_PARTY_CATEGORY_INSTANCE then
        local ok, val = pcall(_G.IsInGroup, _G.LE_PARTY_CATEGORY_INSTANCE)
        inInstanceGroup = ok and val and true or false
    end

    return {
        instanceType = instanceType,
        isResting = isResting,
        isStealthed = isStealthed,
        inRaid = inRaid,
        inGroup = inGroup,
        inInstanceGroup = inInstanceGroup,
    }
end

function Compat.SendChatMessage(message, channel)
    if type(message) ~= "string" then
        return false
    end
    if ns.Engine and ns.Engine.SanitizeChatText then
        message = ns.Engine.SanitizeChatText(message)
    end
    if message == "" then
        return false
    end

    local sendFn = (_G and _G.C_ChatInfo and _G.C_ChatInfo.SendChatMessage)
        or (_G and _G.SendChatMessage)
    if not sendFn then
        return false
    end

    local ok = pcall(sendFn, message, channel)
    return ok
end

function Compat.GetMaxMacros()
    local maxAccount = (_G and _G.MAX_ACCOUNT_MACROS) or 120
    local maxCharacter = (_G and _G.MAX_CHARACTER_MACROS) or 18
    return maxAccount, maxCharacter
end

function Compat.GetNumMacros()
    if _G and _G.GetNumMacros then
        return _G.GetNumMacros()
    end
    return 0, 0
end

function Compat.GetMacroInfo(index)
    if _G and _G.GetMacroInfo then
        return _G.GetMacroInfo(index)
    end
    return nil
end

function Compat.CreateMacro(name, icon, body, perCharacter)
    if _G and _G.CreateMacro then
        return _G.CreateMacro(name, icon, body, perCharacter)
    end
    return nil
end

function Compat.EditMacro(index, name, icon, body)
    if _G and _G.EditMacro then
        return _G.EditMacro(index, name, icon, body)
    end
    return nil
end

function Compat.DeleteMacro(index)
    if _G and _G.DeleteMacro then
        _G.DeleteMacro(index)
        return true
    end
    return false
end

function Compat.PickupMacro(index)
    if _G and _G.PickupMacro then
        _G.PickupMacro(index)
        return true
    end
    return false
end

function Compat.RegisterSettingsPanel(panel, title)
    if _G and _G.Settings and _G.Settings.RegisterCanvasLayoutCategory then
        local category = _G.Settings.RegisterCanvasLayoutCategory(panel, title)
        _G.Settings.RegisterAddOnCategory(category)
        return category
    elseif _G and _G.InterfaceOptions_AddCategory then
        panel.name = title
        _G.InterfaceOptions_AddCategory(panel)
        return panel
    end
    return nil
end

local function AddFlyoutSpells(flyoutID, byName)
    if not (_G and _G.GetFlyoutInfo and _G.GetFlyoutSlotInfo) then
        return
    end
    local _, _, numSlots, isKnown = _G.GetFlyoutInfo(flyoutID)
    if not isKnown or not numSlots then
        return
    end
    for slot = 1, numSlots do
        local spellID, _, slotKnown, spellName = _G.GetFlyoutSlotInfo(flyoutID, slot)
        if slotKnown and spellID then
            local info = Compat.GetSpellInfo(spellID)
            local name = (info and info.name) or spellName
            if name and name ~= "" and not Compat.IsSpellPassive(spellID) then
                byName[name] = {
                    name = name,
                    spellID = spellID,
                    icon = (info and info.icon) or DEFAULT_ICON,
                }
            end
        end
    end
end

function Compat.GetPlayerSpellbookSpells()
    local byName = {}

    -- Retail / Modern Engine SpellBook API
    if _G and _G.C_SpellBook and _G.C_SpellBook.GetNumSpellBookSkillLines then
        local playerBank = _G.Enum and _G.Enum.SpellBookSpellBank and _G.Enum.SpellBookSpellBank.Player or 0
        local spellTypeEnum = _G.Enum and _G.Enum.SpellBookItemType or {}
        local numLines = _G.C_SpellBook.GetNumSpellBookSkillLines() or 0

        for i = 1, numLines do
            local line = _G.C_SpellBook.GetSpellBookSkillLineInfo(i)
            if line and not line.isGuild and not line.offSpecID and not line.shouldHide then
                local offset = line.itemIndexOffset or 0
                local count = line.numSpellBookItems or 0
                for slot = offset + 1, offset + count do
                    local item = _G.C_SpellBook.GetSpellBookItemInfo(slot, playerBank)
                    if item and not item.isOffSpec then
                        if item.itemType == spellTypeEnum.Spell then
                            local spellID = item.actionID or item.spellID
                            local isPassive = item.isPassive
                            if isPassive == nil then
                                isPassive = Compat.IsSpellPassive(spellID)
                            end
                            if not isPassive then
                                local name = item.name
                                local icon = item.iconID
                                if (not name or not icon) and spellID then
                                    local info = Compat.GetSpellInfo(spellID)
                                    if info then
                                        name = name or info.name
                                        icon = icon or info.icon
                                    end
                                end
                                if name and name ~= "" then
                                    byName[name] = {
                                        name = name,
                                        spellID = spellID,
                                        icon = icon or DEFAULT_ICON,
                                    }
                                end
                            end
                        elseif item.itemType == spellTypeEnum.Flyout and item.actionID then
                            AddFlyoutSpells(item.actionID, byName)
                        end
                    end
                end
            end
        end
    -- Classic SpellBook API
    elseif _G and _G.GetNumSpellTabs and _G.GetSpellTabInfo then
        local bookType = _G.BOOKTYPE_SPELL or "spell"
        local numTabs = _G.GetNumSpellTabs() or 0

        for tab = 1, numTabs do
            local _, _, offset, numSlots, isGuild, offspecID = _G.GetSpellTabInfo(tab)
            if not isGuild and (not offspecID or offspecID == 0) then
                offset = offset or 0
                numSlots = numSlots or 0
                for slot = offset + 1, offset + numSlots do
                    local itemType, id = _G.GetSpellBookItemInfo(slot, bookType)
                    if itemType == "SPELL" then
                        if not Compat.IsSpellPassive(id, slot, bookType) then
                            local name = _G.GetSpellBookItemName(slot, bookType)
                            local icon = _G.GetSpellBookItemTexture(slot, bookType)
                            if name and name ~= "" then
                                byName[name] = {
                                    name = name,
                                    spellID = id,
                                    icon = icon or DEFAULT_ICON,
                                }
                            end
                        end
                    elseif itemType == "FLYOUT" and id then
                        AddFlyoutSpells(id, byName)
                    end
                end
            end
        end
    end

    local list = {}
    for _, spell in pairs(byName) do
        list[#list + 1] = spell
    end
    table.sort(list, function(a, b)
        return a.name:lower() < b.name:lower()
    end)
    return list
end

return Compat
