local _, ns = ...
ns = ns or {}

local UI = {}
ns.UI = UI

local FRAME_WIDTH = 700
local FRAME_HEIGHT = 585
local LEFT_WIDTH = 220
local SPELL_ROW_HEIGHT = 34
local PHRASE_ROW_HEIGHT = 28

local function ApplyDialogBackdrop(frame)
    if frame.SetBackdrop then
        frame:SetBackdrop({
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true,
            tileSize = 32,
            edgeSize = 16,
            insets = { left = 4, right = 4, top = 4, bottom = 4 },
        })
        frame:SetBackdropColor(0.08, 0.08, 0.1, 0.96)
    end
end

local function ApplyPanelBackdrop(frame)
    if frame.SetBackdrop then
        frame:SetBackdrop({
            bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true,
            tileSize = 16,
            edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        frame:SetBackdropColor(0.05, 0.05, 0.07, 0.85)
        frame:SetBackdropBorderColor(0.35, 0.35, 0.4, 0.9)
    end
end

local function CreateStyledToggleButton(parent, width, height, label)
    local btn = CreateFrame("Button", nil, parent, ns.Compat.GetBackdropTemplate())
    btn:SetSize(width, height)
    if btn.SetBackdrop then
        btn:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 10,
            insets = { left = 2, right = 2, top = 2, bottom = 2 },
        })
    end

    local text = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetPoint("CENTER")
    text:SetText(label)
    btn.label = text

    function btn:SetSelected(selected)
        self.selected = selected and true or false
        if self.SetBackdropColor then
            if self.selected then
                self:SetBackdropColor(0.18, 0.45, 0.78, 0.95)
                self:SetBackdropBorderColor(0.45, 0.75, 1.0, 1.0)
            else
                self:SetBackdropColor(0.12, 0.12, 0.15, 0.9)
                self:SetBackdropBorderColor(0.35, 0.35, 0.4, 0.8)
            end
        end
        if self.selected then
            self.label:SetTextColor(1, 1, 1)
        else
            self.label:SetTextColor(0.75, 0.75, 0.78)
        end
    end

    btn:SetSelected(false)
    return btn
end

local function CreateCustomSlider(parent, width, minVal, maxVal, step)
    local slider = CreateFrame("Slider", nil, parent, ns.Compat.GetBackdropTemplate())
    slider:SetSize(width, 16)
    slider:SetOrientation("HORIZONTAL")
    slider:SetMinMaxValues(minVal, maxVal)
    slider:SetValueStep(step or 1)
    if slider.SetObeyStepOnDrag then
        slider:SetObeyStepOnDrag(true)
    end

    if slider.SetBackdrop then
        slider:SetBackdrop({
            bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
            edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
            tile = true,
            tileSize = 8,
            edgeSize = 8,
            insets = { left = 3, right = 3, top = 6, bottom = 6 },
        })
    end

    slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    return slider
end

-- StaticPopup for deleting a spell entry
if StaticPopupDialogs then
    StaticPopupDialogs["SPELLFLAVOR_CONFIRM_DELETE"] = {
        text = "Remove \"%s\" from SpellFlavor?",
        button1 = "Remove Only",
        button3 = "Remove + Delete Macro",
        button2 = "Cancel",
        OnAccept = function(_, data)
            if data and data.key then
                ns:RemoveSpell(data.key, false)
                UI:OnSpellDeleted(data.key)
            end
        end,
        OnAlt = function(_, data)
            if data and data.key then
                local _, macroErr = ns:RemoveSpell(data.key, true)
                if macroErr then
                    ns:Print("Removed spell, but could not delete macro: " .. macroErr)
                end
                UI:OnSpellDeleted(data.key)
            end
        end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        preferredIndex = 3,
    }
end

function UI:SaveWindowPosition()
    if not (self.frame and ns.db) then
        return
    end
    local point, _, relativePoint, x, y = self.frame:GetPoint()
    ns.db.windowPosition = {
        point = point or "CENTER",
        relativePoint = relativePoint or "CENTER",
        x = x or 0,
        y = y or 0,
    }
end

function UI:RestoreWindowPosition()
    if not self.frame then
        return
    end
    self.frame:ClearAllPoints()
    local pos = ns.db and ns.db.windowPosition
    if pos and pos.point then
        self.frame:SetPoint(pos.point, UIParent, pos.relativePoint or pos.point, pos.x or 0, pos.y or 0)
    else
        self.frame:SetPoint("CENTER")
    end
end

function UI:SetStatusMessage(text, r, g, b)
    if not self.statusMessage then
        return
    end
    self.statusMessage:SetText(text or "")
    self.statusMessage:SetTextColor(r or 0.85, g or 0.85, b or 0.85)
end

function UI:GetSelectedSpell()
    if not self.selectedKey then
        return nil
    end
    return ns:GetSpell(self.selectedKey)
end

function UI:SelectSpell(key)
    self.selectedKey = key
    self:SetStatusMessage("")
    self:RefreshAll()
end

function UI:OnSpellDeleted(deletedKey)
    if self.selectedKey == deletedKey then
        local remaining = ns:GetSortedSpells()
        self.selectedKey = remaining[1] and remaining[1].key or nil
    end
    self:SetStatusMessage("")
    self:RefreshAll()
end

function UI:CreateMainFrame()
    if self.frame then
        return self.frame
    end

    local f = CreateFrame("Frame", "SpellFlavorFrame", UIParent, ns.Compat.GetBackdropTemplate())
    f:SetSize(FRAME_WIDTH, FRAME_HEIGHT)
    f:SetFrameStrata("MEDIUM")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(frame)
        frame:StopMovingOrSizing()
        self:SaveWindowPosition()
    end)
    ApplyDialogBackdrop(f)
    f:Hide()

    if UISpecialFrames then
        table.insert(UISpecialFrames, "SpellFlavorFrame")
    end

    -- Header
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -14)
    title:SetText("SpellFlavor")

    local version = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    version:SetPoint("LEFT", title, "RIGHT", 8, -1)
    version:SetText("v" .. (ns.version or "1.0.0"))

    local closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -4, -4)

    -- Left Pane: Configured Spells
    local leftPane = CreateFrame("Frame", nil, f, ns.Compat.GetBackdropTemplate())
    leftPane:SetPoint("TOPLEFT", 14, -42)
    leftPane:SetPoint("BOTTOMLEFT", 14, 14)
    leftPane:SetWidth(LEFT_WIDTH)
    ApplyPanelBackdrop(leftPane)

    local addSpellBtn = CreateFrame("Button", nil, leftPane, "UIPanelButtonTemplate")
    addSpellBtn:SetSize(LEFT_WIDTH - 16, 26)
    addSpellBtn:SetPoint("TOP", 0, -8)
    addSpellBtn:SetText("+ Add Spell")
    addSpellBtn:SetScript("OnClick", function()
        ns.SpellPicker:Open(function(payload)
            if payload.existingKey then
                self:SelectSpell(payload.existingKey)
                return
            end
            local entry, err = ns:AddSpell(payload)
            if entry then
                self:SelectSpell(entry.key)
            elseif err then
                ns:Print(err)
            end
        end, self.frame)
    end)

    local spellScroll = CreateFrame("ScrollFrame", "SpellFlavorSpellListScroll", leftPane, "UIPanelScrollFrameTemplate")
    spellScroll:SetPoint("TOPLEFT", 6, -40)
    spellScroll:SetPoint("BOTTOMRIGHT", -26, 8)

    local spellContent = CreateFrame("Frame", nil, spellScroll)
    spellContent:SetSize(LEFT_WIDTH - 38, 1)
    spellScroll:SetScrollChild(spellContent)
    self.spellContent = spellContent
    self.spellRows = {}

    local noSpellsHint = leftPane:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    noSpellsHint:SetPoint("CENTER", 0, -10)
    noSpellsHint:SetWidth(LEFT_WIDTH - 30)
    noSpellsHint:SetJustifyH("CENTER")
    noSpellsHint:SetText("No spells configured yet.\n\nClick '+ Add Spell' above to choose a spell from your spellbook.")
    self.noSpellsHint = noSpellsHint

    -- Right Pane: Spell Editor
    local rightPane = CreateFrame("Frame", nil, f, ns.Compat.GetBackdropTemplate())
    rightPane:SetPoint("TOPLEFT", leftPane, "TOPRIGHT", 10, 0)
    rightPane:SetPoint("BOTTOMRIGHT", -14, 14)
    ApplyPanelBackdrop(rightPane)
    self.rightPane = rightPane

    local emptyEditor = rightPane:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    emptyEditor:SetPoint("CENTER")
    emptyEditor:SetWidth(340)
    emptyEditor:SetJustifyH("CENTER")
    emptyEditor:SetText("Select a spell on the left or click '+ Add Spell' to create your first randomized flavor macro.")
    self.emptyEditor = emptyEditor

    -- Editor container (hidden when no spell is selected)
    local editor = CreateFrame("Frame", nil, rightPane)
    editor:SetAllPoints()
    editor:Hide()
    self.editor = editor

    self:BuildEditorWidgets(editor)

    self.frame = f
    self:RestoreWindowPosition()
    return f
end

function UI:BuildEditorWidgets(editor)
    -- Spell Header Row
    local icon = editor:CreateTexture(nil, "ARTWORK")
    icon:SetSize(32, 32)
    icon:SetPoint("TOPLEFT", 12, -12)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    self.edIcon = icon

    local spellTitle = editor:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    spellTitle:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, -1)
    spellTitle:SetPoint("RIGHT", -155, 0)
    spellTitle:SetJustifyH("LEFT")
    spellTitle:SetWordWrap(false)
    self.edTitle = spellTitle

    local keySubtext = editor:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    keySubtext:SetPoint("TOPLEFT", spellTitle, "BOTTOMLEFT", 0, -2)
    self.edKeySubtext = keySubtext

    local deleteBtn = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    deleteBtn:SetSize(64, 22)
    deleteBtn:SetPoint("TOPRIGHT", -12, -14)
    deleteBtn:SetText("Delete")
    deleteBtn:SetScript("OnClick", function()
        local entry = self:GetSelectedSpell()
        if not entry then return end
        if StaticPopup_Show then
            StaticPopup_Show("SPELLFLAVOR_CONFIRM_DELETE", entry.spellName, nil, { key = entry.key })
        else
            ns:RemoveSpell(entry.key, false)
            self:OnSpellDeleted(entry.key)
        end
    end)

    local enabledCheck = CreateFrame("CheckButton", nil, editor, "UICheckButtonTemplate")
    enabledCheck:SetSize(24, 24)
    enabledCheck:SetPoint("RIGHT", deleteBtn, "LEFT", -48, 0)
    enabledCheck:SetScript("OnClick", function(cb)
        local entry = self:GetSelectedSpell()
        if not entry then return end
        entry.enabled = cb:GetChecked() and true or false
        self:RefreshSpellList()
        self:RefreshHint()
    end)
    self.edEnabled = enabledCheck

    local enabledLabel = editor:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    enabledLabel:SetPoint("LEFT", enabledCheck, "RIGHT", 2, 0)
    enabledLabel:SetText("Enabled")

    -- Settings Box (Chance, Channel, Cooldown)
    local settingsBox = CreateFrame("Frame", nil, editor, ns.Compat.GetBackdropTemplate())
    settingsBox:SetPoint("TOPLEFT", 12, -52)
    settingsBox:SetPoint("TOPRIGHT", -12, -52)
    settingsBox:SetHeight(88)
    ApplyPanelBackdrop(settingsBox)

    -- Row 1: Chance slider + numeric input
    local chanceLabel = settingsBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    chanceLabel:SetPoint("TOPLEFT", 10, -12)
    chanceLabel:SetText("Trigger Chance:")

    local chanceSlider = CreateCustomSlider(settingsBox, 215, 0, 100, 1)
    chanceSlider:SetPoint("LEFT", chanceLabel, "RIGHT", 10, 0)
    self.edChanceSlider = chanceSlider

    local chanceBox = CreateFrame("EditBox", nil, settingsBox, "InputBoxTemplate")
    chanceBox:SetSize(44, 20)
    chanceBox:SetPoint("LEFT", chanceSlider, "RIGHT", 12, 0)
    chanceBox:SetAutoFocus(false)
    chanceBox:SetJustifyH("CENTER")
    self.edChanceBox = chanceBox

    local pctSign = settingsBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pctSign:SetPoint("LEFT", chanceBox, "RIGHT", 4, 0)
    pctSign:SetText("%")

    chanceSlider:SetScript("OnValueChanged", function(_, value)
        if self.suppressSync then return end
        local entry = self:GetSelectedSpell()
        if not entry then return end
        local rounded = math.floor(value + 0.5)
        entry.chance = ns.Engine.ClampChance(rounded)
        self.suppressSync = true
        chanceBox:SetText(tostring(entry.chance))
        self.suppressSync = false
        self:RefreshSpellList()
        self:RefreshHint()
    end)

    local function CommitChanceBox()
        if self.suppressSync then return end
        local entry = self:GetSelectedSpell()
        if not entry then return end
        local val = ns.Engine.ClampChance(chanceBox:GetText())
        entry.chance = val
        self.suppressSync = true
        chanceBox:SetText(tostring(val))
        chanceSlider:SetValue(val)
        self.suppressSync = false
        self:RefreshSpellList()
        self:RefreshHint()
    end
    chanceBox:SetScript("OnEnterPressed", function(eb)
        CommitChanceBox()
        eb:ClearFocus()
    end)
    chanceBox:SetScript("OnEditFocusLost", CommitChanceBox)
    chanceBox:SetScript("OnEscapePressed", function(eb) eb:ClearFocus() end)

    -- Row 2: Channel toggles + Anti-spam cooldown
    local channelLabel = settingsBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    channelLabel:SetPoint("TOPLEFT", 10, -48)
    channelLabel:SetText("Channel:")

    self.channelButtons = {}
    local prevBtn = nil
    for i = 1, #ns.Engine.CHANNEL_LIST do
        local ch = ns.Engine.CHANNEL_LIST[i]
        local shortLabel = ch == "SAY" and "Say" or (ch == "YELL" and "Yell" or "Emote")
        local btn = CreateStyledToggleButton(settingsBox, 56, 22, shortLabel)
        if prevBtn then
            btn:SetPoint("LEFT", prevBtn, "RIGHT", 4, 0)
        else
            btn:SetPoint("LEFT", channelLabel, "RIGHT", 8, 0)
        end
        btn:SetScript("OnClick", function()
            local entry = self:GetSelectedSpell()
            if not entry then return end
            entry.channel = ch
            self:RefreshChannelButtons(ch)
        end)
        self.channelButtons[ch] = btn
        prevBtn = btn
    end

    local cdLabel = settingsBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    cdLabel:SetPoint("LEFT", prevBtn, "RIGHT", 16, 0)
    cdLabel:SetText("Cooldown:")

    local cdBox = CreateFrame("EditBox", nil, settingsBox, "InputBoxTemplate")
    cdBox:SetSize(44, 20)
    cdBox:SetPoint("LEFT", cdLabel, "RIGHT", 8, 0)
    cdBox:SetAutoFocus(false)
    cdBox:SetJustifyH("CENTER")
    self.edCooldownBox = cdBox

    local cdUnit = settingsBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cdUnit:SetPoint("LEFT", cdBox, "RIGHT", 4, 0)
    cdUnit:SetText("sec")

    local function CommitCooldownBox()
        if self.suppressSync then return end
        local entry = self:GetSelectedSpell()
        if not entry then return end
        local val = ns.Engine.ClampCooldown(cdBox:GetText())
        entry.cooldown = val
        self.suppressSync = true
        cdBox:SetText(tostring(val))
        self.suppressSync = false
    end
    cdBox:SetScript("OnEnterPressed", function(eb)
        CommitCooldownBox()
        eb:ClearFocus()
    end)
    cdBox:SetScript("OnEditFocusLost", CommitCooldownBox)
    cdBox:SetScript("OnEscapePressed", function(eb) eb:ClearFocus() end)

    -- Phrases Section
    local phrasesHeader = editor:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    phrasesHeader:SetPoint("TOPLEFT", settingsBox, "BOTTOMLEFT", 2, -10)
    phrasesHeader:SetText("Flavor Phrases")
    self.edPhrasesHeader = phrasesHeader

    local testBtn = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    testBtn:SetSize(96, 20)
    testBtn:SetPoint("TOPRIGHT", settingsBox, "BOTTOMRIGHT", 0, -8)
    testBtn:SetText("Test Preview")
    testBtn:SetScript("OnClick", function()
        local entry = self:GetSelectedSpell()
        if not entry then return end
        ns:TestSpell(entry.key, not IsShiftKeyDown())
    end)
    testBtn:SetScript("OnEnter", function(btn)
        if GameTooltip then
            GameTooltip:SetOwner(btn, "ANCHOR_TOP")
            GameTooltip:SetText("Test Phrase Preview", 1, 1, 1)
            GameTooltip:AddLine("Click: preview a random phrase locally in chat.", 0.85, 0.85, 0.85)
            GameTooltip:AddLine("Shift-Click: simulate a full % chance roll.", 0.65, 0.85, 1.0)
            GameTooltip:Show()
        end
    end)
    testBtn:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)

    local phrasesBox = CreateFrame("Frame", nil, editor, ns.Compat.GetBackdropTemplate())
    phrasesBox:SetPoint("TOPLEFT", settingsBox, "BOTTOMLEFT", 0, -30)
    phrasesBox:SetPoint("TOPRIGHT", settingsBox, "BOTTOMRIGHT", 0, -30)
    phrasesBox:SetHeight(130)
    ApplyPanelBackdrop(phrasesBox)

    local phraseScroll = CreateFrame("ScrollFrame", "SpellFlavorPhraseScroll", phrasesBox, "UIPanelScrollFrameTemplate")
    phraseScroll:SetPoint("TOPLEFT", 6, -6)
    phraseScroll:SetPoint("BOTTOMRIGHT", -26, 6)

    local phraseContent = CreateFrame("Frame", nil, phraseScroll)
    phraseContent:SetSize(385, 1)
    phraseScroll:SetScrollChild(phraseContent)
    self.phraseContent = phraseContent
    self.phraseRows = {}

    local noPhrasesText = phrasesBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    noPhrasesText:SetPoint("CENTER")
    noPhrasesText:SetText("No phrases yet. Type one below and press Enter or click Add.")
    self.noPhrasesText = noPhrasesText

    -- Add Phrase Row
    local newPhraseBox = CreateFrame("EditBox", nil, editor, "InputBoxTemplate")
    newPhraseBox:SetPoint("TOPLEFT", phrasesBox, "BOTTOMLEFT", 6, -6)
    newPhraseBox:SetSize(296, 22)
    newPhraseBox:SetAutoFocus(false)
    newPhraseBox:SetMaxLetters(ns.Engine.MAX_PHRASE_BYTES)
    self.edNewPhrase = newPhraseBox

    local phraseCounter = editor:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    phraseCounter:SetPoint("LEFT", newPhraseBox, "RIGHT", 6, 0)
    phraseCounter:SetWidth(44)
    phraseCounter:SetJustifyH("RIGHT")
    phraseCounter:SetText("0/255")
    self.edPhraseCounter = phraseCounter

    newPhraseBox:SetScript("OnTextChanged", function(eb)
        local len = #(eb:GetText() or "")
        phraseCounter:SetText(len .. "/255")
        if len > ns.Engine.MAX_PHRASE_BYTES then
            phraseCounter:SetTextColor(1, 0.3, 0.3)
        else
            phraseCounter:SetTextColor(0.65, 0.65, 0.7)
        end
    end)

    local function AddNewPhrase()
        local entry = self:GetSelectedSpell()
        if not entry then return end
        local ok, cleanedOrErr = ns.Engine.ValidatePhrase(newPhraseBox:GetText())
        if not ok then
            self:SetStatusMessage(cleanedOrErr, 1, 0.35, 0.35)
            return
        end
        entry.phrases[#entry.phrases + 1] = cleanedOrErr
        newPhraseBox:SetText("")
        self:SetStatusMessage("")
        self:RefreshPhrases()
        self:RefreshSpellList()
        self:RefreshHint()
    end

    newPhraseBox:SetScript("OnEnterPressed", AddNewPhrase)
    newPhraseBox:SetScript("OnEscapePressed", function(eb) eb:ClearFocus() end)

    local addPhraseBtn = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    addPhraseBtn:SetSize(56, 22)
    addPhraseBtn:SetPoint("LEFT", phraseCounter, "RIGHT", 6, 0)
    addPhraseBtn:SetText("Add")
    addPhraseBtn:SetScript("OnClick", AddNewPhrase)

    -- Warning / hint line
    local hintLine = editor:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hintLine:SetPoint("TOPLEFT", newPhraseBox, "BOTTOMLEFT", -4, -3)
    hintLine:SetPoint("RIGHT", -12, 0)
    hintLine:SetJustifyH("LEFT")
    self.edHint = hintLine

    -- Macro Section
    local macroBox = CreateFrame("Frame", nil, editor, ns.Compat.GetBackdropTemplate())
    macroBox:SetPoint("TOPLEFT", phrasesBox, "BOTTOMLEFT", 0, -46)
    macroBox:SetPoint("BOTTOMRIGHT", -12, 12)
    ApplyPanelBackdrop(macroBox)

    local macroHeader = macroBox:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    macroHeader:SetPoint("TOPLEFT", 10, -8)
    macroHeader:SetText("Macro Authoring")

    local syncBadge = macroBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    syncBadge:SetPoint("TOPRIGHT", -10, -10)
    self.edSyncBadge = syncBadge

    -- Macro Name & Scope Row
    local mNameLabel = macroBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    mNameLabel:SetPoint("TOPLEFT", 10, -32)
    mNameLabel:SetText("Name:")

    local mNameBox = CreateFrame("EditBox", nil, macroBox, "InputBoxTemplate")
    mNameBox:SetSize(124, 20)
    mNameBox:SetPoint("LEFT", mNameLabel, "RIGHT", 8, 0)
    mNameBox:SetAutoFocus(false)
    mNameBox:SetMaxLetters(ns.MacroManager.MAX_NAME_LENGTH)
    self.edMacroName = mNameBox

    local function CommitMacroName()
        if self.suppressSync then return end
        local entry = self:GetSelectedSpell()
        if not entry then return end
        entry.macro.name = ns.MacroManager.SanitizeMacroName(mNameBox:GetText(), entry.spellName)
        self.suppressSync = true
        mNameBox:SetText(entry.macro.name)
        self.suppressSync = false
        self:RefreshMacroState()
    end
    mNameBox:SetScript("OnEnterPressed", function(eb) CommitMacroName(); eb:ClearFocus() end)
    mNameBox:SetScript("OnEditFocusLost", CommitMacroName)
    mNameBox:SetScript("OnEscapePressed", function(eb) eb:ClearFocus() end)

    local charScopeBtn = CreateStyledToggleButton(macroBox, 72, 20, "Character")
    charScopeBtn:SetPoint("LEFT", mNameBox, "RIGHT", 10, 0)
    local acctScopeBtn = CreateStyledToggleButton(macroBox, 64, 20, "Account")
    acctScopeBtn:SetPoint("LEFT", charScopeBtn, "RIGHT", 4, 0)
    self.edCharScopeBtn = charScopeBtn
    self.edAcctScopeBtn = acctScopeBtn

    charScopeBtn:SetScript("OnClick", function()
        local entry = self:GetSelectedSpell()
        if not entry then return end
        entry.macro.perCharacter = true
        self:RefreshMacroState()
    end)
    acctScopeBtn:SetScript("OnClick", function()
        local entry = self:GetSelectedSpell()
        if not entry then return end
        entry.macro.perCharacter = false
        self:RefreshMacroState()
    end)

    local slotUsageText = macroBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    slotUsageText:SetPoint("LEFT", acctScopeBtn, "RIGHT", 8, 0)
    self.edSlotUsage = slotUsageText

    -- Cast Line Row
    local castLabel = macroBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    castLabel:SetPoint("TOPLEFT", 10, -58)
    castLabel:SetText("Cast:")

    local castBox = CreateFrame("EditBox", nil, macroBox, "InputBoxTemplate")
    castBox:SetPoint("LEFT", castLabel, "RIGHT", 12, 0)
    castBox:SetPoint("RIGHT", macroBox, "RIGHT", -12, 0)
    castBox:SetHeight(20)
    castBox:SetAutoFocus(false)
    self.edCastLine = castBox

    local function CommitCastLine()
        if self.suppressSync then return end
        local entry = self:GetSelectedSpell()
        if not entry then return end
        local txt = ns.Engine.Trim(castBox:GetText() or "")
        if txt == "" then
            txt = ns.MacroManager.DefaultCastLine(entry.spellName)
        end
        entry.macro.castLine = txt
        self.suppressSync = true
        castBox:SetText(txt)
        self.suppressSync = false
        self:RefreshMacroState()
    end
    castBox:SetScript("OnTextChanged", function(eb)
        if self.suppressSync then return end
        local entry = self:GetSelectedSpell()
        if not entry then return end
        entry.macro.castLine = eb:GetText() or ""
        self:RefreshMacroPreviewOnly()
    end)
    castBox:SetScript("OnEnterPressed", function(eb) CommitCastLine(); eb:ClearFocus() end)
    castBox:SetScript("OnEditFocusLost", CommitCastLine)
    castBox:SetScript("OnEscapePressed", function(eb) eb:ClearFocus() end)

    -- Live Macro Body Preview + Action Row
    local previewBox = CreateFrame("Frame", nil, macroBox, ns.Compat.GetBackdropTemplate())
    previewBox:SetPoint("TOPLEFT", 10, -82)
    previewBox:SetPoint("BOTTOMRIGHT", -168, 24)
    ApplyPanelBackdrop(previewBox)

    local previewText = previewBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    previewText:SetPoint("TOPLEFT", 6, -5)
    previewText:SetPoint("BOTTOMRIGHT", -6, 5)
    previewText:SetJustifyH("LEFT")
    previewText:SetJustifyV("TOP")
    self.edMacroPreview = previewText

    local byteCountText = macroBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    byteCountText:SetPoint("TOPRIGHT", previewBox, "BOTTOMRIGHT", -2, -2)
    self.edMacroBytes = byteCountText

    -- Save / Update Macro Button
    local saveMacroBtn = CreateFrame("Button", nil, macroBox, "UIPanelButtonTemplate")
    saveMacroBtn:SetSize(112, 26)
    saveMacroBtn:SetPoint("TOPRIGHT", -48, -86)
    saveMacroBtn:SetText("Create Macro")
    saveMacroBtn:SetScript("OnClick", function()
        local entry = self:GetSelectedSpell()
        if not entry then return end
        CommitMacroName()
        CommitCastLine()
        local ok, actionOrErr = ns.MacroManager.SaveMacro(entry)
        if ok then
            local verb = (actionOrErr == "updated") and "Updated" or "Created"
            self:SetStatusMessage(string.format("%s macro '%s'. Drag the icon onto your action bar!", verb, entry.macro.name), 0.35, 1.0, 0.45)
        else
            self:SetStatusMessage(actionOrErr or "Failed to save macro.", 1.0, 0.35, 0.35)
        end
        self:RefreshMacroState()
        self:RefreshSpellList()
    end)
    self.edSaveMacroBtn = saveMacroBtn

    -- Draggable Macro Icon Button
    local dragBtn = CreateFrame("Button", nil, macroBox, ns.Compat.GetBackdropTemplate())
    dragBtn:SetSize(34, 34)
    dragBtn:SetPoint("TOPRIGHT", -10, -83)
    dragBtn:RegisterForDrag("LeftButton")
    if dragBtn.SetBackdrop then
        dragBtn:SetBackdrop({
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 10,
        })
    end

    local dragTex = dragBtn:CreateTexture(nil, "ARTWORK")
    dragTex:SetPoint("TOPLEFT", 2, -2)
    dragTex:SetPoint("BOTTOMRIGHT", -2, 2)
    dragTex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    dragBtn.icon = dragTex

    local dragHL = dragBtn:CreateTexture(nil, "HIGHLIGHT")
    dragHL:SetAllPoints(dragTex)
    dragHL:SetColorTexture(1, 1, 1, 0.25)

    local function PickupCurrentMacro()
        local entry = self:GetSelectedSpell()
        if not entry then return end
        if ns.Compat.InCombatLockdown() then
            self:SetStatusMessage("Cannot pick up macros during combat.", 1, 0.75, 0.25)
            return
        end
        local ok, err = ns.MacroManager.PickupLinkedMacro(entry)
        if not ok and err then
            self:SetStatusMessage(err, 1, 0.65, 0.25)
        end
    end

    dragBtn:SetScript("OnDragStart", PickupCurrentMacro)
    dragBtn:SetScript("OnClick", PickupCurrentMacro)
    dragBtn:SetScript("OnEnter", function(btn)
        local entry = self:GetSelectedSpell()
        if not (entry and GameTooltip) then return end
        local status = ns.MacroManager.GetSyncStatus(entry)
        GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
        GameTooltip:SetText(entry.macro.name or "Macro", 1, 1, 1)
        if status == "NOT_CREATED" or status == "INVALID" then
            GameTooltip:AddLine("Click 'Create Macro' first.", 1, 0.5, 0.5)
        else
            GameTooltip:AddLine("Drag or click to place this macro on your action bar.", 0.35, 1, 0.45)
        end
        GameTooltip:Show()
    end)
    dragBtn:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    self.edDragBtn = dragBtn

    local dragHint = macroBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    dragHint:SetPoint("TOP", saveMacroBtn, "BOTTOM", 16, -4)
    dragHint:SetText("Drag icon to bar")
    self.edDragHint = dragHint

    -- Status Message Footer inside macroBox
    local statusMsg = macroBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    statusMsg:SetPoint("BOTTOMLEFT", 10, 6)
    statusMsg:SetPoint("BOTTOMRIGHT", -10, 6)
    statusMsg:SetJustifyH("LEFT")
    statusMsg:SetWordWrap(false)
    self.statusMessage = statusMsg
end

function UI:RefreshChannelButtons(activeChannel)
    if not self.channelButtons then return end
    for ch, btn in pairs(self.channelButtons) do
        btn:SetSelected(ch == activeChannel)
    end
end

function UI:RefreshHint()
    local entry = self:GetSelectedSpell()
    if not (entry and self.edHint) then
        return
    end
    local valid = ns.Engine.GetValidPhrases(entry.phrases)
    if not entry.enabled then
        self.edHint:SetText("Disabled — this spell will not say phrases when cast.")
        self.edHint:SetTextColor(0.75, 0.75, 0.75)
    elseif #valid == 0 then
        self.edHint:SetText("Add at least one phrase so this macro can speak.")
        self.edHint:SetTextColor(1, 0.8, 0.25)
    elseif entry.chance <= 0 then
        self.edHint:SetText("Chance is 0% — increase chance above 0% for phrases to trigger.")
        self.edHint:SetTextColor(1, 0.8, 0.25)
    else
        self.edHint:SetText("")
    end
end

function UI:RefreshSpellList()
    if not self.spellContent then
        return
    end
    local spells = ns:GetSortedSpells()
    if #spells == 0 then
        self.noSpellsHint:Show()
    else
        self.noSpellsHint:Hide()
    end

    for i = 1, #spells do
        local entry = spells[i]
        local row = self.spellRows[i]
        if not row then
            row = CreateFrame("Button", nil, self.spellContent)
            row:SetSize(LEFT_WIDTH - 40, SPELL_ROW_HEIGHT)
            row:SetPoint("TOPLEFT", 0, -((i - 1) * SPELL_ROW_HEIGHT))

            local bg = row:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints()
            row.bg = bg

            local hl = row:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(0.3, 0.6, 1.0, 0.2)

            local icon = row:CreateTexture(nil, "ARTWORK")
            icon:SetSize(24, 24)
            icon:SetPoint("LEFT", 4, 0)
            icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            row.icon = icon

            local nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            nameText:SetPoint("TOPLEFT", icon, "TOPRIGHT", 6, -1)
            nameText:SetPoint("RIGHT", -36, 0)
            nameText:SetJustifyH("LEFT")
            nameText:SetWordWrap(false)
            row.nameText = nameText

            local subText = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            subText:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", 6, 1)
            row.subText = subText

            local statusDot = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            statusDot:SetPoint("RIGHT", -6, 0)
            row.statusDot = statusDot

            self.spellRows[i] = row
        end

        local selected = (entry.key == self.selectedKey)
        if selected then
            row.bg:SetColorTexture(0.18, 0.42, 0.72, 0.55)
        else
            row.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.04 or 0.01)
        end

        row.icon:SetTexture(entry.icon or 134400)
        row.nameText:SetText(entry.spellName)
        if entry.enabled then
            row.nameText:SetTextColor(1, 1, 1)
        else
            row.nameText:SetTextColor(0.55, 0.55, 0.58)
        end

        local phraseCount = #ns.Engine.GetValidPhrases(entry.phrases)
        row.subText:SetText(string.format("%g%%  |  %d %s", entry.chance, phraseCount, phraseCount == 1 and "phrase" or "phrases"))

        local status = ns.MacroManager.GetSyncStatus(entry)
        if status == "SYNCED" then
            row.statusDot:SetText("|cff44dd66*|r")
        elseif status == "OUT_OF_SYNC" then
            row.statusDot:SetText("|cffffcc33*|r")
        else
            row.statusDot:SetText("|cff666670*|r")
        end

        row:SetScript("OnClick", function()
            self:SelectSpell(entry.key)
        end)
        row:Show()
    end

    for i = #spells + 1, #self.spellRows do
        self.spellRows[i]:Hide()
    end

    self.spellContent:SetHeight(math.max(1, #spells * SPELL_ROW_HEIGHT))
end

function UI:RefreshPhrases()
    local entry = self:GetSelectedSpell()
    if not (entry and self.phraseContent) then
        return
    end

    local phrases = entry.phrases or {}
    self.edPhrasesHeader:SetText(string.format("Flavor Phrases (%d)", #phrases))

    if #phrases == 0 then
        self.noPhrasesText:Show()
    else
        self.noPhrasesText:Hide()
    end

    for i = 1, #phrases do
        local row = self.phraseRows[i]
        if not row then
            row = CreateFrame("Frame", nil, self.phraseContent)
            row:SetSize(382, PHRASE_ROW_HEIGHT)
            row:SetPoint("TOPLEFT", 0, -((i - 1) * PHRASE_ROW_HEIGHT))

            local num = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            num:SetPoint("LEFT", 2, 0)
            num:SetWidth(22)
            num:SetJustifyH("RIGHT")
            row.num = num

            local editBox = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
            editBox:SetPoint("LEFT", num, "RIGHT", 8, 0)
            editBox:SetPoint("RIGHT", -30, 0)
            editBox:SetHeight(20)
            editBox:SetAutoFocus(false)
            editBox:SetMaxLetters(ns.Engine.MAX_PHRASE_BYTES)
            row.editBox = editBox

            local delBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
            delBtn:SetSize(22, 20)
            delBtn:SetPoint("RIGHT", -2, 0)
            delBtn:SetText("x")
            row.delBtn = delBtn

            self.phraseRows[i] = row
        end

        row.num:SetText(i .. ".")
        row.editBox:SetText(phrases[i] or "")
        row.editBox:SetCursorPosition(0)

        local index = i
        local function CommitRowEdit(eb)
            local currentEntry = self:GetSelectedSpell()
            if not currentEntry then return end
            local ok, cleanedOrErr = ns.Engine.ValidatePhrase(eb:GetText())
            if ok then
                currentEntry.phrases[index] = cleanedOrErr
                eb:SetText(cleanedOrErr)
                self:RefreshSpellList()
                self:RefreshHint()
            else
                eb:SetText(currentEntry.phrases[index] or "")
                self:SetStatusMessage(cleanedOrErr, 1, 0.35, 0.35)
            end
        end

        row.editBox:SetScript("OnEnterPressed", function(eb)
            CommitRowEdit(eb)
            eb:ClearFocus()
        end)
        row.editBox:SetScript("OnEditFocusLost", CommitRowEdit)
        row.editBox:SetScript("OnEscapePressed", function(eb)
            eb:SetText(phrases[index] or "")
            eb:ClearFocus()
        end)

        row.delBtn:SetScript("OnClick", function()
            local currentEntry = self:GetSelectedSpell()
            if not currentEntry then return end
            table.remove(currentEntry.phrases, index)
            self:RefreshPhrases()
            self:RefreshSpellList()
            self:RefreshHint()
        end)

        row:Show()
    end

    for i = #phrases + 1, #self.phraseRows do
        self.phraseRows[i]:Hide()
    end

    self.phraseContent:SetHeight(math.max(1, #phrases * PHRASE_ROW_HEIGHT))
end

function UI:RefreshMacroPreviewOnly()
    local entry = self:GetSelectedSpell()
    if not (entry and self.edMacroPreview) then
        return
    end
    local body, byteLen, valid = ns.MacroManager.BuildMacroBody(entry)
    self.edMacroPreview:SetText(body)
    self.edMacroBytes:SetText(string.format("%d / %d", byteLen, ns.MacroManager.MAX_BODY_LENGTH))
    if valid then
        self.edMacroBytes:SetTextColor(0.65, 0.65, 0.7)
    else
        self.edMacroBytes:SetTextColor(1, 0.3, 0.3)
    end
end

function UI:RefreshMacroState()
    if not (self.frame and self.frame:IsShown()) then
        return
    end

    self:RefreshSpellList()

    local entry = self:GetSelectedSpell()
    if not entry then
        return
    end

    self:RefreshMacroPreviewOnly()

    local perChar = entry.macro.perCharacter and true or false
    self.edCharScopeBtn:SetSelected(perChar)
    self.edAcctScopeBtn:SetSelected(not perChar)

    local used, maxSlots = ns.MacroManager.GetSlotUsage(perChar)
    self.edSlotUsage:SetText(string.format("%d / %d", used, maxSlots))
    if used >= maxSlots then
        self.edSlotUsage:SetTextColor(1, 0.35, 0.35)
    else
        self.edSlotUsage:SetTextColor(0.7, 0.7, 0.75)
    end

    local status = ns.MacroManager.GetSyncStatus(entry)
    local inCombat = ns.Compat.InCombatLockdown()

    if inCombat then
        self.edSyncBadge:SetText("|cffff9933Unavailable in combat|r")
        self.edSaveMacroBtn:Disable()
    elseif status == "SYNCED" then
        self.edSyncBadge:SetText("|cff44dd66Synced|r")
        self.edSaveMacroBtn:SetText("Update Macro")
        self.edSaveMacroBtn:Enable()
    elseif status == "OUT_OF_SYNC" then
        self.edSyncBadge:SetText("|cffffcc33Out of Sync|r")
        self.edSaveMacroBtn:SetText("Update Macro")
        self.edSaveMacroBtn:Enable()
    elseif status == "INVALID" then
        self.edSyncBadge:SetText("|cffff4444Macro Too Long|r")
        self.edSaveMacroBtn:SetText("Create Macro")
        self.edSaveMacroBtn:Disable()
    else
        self.edSyncBadge:SetText("|cff9999a5Not Created|r")
        self.edSaveMacroBtn:SetText("Create Macro")
        self.edSaveMacroBtn:Enable()
    end

    self.edDragBtn.icon:SetTexture(entry.icon or 134400)
    if status == "SYNCED" or status == "OUT_OF_SYNC" then
        self.edDragBtn.icon:SetDesaturated(false)
        self.edDragBtn:SetAlpha(1.0)
    else
        self.edDragBtn.icon:SetDesaturated(true)
        self.edDragBtn:SetAlpha(0.5)
    end
end

function UI:RefreshEditor()
    local entry = self:GetSelectedSpell()
    if not entry then
        self.editor:Hide()
        self.emptyEditor:Show()
        return
    end

    self.emptyEditor:Hide()
    self.editor:Show()

    self.suppressSync = true
    self.edIcon:SetTexture(entry.icon or 134400)
    self.edTitle:SetText(entry.spellName)
    self.edKeySubtext:SetText("Trigger command: /sf " .. entry.key)
    self.edEnabled:SetChecked(entry.enabled and true or false)
    self.edChanceSlider:SetValue(entry.chance)
    self.edChanceBox:SetText(tostring(entry.chance))
    self.edCooldownBox:SetText(tostring(entry.cooldown))
    self.edMacroName:SetText(entry.macro.name or "")
    self.edCastLine:SetText(entry.macro.castLine or "")
    self.suppressSync = false

    self:RefreshChannelButtons(entry.channel)
    self:RefreshPhrases()
    self:RefreshHint()
    self:RefreshMacroState()
end

function UI:RefreshAll()
    if not self.frame then
        return
    end
    if not self.selectedKey then
        local spells = ns:GetSortedSpells()
        if spells[1] then
            self.selectedKey = spells[1].key
        end
    end
    self:RefreshSpellList()
    self:RefreshEditor()
end

function UI:Show()
    local f = self:CreateMainFrame()
    f:Show()
    self:RefreshAll()
end

function UI:Hide()
    if self.frame then
        self.frame:Hide()
    end
end

function UI:Toggle()
    if self.frame and self.frame:IsShown() then
        self:Hide()
    else
        self:Show()
    end
end

return UI
