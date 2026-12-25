local _, ns = ...
ns = ns or {}

local Compat = {}
ns.Compat = Compat

local DEFAULT_ICON = 134400 -- INV_Misc_QuestionMark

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
        local info = _G.C_Spell.GetSpellInfo(spellIDOrName)
        if info and info.name then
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
        return _G.C_Spell.IsSpellPassive(spellID) and true or false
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

function Compat.SendChatMessage(message, channel)
    if type(message) ~= "string" or message == "" then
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

    -- Retail 11.0+ SpellBook API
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
    -- Classic Era / Anniversary / Classic Progression SpellBook API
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
