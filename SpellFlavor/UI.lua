local _, ns = ...
ns = ns or {}

local UI = {}
ns.UI = UI

local FRAME_WIDTH = 740
local FRAME_HEIGHT = 664
local LEFT_WIDTH = 224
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

local function CreateStyledToggleButton(parent, width, height, label, activeR, activeG, activeB)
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
    btn.activeColor = { activeR or 0.18, activeG or 0.45, activeB or 0.78 }

    function btn:SetSelected(selected)
        self.selected = selected and true or false
        if self.SetBackdropColor then
            if self.selected then
                self:SetBackdropColor(self.activeColor[1], self.activeColor[2], self.activeColor[3], 0.95)
                self:SetBackdropBorderColor(
                    math.min(1, self.activeColor[1] + 0.28),
                    math.min(1, self.activeColor[2] + 0.28),
                    math.min(1, self.activeColor[3] + 0.28),
                    1.0
                )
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

local function AttachTooltip(widget, titleText, bodyText)
    widget:SetScript("OnEnter", function(selfWidget)
        if not GameTooltip then return end
        GameTooltip:SetOwner(selfWidget, "ANCHOR_TOP")
        GameTooltip:SetText(titleText, 1, 1, 1)
        if bodyText then
            GameTooltip:AddLine(bodyText, 0.85, 0.85, 0.85, true)
        end
        GameTooltip:Show()
    end)
    widget:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
end

local function CreateCheckboxWithLabel(parent, labelText, tooltipTitle, tooltipBody)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(22, 22)
    local lbl = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lbl:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    lbl:SetText(labelText)
    cb.label = lbl
    if tooltipTitle then
        AttachTooltip(cb, tooltipTitle, tooltipBody)
    end
    return cb
end

local function WireMultiLineScroll(scroll, editBox)
    scroll:EnableMouse(true)
    scroll:SetScript("OnMouseDown", function()
        editBox:SetFocus()
    end)
    editBox:SetScript("OnTextChanged", function(eb, userInput)
        if ScrollingEdit_OnTextChanged then
            ScrollingEdit_OnTextChanged(eb, scroll)
        elseif scroll.UpdateScrollChildRect then
            scroll:UpdateScrollChildRect()
        end
    end)
    editBox:SetScript("OnCursorChanged", function(eb, x, y, w, h)
        if ScrollingEdit_OnCursorChanged then
            ScrollingEdit_OnCursorChanged(eb, x, y, w, h)
        end
    end)
end

local function CreateModalFrame(globalName, width, height, titleText)
    local f = CreateFrame("Frame", globalName, UIParent, ns.Compat.GetBackdropTemplate())
    f:SetSize(width, height)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    ApplyDialogBackdrop(f)
    f:Hide()

    if UISpecialFrames then
        table.insert(UISpecialFrames, globalName)
    end

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -14)
    title:SetText(titleText)
    f.titleText = title

    local closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -4, -4)

    return f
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

function UI:FlushFocusedEditBox()
    if GetCurrentKeyBoardFocus then
        local focus = GetCurrentKeyBoardFocus()
        if focus and focus.ClearFocus then
            focus:ClearFocus()
        end
    end
end

function UI:CloseSpellModals()
    if self.bulkModal and self.bulkModal:IsShown() then
        self.bulkModal:Hide()
    end
    if self.presetsModal and self.presetsModal:IsShown() then
        self.presetsModal:Hide()
    end
end

function UI:SelectSpell(key)
    if key ~= self.selectedKey then
        self:FlushFocusedEditBox()
        self:CloseSpellModals()
    end
    self.selectedKey = key
    self:SetStatusMessage("")
    self:RefreshAll()
end

function UI:OnSpellDeleted(deletedKey)
    self:CloseSpellModals()
    if self.selectedKey == deletedKey then
        local remaining = ns:GetSortedSpells()
        self.selectedKey = remaining[1] and remaining[1].key or nil
    end
    self:SetStatusMessage("")
    self:RefreshAll()
end

function UI:RefreshHeaderState()
    if not self.muteBtn then
        return
    end
    local muted = ns:IsMuted()
    self.muteBtn:SetSelected(muted)
    self.muteBtn.label:SetText(muted and "MUTED" or "Mute All")
    self:RefreshHint()
end

-- ============================================================================
-- Modal 1: Quiet Zones & Global Options
-- ============================================================================
function UI:OpenSettingsModal()
    if not self.settingsModal then
        local f = CreateModalFrame("SpellFlavorSettingsFrame", 340, 366, "Quiet Zones & Options")

        local sub = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        sub:SetPoint("TOPLEFT", 16, -40)
        sub:SetText("Automatically silence flavor phrases in these situations:")

        local zones = {
            { key = "raid", label = "Mute in Raids", tip = "Silence phrases inside raid instances." },
            { key = "dungeon", label = "Mute in Dungeons", tip = "Silence phrases inside 5-player dungeons." },
            { key = "pvp", label = "Mute in PvP (BGs & Arenas)", tip = "Silence phrases inside battlegrounds and arenas." },
            { key = "city", label = "Mute in Cities / Rested Areas", tip = "Silence phrases while resting in inns or major cities." },
            { key = "stealthed", label = "Mute while Stealthed", tip = "Silence phrases while in Stealth / Prowl." },
        }

        f.zoneChecks = {}
        local y = -64
        for i = 1, #zones do
            local z = zones[i]
            local cb = CreateCheckboxWithLabel(f, z.label, z.label, z.tip)
            cb:SetPoint("TOPLEFT", 18, y)
            cb:SetScript("OnClick", function(selfCb)
                if ns.db and ns.db.quietZones then
                    ns.db.quietZones[z.key] = selfCb:GetChecked() and true or false
                end
            end)
            f.zoneChecks[z.key] = cb
            y = y - 28
        end

        local divider = f:CreateTexture(nil, "ARTWORK")
        divider:SetHeight(1)
        divider:SetPoint("TOPLEFT", 16, y - 6)
        divider:SetPoint("TOPRIGHT", -16, y - 6)
        divider:SetColorTexture(0.35, 0.35, 0.4, 0.7)

        local minimapCb = CreateCheckboxWithLabel(
            f,
            "Show Minimap Button",
            "Minimap Button",
            "Show a draggable SpellFlavor icon on your minimap (right-click to toggle mute)."
        )
        minimapCb:SetPoint("TOPLEFT", 18, y - 16)
        minimapCb:SetScript("OnClick", function(selfCb)
            if ns.db and ns.db.minimap then
                ns.db.minimap.show = selfCb:GetChecked() and true or false
                if ns.MinimapButton and ns.MinimapButton.Refresh then
                    ns.MinimapButton:Refresh()
                end
            end
        end)
        f.minimapCb = minimapCb

        local divider2 = f:CreateTexture(nil, "ARTWORK")
        divider2:SetHeight(1)
        divider2:SetPoint("TOPLEFT", 16, y - 46)
        divider2:SetPoint("TOPRIGHT", -16, y - 46)
        divider2:SetColorTexture(0.35, 0.35, 0.4, 0.7)

        local defaultMoCb = CreateCheckboxWithLabel(
            f,
            "Default Mouseover Cast (new spells)",
            "Default Mouseover Cast",
            "Automatically enable Mouseover Cast (with auto-detected Help/Harm/Any targeting) whenever you add a new spell."
        )
        defaultMoCb:SetPoint("TOPLEFT", 18, y - 56)
        defaultMoCb:SetScript("OnClick", function(selfCb)
            if ns.db and ns.db.defaults then
                ns.db.defaults.mouseover = selfCb:GetChecked() and true or false
            end
        end)
        f.defaultMoCb = defaultMoCb

        local enableAllMoBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        enableAllMoBtn:SetSize(146, 22)
        enableAllMoBtn:SetPoint("TOPLEFT", 18, y - 88)
        enableAllMoBtn:SetText("Mouseover: All On")
        enableAllMoBtn:SetScript("OnClick", function()
            self:FlushFocusedEditBox()
            local changed, total, skipped = ns:SetAllSpellsMouseover(true)
            self:RefreshAll()
            local skipNote = (skipped and skipped > 0) and string.format(" (%d self/AoE skipped)", skipped) or ""
            self:SetStatusMessage(
                string.format("Enabled Mouseover Cast on %d of %d spells%s. Click 'Sync All Macros' to apply.", changed, total, skipNote),
                0.35, 1.0, 0.45
            )
        end)
        AttachTooltip(enableAllMoBtn, "Enable Mouseover on All Spells", "Turns on Mouseover Cast (auto-detecting Help, Harm, or Any) for all configured spells on this character.")

        local disableAllMoBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        disableAllMoBtn:SetSize(146, 22)
        disableAllMoBtn:SetPoint("LEFT", enableAllMoBtn, "RIGHT", 12, 0)
        disableAllMoBtn:SetText("Mouseover: All Off")
        disableAllMoBtn:SetScript("OnClick", function()
            self:FlushFocusedEditBox()
            local changed, total = ns:SetAllSpellsMouseover(false)
            self:RefreshAll()
            self:SetStatusMessage(
                string.format("Disabled Mouseover Cast on %d of %d spells. Click 'Sync All Macros' to apply.", changed, total),
                1.0, 0.85, 0.35
            )
        end)
        AttachTooltip(disableAllMoBtn, "Disable Mouseover on All Spells", "Turns off the Mouseover Cast toggle on all configured spells on this character.")

        local moNote = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        moNote:SetPoint("TOPLEFT", 18, y - 116)
        moNote:SetPoint("TOPRIGHT", -18, y - 116)
        moNote:SetJustifyH("LEFT")
        moNote:SetText("Tip: For Resurrection spells, select 'Dead' mode in the editor.")

        self.settingsModal = f
    end

    local f = self.settingsModal
    local qz = (ns.db and ns.db.quietZones) or {}
    for k, cb in pairs(f.zoneChecks) do
        cb:SetChecked(qz[k] and true or false)
    end
    local showMinimap = not (ns.db and ns.db.minimap and ns.db.minimap.show == false)
    f.minimapCb:SetChecked(showMinimap)
    local defaultMo = (ns.db and ns.db.defaults and ns.db.defaults.mouseover) and true or false
    f.defaultMoCb:SetChecked(defaultMo)

    f:ClearAllPoints()
    f:SetPoint("CENTER", self.frame, "CENTER", 0, 0)
    f:Show()
    f:Raise()
end

-- ============================================================================
-- Modal 2: Bulk Phrase Import
-- ============================================================================
function UI:OpenBulkModal()
    self:FlushFocusedEditBox()
    local entry = self:GetSelectedSpell()
    if not entry then
        return
    end

    if not self.bulkModal then
        local f = CreateModalFrame("SpellFlavorBulkFrame", 460, 340, "Bulk Add Phrases")

        local info = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        info:SetPoint("TOPLEFT", 16, -40)
        info:SetPoint("TOPRIGHT", -16, -40)
        info:SetJustifyH("LEFT")
        info:SetText("Paste or type multiple phrases below — one phrase per line (max 255 bytes each). Tokens supported: %t, %m, %f, %s, %p.")

        local boxFrame = CreateFrame("Frame", nil, f, ns.Compat.GetBackdropTemplate())
        boxFrame:SetPoint("TOPLEFT", 14, -74)
        boxFrame:SetPoint("BOTTOMRIGHT", -14, 52)
        ApplyPanelBackdrop(boxFrame)

        local scroll = CreateFrame("ScrollFrame", "SpellFlavorBulkScroll", boxFrame, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 8, -8)
        scroll:SetPoint("BOTTOMRIGHT", -28, 8)

        local editBox = CreateFrame("EditBox", nil, scroll)
        editBox:SetMultiLine(true)
        editBox:SetFontObject("ChatFontNormal")
        editBox:SetWidth(392)
        editBox:SetAutoFocus(false)
        editBox:SetScript("OnEscapePressed", function(eb) eb:ClearFocus() end)
        scroll:SetScrollChild(editBox)
        WireMultiLineScroll(scroll, editBox)
        f.editBox = editBox

        boxFrame:EnableMouse(true)
        boxFrame:SetScript("OnMouseDown", function() editBox:SetFocus() end)

        local status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        status:SetPoint("BOTTOMLEFT", 16, 18)
        status:SetPoint("RIGHT", -190, 0)
        status:SetJustifyH("LEFT")
        f.status = status

        local cancelBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        cancelBtn:SetSize(74, 24)
        cancelBtn:SetPoint("BOTTOMRIGHT", -14, 14)
        cancelBtn:SetText("Close")
        cancelBtn:SetScript("OnClick", function() f:Hide() end)

        local addBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        addBtn:SetSize(100, 24)
        addBtn:SetPoint("RIGHT", cancelBtn, "LEFT", -8, 0)
        addBtn:SetText("Add Phrases")
        addBtn:SetScript("OnClick", function()
            local current = self:GetSelectedSpell()
            if not current then return end
            local added, errs = ns.Engine.ParseBulkPhrases(editBox:GetText())
            for i = 1, #added do
                current.phrases[#current.phrases + 1] = added[i]
            end
            if #added > 0 then
                ns.Engine.ResetShuffleBag(current.key)
                self:RefreshPhrases()
                self:UpdateSelectedSpellRowSummary()
                self:RefreshHint()
            end

            if #errs > 0 then
                status:SetText(string.format("Added %d, skipped %d (too long).", #added, #errs))
                status:SetTextColor(1, 0.75, 0.25)
            elseif #added > 0 then
                self:SetStatusMessage(string.format("Added %d %s to %s.", #added, #added == 1 and "phrase" or "phrases", current.spellName), 0.35, 1, 0.45)
                f:Hide()
            else
                status:SetText("No phrases to add.")
                status:SetTextColor(1, 0.4, 0.4)
            end
        end)

        self.bulkModal = f
    end

    local f = self.bulkModal
    f.titleText:SetText("Bulk Add Phrases — " .. entry.spellName)
    f.editBox:SetText("")
    f.status:SetText("")
    f:ClearAllPoints()
    f:SetPoint("CENTER", self.frame, "CENTER", 0, 0)
    f:Show()
    f:Raise()
    f.editBox:SetFocus()
end

-- ============================================================================
-- Modal 3: Cross-Character Presets Library
-- ============================================================================
function UI:RefreshPresetsModal()
    local f = self.presetsModal
    if not f then return end

    local presets = ns:GetSortedPresets()
    if #presets == 0 then
        f.emptyText:Show()
    else
        f.emptyText:Hide()
    end

    for i = 1, #presets do
        local item = presets[i]
        local row = f.rows[i]
        if not row then
            row = CreateFrame("Frame", nil, f.content)
            row:SetSize(400, 34)
            row:SetPoint("TOPLEFT", 0, -((i - 1) * 34))

            local bg = row:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints()
            row.bg = bg

            local nameLbl = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            nameLbl:SetPoint("TOPLEFT", 6, -3)
            nameLbl:SetPoint("RIGHT", -168, 0)
            nameLbl:SetJustifyH("LEFT")
            nameLbl:SetWordWrap(false)
            row.nameLbl = nameLbl

            local metaLbl = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            metaLbl:SetPoint("BOTTOMLEFT", 6, 3)
            row.metaLbl = metaLbl

            local delBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
            delBtn:SetSize(22, 22)
            delBtn:SetPoint("RIGHT", -2, 0)
            delBtn:SetText("x")
            row.delBtn = delBtn

            local appendBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
            appendBtn:SetSize(64, 22)
            appendBtn:SetPoint("RIGHT", delBtn, "LEFT", -4, 0)
            appendBtn:SetText("+Append")
            row.appendBtn = appendBtn

            local applyBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
            applyBtn:SetSize(56, 22)
            applyBtn:SetPoint("RIGHT", appendBtn, "LEFT", -4, 0)
            applyBtn:SetText("Apply")
            row.applyBtn = applyBtn

            f.rows[i] = row
        end

        row.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.05 or 0.015)
        row.nameLbl:SetText(item.name)
        local pCount = item.data.phrases and #item.data.phrases or 0
        local chLabel = ns.Engine.CHANNEL_SHORT_LABELS[item.data.channel] or item.data.channel or "Say"
        row.metaLbl:SetText(string.format("%d phrases | %g%% | %s", pCount, item.data.chance or 25, chLabel))

        row.applyBtn:SetScript("OnClick", function()
            local entry = self:GetSelectedSpell()
            if not entry then return end
            local ok, err = ns:ApplyPresetToSpell(item.name, entry, false)
            if ok then
                self:RefreshEditor()
                self:RefreshSpellList()
                self:SetStatusMessage("Applied preset '" .. item.name .. "'.", 0.35, 1, 0.45)
                f:Hide()
            else
                f.status:SetText(err or "Failed.")
            end
        end)

        row.appendBtn:SetScript("OnClick", function()
            local entry = self:GetSelectedSpell()
            if not entry then return end
            local ok, err = ns:ApplyPresetToSpell(item.name, entry, true)
            if ok then
                self:RefreshEditor()
                self:RefreshSpellList()
                self:SetStatusMessage("Appended preset '" .. item.name .. "' phrases.", 0.35, 1, 0.45)
                f:Hide()
            else
                f.status:SetText(err or "Failed.")
            end
        end)

        row.delBtn:SetScript("OnClick", function()
            ns:DeletePreset(item.name)
            self:RefreshPresetsModal()
        end)

        row:Show()
    end

    for i = #presets + 1, #f.rows do
        f.rows[i]:Hide()
    end

    f.content:SetHeight(math.max(1, #presets * 34))
end

function UI:OpenPresetsModal()
    self:FlushFocusedEditBox()
    local entry = self:GetSelectedSpell()
    if not entry then
        return
    end

    if not self.presetsModal then
        local f = CreateModalFrame("SpellFlavorPresetsFrame", 460, 380, "Account-Wide Presets")

        local saveLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        saveLabel:SetPoint("TOPLEFT", 16, -42)
        saveLabel:SetText("Save current spell's phrases & settings as a reusable preset:")

        local nameBox = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
        nameBox:SetSize(316, 22)
        nameBox:SetPoint("TOPLEFT", 20, -60)
        nameBox:SetAutoFocus(false)
        nameBox:SetScript("OnEscapePressed", function(eb) eb:ClearFocus() end)
        f.nameBox = nameBox

        local function SaveCurrentPreset()
            local current = self:GetSelectedSpell()
            if not current then return end
            local ok, err = ns:SavePreset(nameBox:GetText(), current)
            if ok then
                f.status:SetText("Saved preset '" .. ns.Engine.Trim(nameBox:GetText()) .. "'.")
                f.status:SetTextColor(0.35, 1, 0.45)
                self:RefreshPresetsModal()
            else
                f.status:SetText(err or "Could not save preset.")
                f.status:SetTextColor(1, 0.35, 0.35)
            end
        end
        nameBox:SetScript("OnEnterPressed", function(eb) SaveCurrentPreset(); eb:ClearFocus() end)

        local saveBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        saveBtn:SetSize(96, 22)
        saveBtn:SetPoint("LEFT", nameBox, "RIGHT", 8, 0)
        saveBtn:SetText("Save Preset")
        saveBtn:SetScript("OnClick", SaveCurrentPreset)

        local listLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        listLabel:SetPoint("TOPLEFT", 16, -92)
        listLabel:SetText("Saved Presets (shared across all your characters):")

        local listBox = CreateFrame("Frame", nil, f, ns.Compat.GetBackdropTemplate())
        listBox:SetPoint("TOPLEFT", 14, -110)
        listBox:SetPoint("BOTTOMRIGHT", -14, 42)
        ApplyPanelBackdrop(listBox)

        local scroll = CreateFrame("ScrollFrame", "SpellFlavorPresetsScroll", listBox, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 6, -6)
        scroll:SetPoint("BOTTOMRIGHT", -28, 6)

        local content = CreateFrame("Frame", nil, scroll)
        content:SetSize(400, 1)
        scroll:SetScrollChild(content)
        f.content = content
        f.rows = {}

        local emptyText = listBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        emptyText:SetPoint("CENTER")
        emptyText:SetText("No saved presets yet. Save one above to reuse it on any character.")
        f.emptyText = emptyText

        local status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        status:SetPoint("BOTTOMLEFT", 16, 16)
        status:SetPoint("RIGHT", -90, 0)
        status:SetJustifyH("LEFT")
        f.status = status

        local closeBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        closeBtn:SetSize(70, 22)
        closeBtn:SetPoint("BOTTOMRIGHT", -14, 12)
        closeBtn:SetText("Close")
        closeBtn:SetScript("OnClick", function() f:Hide() end)

        self.presetsModal = f
    end

    local f = self.presetsModal
    f.nameBox:SetText(entry.spellName or "")
    f.status:SetText("")
    self:RefreshPresetsModal()
    f:ClearAllPoints()
    f:SetPoint("CENTER", self.frame, "CENTER", 0, 0)
    f:Show()
    f:Raise()
end

-- ============================================================================
-- Modal 4: Import / Export Shareable Strings
-- ============================================================================
function UI:OpenIOModal()
    self:FlushFocusedEditBox()
    if not self.ioModal then
        local f = CreateModalFrame("SpellFlavorIOFrame", 490, 360, "Import / Export SpellFlavor")

        local expSelectedBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        expSelectedBtn:SetSize(130, 24)
        expSelectedBtn:SetPoint("TOPLEFT", 16, -42)
        expSelectedBtn:SetText("Export Selected")

        local expAllBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        expAllBtn:SetSize(112, 24)
        expAllBtn:SetPoint("LEFT", expSelectedBtn, "RIGHT", 8, 0)
        expAllBtn:SetText("Export All")

        local clearBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        clearBtn:SetSize(64, 24)
        clearBtn:SetPoint("LEFT", expAllBtn, "RIGHT", 8, 0)
        clearBtn:SetText("Clear")

        local boxFrame = CreateFrame("Frame", nil, f, ns.Compat.GetBackdropTemplate())
        boxFrame:SetPoint("TOPLEFT", 14, -74)
        boxFrame:SetPoint("BOTTOMRIGHT", -14, 68)
        ApplyPanelBackdrop(boxFrame)

        local scroll = CreateFrame("ScrollFrame", "SpellFlavorIOScroll", boxFrame, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 8, -8)
        scroll:SetPoint("BOTTOMRIGHT", -28, 8)

        local editBox = CreateFrame("EditBox", nil, scroll)
        editBox:SetMultiLine(true)
        editBox:SetFontObject("ChatFontNormal")
        editBox:SetWidth(420)
        editBox:SetAutoFocus(false)
        editBox:SetScript("OnEscapePressed", function(eb) eb:ClearFocus() end)
        scroll:SetScrollChild(editBox)
        WireMultiLineScroll(scroll, editBox)
        f.editBox = editBox

        boxFrame:EnableMouse(true)
        boxFrame:SetScript("OnMouseDown", function() editBox:SetFocus() end)

        local replaceCb = CreateCheckboxWithLabel(
            f,
            "Update existing spells with matching names",
            "Merge Behavior",
            "Checked: updates existing spells with the same name. Unchecked: adds imported spells as new entries."
        )
        replaceCb:SetPoint("BOTTOMLEFT", 14, 38)
        replaceCb:SetChecked(true)
        f.replaceCb = replaceCb

        local status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        status:SetPoint("BOTTOMLEFT", 16, 14)
        status:SetPoint("RIGHT", -190, 0)
        status:SetJustifyH("LEFT")
        f.status = status

        local closeBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        closeBtn:SetSize(74, 24)
        closeBtn:SetPoint("BOTTOMRIGHT", -14, 12)
        closeBtn:SetText("Close")
        closeBtn:SetScript("OnClick", function() f:Hide() end)

        local importBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        importBtn:SetSize(96, 24)
        importBtn:SetPoint("RIGHT", closeBtn, "LEFT", -8, 0)
        importBtn:SetText("Import")

        expSelectedBtn:SetScript("OnClick", function()
            local entry = self:GetSelectedSpell()
            local encoded, err = ns.Serializer.ExportSpell(entry)
            if encoded then
                editBox:SetText(encoded)
                editBox:SetFocus()
                editBox:HighlightText()
                status:SetText("Exported '" .. entry.spellName .. "' — press Ctrl+C to copy.")
                status:SetTextColor(0.35, 1, 0.45)
            else
                status:SetText(err or "Select a spell first.")
                status:SetTextColor(1, 0.35, 0.35)
            end
        end)

        expAllBtn:SetScript("OnClick", function()
            local all = ns:GetSortedSpells()
            local encoded, err = ns.Serializer.ExportProfile(all)
            if encoded then
                editBox:SetText(encoded)
                editBox:SetFocus()
                editBox:HighlightText()
                status:SetText(string.format("Exported %d spells — press Ctrl+C to copy.", #all))
                status:SetTextColor(0.35, 1, 0.45)
            else
                status:SetText(err or "No spells to export.")
                status:SetTextColor(1, 0.35, 0.35)
            end
        end)

        clearBtn:SetScript("OnClick", function()
            editBox:SetText("")
            status:SetText("")
            editBox:SetFocus()
        end)

        importBtn:SetScript("OnClick", function()
            local ok, parsedOrErr = ns.Serializer.ImportString(editBox:GetText())
            if not ok then
                status:SetText(parsedOrErr or "Invalid import string.")
                status:SetTextColor(1, 0.35, 0.35)
                return
            end
            local added, updated, firstKey = ns:ImportSpells(parsedOrErr, replaceCb:GetChecked() and true or false)
            if firstKey then
                self.selectedKey = firstKey
            end
            self:RefreshAll()
            local msg = string.format("Imported %d new, updated %d.", added, updated)
            status:SetText(msg .. " Click 'Sync All Macros' to create their macros.")
            status:SetTextColor(0.35, 1, 0.45)
            self:SetStatusMessage(msg, 0.35, 1, 0.45)
        end)

        self.ioModal = f
    end

    local f = self.ioModal
    f.status:SetText("Export a string above, or paste an 'SF1:...' string and click Import.")
    f.status:SetTextColor(0.75, 0.75, 0.8)
    f:ClearAllPoints()
    f:SetPoint("CENTER", self.frame, "CENTER", 0, 0)
    f:Show()
    f:Raise()
end

-- ============================================================================
-- Main Window
-- ============================================================================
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
    f:SetScript("OnHide", function()
        self:FlushFocusedEditBox()
        self:CloseSpellModals()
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
    version:SetText("v" .. (ns.version or "2.1.0"))

    local closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -4, -4)

    -- Header toolbar buttons (right-aligned next to close button)
    local ioBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    ioBtn:SetSize(98, 22)
    ioBtn:SetPoint("RIGHT", closeBtn, "LEFT", -6, 0)
    ioBtn:SetText("Import/Export")
    ioBtn:SetScript("OnClick", function() self:OpenIOModal() end)

    local filtersBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    filtersBtn:SetSize(84, 22)
    filtersBtn:SetPoint("RIGHT", ioBtn, "LEFT", -6, 0)
    filtersBtn:SetText("Quiet Zones")
    filtersBtn:SetScript("OnClick", function() self:OpenSettingsModal() end)

    local muteBtn = CreateStyledToggleButton(f, 76, 22, "Mute All", 0.72, 0.16, 0.16)
    muteBtn:SetPoint("RIGHT", filtersBtn, "LEFT", -6, 0)
    muteBtn:SetScript("OnClick", function()
        ns:ToggleMute(true)
    end)
    AttachTooltip(muteBtn, "Global Mute (/sf mute)", "Temporarily silence all SpellFlavor phrases across every spell.")
    self.muteBtn = muteBtn

    -- Left Pane: Configured Spells
    local leftPane = CreateFrame("Frame", nil, f, ns.Compat.GetBackdropTemplate())
    leftPane:SetPoint("TOPLEFT", 14, -44)
    leftPane:SetPoint("BOTTOMLEFT", 14, 14)
    leftPane:SetWidth(LEFT_WIDTH)
    ApplyPanelBackdrop(leftPane)

    local addSpellBtn = CreateFrame("Button", nil, leftPane, "UIPanelButtonTemplate")
    addSpellBtn:SetSize(LEFT_WIDTH - 16, 26)
    addSpellBtn:SetPoint("TOP", 0, -8)
    addSpellBtn:SetText("+ Add Spell")
    addSpellBtn:SetScript("OnClick", function()
        self:FlushFocusedEditBox()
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

    local syncAllBtn = CreateFrame("Button", nil, leftPane, "UIPanelButtonTemplate")
    syncAllBtn:SetSize(LEFT_WIDTH - 16, 24)
    syncAllBtn:SetPoint("BOTTOM", 0, 8)
    syncAllBtn:SetText("Sync All Macros")
    syncAllBtn:SetScript("OnClick", function()
        self:FlushFocusedEditBox()
        local ok, summary = ns:SyncAllMacros()
        if not ok then
            self:SetStatusMessage(summary.error or "Cannot sync macros right now.", 1, 0.5, 0.25)
            ns:Print(summary.error or "Cannot sync macros right now.")
        else
            local msg = string.format(
                "Synced: %d created, %d updated, %d up to date%s.",
                summary.created,
                summary.updated,
                summary.alreadySynced,
                (#summary.failed > 0) and (", " .. #summary.failed .. " failed") or ""
            )
            if #summary.failed > 0 then
                self:SetStatusMessage(msg, 1, 0.75, 0.25)
                ns:Print(msg .. " (" .. summary.failed[1].spellName .. ": " .. summary.failed[1].reason .. ")")
            else
                self:SetStatusMessage(msg, 0.35, 1, 0.45)
            end
            self:RefreshMacroState()
        end
    end)
    self.syncAllBtn = syncAllBtn

    local spellScroll = CreateFrame("ScrollFrame", "SpellFlavorSpellListScroll", leftPane, "UIPanelScrollFrameTemplate")
    spellScroll:SetPoint("TOPLEFT", 6, -40)
    spellScroll:SetPoint("BOTTOMRIGHT", -26, 38)

    local spellContent = CreateFrame("Frame", nil, spellScroll)
    spellContent:SetSize(LEFT_WIDTH - 38, 1)
    spellScroll:SetScrollChild(spellContent)
    self.spellContent = spellContent
    self.spellRows = {}

    local noSpellsHint = leftPane:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    noSpellsHint:SetPoint("CENTER", 0, 0)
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
    emptyEditor:SetWidth(360)
    emptyEditor:SetJustifyH("CENTER")
    emptyEditor:SetText("Select a spell on the left, click '+ Add Spell', or use 'Import/Export' to load a shared profile.")
    self.emptyEditor = emptyEditor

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
    spellTitle:SetPoint("RIGHT", -222, 0)
    spellTitle:SetJustifyH("LEFT")
    spellTitle:SetWordWrap(false)
    self.edTitle = spellTitle

    local keySubtext = editor:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    keySubtext:SetPoint("TOPLEFT", spellTitle, "BOTTOMLEFT", 0, -2)
    self.edKeySubtext = keySubtext

    local deleteBtn = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    deleteBtn:SetSize(58, 22)
    deleteBtn:SetPoint("TOPRIGHT", -12, -14)
    deleteBtn:SetText("Delete")
    deleteBtn:SetScript("OnClick", function()
        self:FlushFocusedEditBox()
        local entry = self:GetSelectedSpell()
        if not entry then return end
        if StaticPopup_Show then
            StaticPopup_Show("SPELLFLAVOR_CONFIRM_DELETE", entry.spellName, nil, { key = entry.key })
        else
            ns:RemoveSpell(entry.key, false)
            self:OnSpellDeleted(entry.key)
        end
    end)

    local presetsBtn = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    presetsBtn:SetSize(64, 22)
    presetsBtn:SetPoint("RIGHT", deleteBtn, "LEFT", -6, 0)
    presetsBtn:SetText("Presets")
    presetsBtn:SetScript("OnClick", function() self:OpenPresetsModal() end)
    AttachTooltip(presetsBtn, "Account-Wide Presets", "Save or load reusable phrase packs across all your characters.")

    local enabledCheck = CreateFrame("CheckButton", nil, editor, "UICheckButtonTemplate")
    enabledCheck:SetSize(22, 22)
    enabledCheck:SetPoint("RIGHT", presetsBtn, "LEFT", -52, 0)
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

    -- Settings Box (Chance, Cooldown, Channel, Behavior Toggles)
    local settingsBox = CreateFrame("Frame", nil, editor, ns.Compat.GetBackdropTemplate())
    settingsBox:SetPoint("TOPLEFT", 12, -52)
    settingsBox:SetPoint("TOPRIGHT", -12, -52)
    settingsBox:SetHeight(116)
    ApplyPanelBackdrop(settingsBox)

    -- Row 1: Chance slider + % + Cooldown
    local chanceLabel = settingsBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    chanceLabel:SetPoint("TOPLEFT", 10, -14)
    chanceLabel:SetText("Chance:")

    local chanceSlider = CreateCustomSlider(settingsBox, 162, 0, 100, 1)
    chanceSlider:SetPoint("LEFT", chanceLabel, "RIGHT", 8, 0)
    self.edChanceSlider = chanceSlider

    local chanceBox = CreateFrame("EditBox", nil, settingsBox, "InputBoxTemplate")
    chanceBox:SetSize(40, 20)
    chanceBox:SetPoint("LEFT", chanceSlider, "RIGHT", 10, 0)
    chanceBox:SetAutoFocus(false)
    chanceBox:SetJustifyH("CENTER")
    self.edChanceBox = chanceBox

    local pctSign = settingsBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pctSign:SetPoint("LEFT", chanceBox, "RIGHT", 3, 0)
    pctSign:SetText("%")

    local cdLabel = settingsBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    cdLabel:SetPoint("LEFT", pctSign, "RIGHT", 14, 0)
    cdLabel:SetText("Cooldown:")

    local cdBox = CreateFrame("EditBox", nil, settingsBox, "InputBoxTemplate")
    cdBox:SetSize(40, 20)
    cdBox:SetPoint("LEFT", cdLabel, "RIGHT", 8, 0)
    cdBox:SetAutoFocus(false)
    cdBox:SetJustifyH("CENTER")
    self.edCooldownBox = cdBox

    local cdUnit = settingsBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cdUnit:SetPoint("LEFT", cdBox, "RIGHT", 4, 0)
    cdUnit:SetText("sec")

    chanceSlider:SetScript("OnValueChanged", function(_, value)
        if self.suppressSync then return end
        local entry = self:GetSelectedSpell()
        if not entry then return end
        local rounded = ns.Engine.ClampChance(math.floor(value + 0.5))
        if rounded == entry.chance then return end
        entry.chance = rounded
        self.suppressSync = true
        chanceBox:SetText(tostring(entry.chance))
        self.suppressSync = false
        self:UpdateSelectedSpellRowSummary()
        self:RefreshHint()
    end)

    local function CommitChanceBox(eb)
        if self.suppressSync then return end
        local entry = self:GetSelectedSpell()
        if not entry or (eb and eb.boundKey and eb.boundKey ~= entry.key) then return end
        local val = ns.Engine.ClampChance(chanceBox:GetText())
        entry.chance = val
        self.suppressSync = true
        chanceBox:SetText(tostring(val))
        chanceSlider:SetValue(val)
        self.suppressSync = false
        self:UpdateSelectedSpellRowSummary()
        self:RefreshHint()
    end
    chanceBox:SetScript("OnEnterPressed", function(eb) CommitChanceBox(eb); eb:ClearFocus() end)
    chanceBox:SetScript("OnEditFocusLost", CommitChanceBox)
    chanceBox:SetScript("OnEscapePressed", function(eb)
        local entry = self:GetSelectedSpell()
        self.suppressSync = true
        if entry then eb:SetText(tostring(entry.chance)) end
        eb:ClearFocus()
        self.suppressSync = false
    end)

    local function CommitCooldownBox(eb)
        if self.suppressSync then return end
        local entry = self:GetSelectedSpell()
        if not entry or (eb and eb.boundKey and eb.boundKey ~= entry.key) then return end
        local val = ns.Engine.ClampCooldown(cdBox:GetText())
        entry.cooldown = val
        self.suppressSync = true
        cdBox:SetText(tostring(val))
        self.suppressSync = false
    end
    cdBox:SetScript("OnEnterPressed", function(eb) CommitCooldownBox(eb); eb:ClearFocus() end)
    cdBox:SetScript("OnEditFocusLost", CommitCooldownBox)
    cdBox:SetScript("OnEscapePressed", function(eb)
        local entry = self:GetSelectedSpell()
        self.suppressSync = true
        if entry then eb:SetText(tostring(entry.cooldown)) end
        eb:ClearFocus()
        self.suppressSync = false
    end)

    -- Row 2: Channel buttons (Say, Yell, Emote, Party, Raid, Instance)
    local channelLabel = settingsBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    channelLabel:SetPoint("TOPLEFT", 10, -48)
    channelLabel:SetText("Channel:")

    self.channelButtons = {}
    local prevBtn = nil
    for i = 1, #ns.Engine.CHANNEL_LIST do
        local ch = ns.Engine.CHANNEL_LIST[i]
        local shortLabel = ns.Engine.CHANNEL_SHORT_LABELS[ch] or ch
        local btnWidth = (ch == "INSTANCE_CHAT") and 64 or 54
        local btn = CreateStyledToggleButton(settingsBox, btnWidth, 22, shortLabel)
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

    -- Row 3: Behavior Toggles (Require Ready, No Repeat, Fallback to Say)
    local readyCb = CreateCheckboxWithLabel(
        settingsBox,
        "Require Ready",
        "Spell Readiness Check",
        "Only roll when the spell is off cooldown, usable, in range, and you are not already casting."
    )
    readyCb:SetPoint("TOPLEFT", 8, -82)
    readyCb:SetScript("OnClick", function(cb)
        local entry = self:GetSelectedSpell()
        if not entry then return end
        entry.requireReady = cb:GetChecked() and true or false
    end)
    self.edRequireReady = readyCb

    local noRepeatCb = CreateCheckboxWithLabel(
        settingsBox,
        "No Repeat",
        "Shuffle Bag (No Repeat)",
        "Cycles through all phrases before reshuffling so the same phrase won't fire twice in a row."
    )
    noRepeatCb:SetPoint("LEFT", readyCb.label, "RIGHT", 18, 0)
    noRepeatCb:SetScript("OnClick", function(cb)
        local entry = self:GetSelectedSpell()
        if not entry then return end
        entry.noRepeat = cb:GetChecked() and true or false
        ns.Engine.ResetShuffleBag(entry.key)
    end)
    self.edNoRepeat = noRepeatCb

    local fallbackCb = CreateCheckboxWithLabel(
        settingsBox,
        "Fallback to Say",
        "Solo Group-Channel Fallback",
        "When using Party, Raid, or Instance chat while solo, fall back to /say instead of staying quiet."
    )
    fallbackCb:SetPoint("LEFT", noRepeatCb.label, "RIGHT", 18, 0)
    fallbackCb:SetScript("OnClick", function(cb)
        local entry = self:GetSelectedSpell()
        if not entry then return end
        entry.fallbackToSay = cb:GetChecked() and true or false
    end)
    self.edFallbackToSay = fallbackCb

    -- Phrases Section
    local phrasesHeader = editor:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    phrasesHeader:SetPoint("TOPLEFT", settingsBox, "BOTTOMLEFT", 2, -10)
    phrasesHeader:SetText("Flavor Phrases")
    self.edPhrasesHeader = phrasesHeader

    local testBtn = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    testBtn:SetSize(92, 20)
    testBtn:SetPoint("TOPRIGHT", settingsBox, "BOTTOMRIGHT", 0, -8)
    testBtn:SetText("Test Preview")
    testBtn:SetScript("OnClick", function()
        local entry = self:GetSelectedSpell()
        if not entry then return end
        local isShift = IsShiftKeyDown and IsShiftKeyDown()
        ns:TestSpell(entry.key, not isShift)
    end)
    AttachTooltip(testBtn, "Test Phrase Preview", "Click: preview a random phrase locally.\nShift-Click: simulate a full % chance roll.")

    local bulkBtn = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    bulkBtn:SetSize(74, 20)
    bulkBtn:SetPoint("RIGHT", testBtn, "LEFT", -6, 0)
    bulkBtn:SetText("Bulk Add")
    bulkBtn:SetScript("OnClick", function() self:OpenBulkModal() end)
    AttachTooltip(bulkBtn, "Bulk Add Phrases", "Paste multiple phrases at once (one phrase per line).")

    local tokenHint = editor:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    tokenHint:SetPoint("TOPLEFT", phrasesHeader, "BOTTOMLEFT", 0, -2)
    tokenHint:SetText("Tokens: %t target/mouseover   %m mouseover   %f focus   %s spell   %p player")

    local phrasesBox = CreateFrame("Frame", nil, editor, ns.Compat.GetBackdropTemplate())
    phrasesBox:SetPoint("TOPLEFT", settingsBox, "BOTTOMLEFT", 0, -42)
    phrasesBox:SetPoint("TOPRIGHT", settingsBox, "BOTTOMRIGHT", 0, -42)
    phrasesBox:SetHeight(134)
    ApplyPanelBackdrop(phrasesBox)

    local phraseScroll = CreateFrame("ScrollFrame", "SpellFlavorPhraseScroll", phrasesBox, "UIPanelScrollFrameTemplate")
    phraseScroll:SetPoint("TOPLEFT", 6, -6)
    phraseScroll:SetPoint("BOTTOMRIGHT", -26, 6)

    local phraseContent = CreateFrame("Frame", nil, phraseScroll)
    phraseContent:SetSize(420, 1)
    phraseScroll:SetScrollChild(phraseContent)
    self.phraseContent = phraseContent
    self.phraseRows = {}

    local noPhrasesText = phrasesBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    noPhrasesText:SetPoint("CENTER")
    noPhrasesText:SetText("No phrases yet. Type one below or click 'Bulk Add'.")
    self.noPhrasesText = noPhrasesText

    -- Add Phrase Row
    local newPhraseBox = CreateFrame("EditBox", nil, editor, "InputBoxTemplate")
    newPhraseBox:SetPoint("TOPLEFT", phrasesBox, "BOTTOMLEFT", 6, -6)
    newPhraseBox:SetSize(328, 22)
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
        ns.Engine.ResetShuffleBag(entry.key)
        newPhraseBox:SetText("")
        self:SetStatusMessage("")
        self:RefreshPhrases()
        self:UpdateSelectedSpellRowSummary()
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
    mNameBox:SetSize(134, 20)
    mNameBox:SetPoint("LEFT", mNameLabel, "RIGHT", 8, 0)
    mNameBox:SetAutoFocus(false)
    mNameBox:SetMaxLetters(ns.MacroManager.MAX_NAME_LENGTH)
    self.edMacroName = mNameBox

    local function CommitMacroName(eb)
        if self.suppressSync then return end
        local entry = self:GetSelectedSpell()
        if not entry or (eb and eb.boundKey and eb.boundKey ~= entry.key) then return end
        entry.macro.name = ns.MacroManager.SanitizeMacroName(mNameBox:GetText(), entry.spellName)
        self.suppressSync = true
        mNameBox:SetText(entry.macro.name)
        self.suppressSync = false
        self:RefreshMacroState()
    end
    mNameBox:SetScript("OnEnterPressed", function(eb) CommitMacroName(eb); eb:ClearFocus() end)
    mNameBox:SetScript("OnEditFocusLost", CommitMacroName)
    mNameBox:SetScript("OnEscapePressed", function(eb)
        local entry = self:GetSelectedSpell()
        self.suppressSync = true
        if entry then eb:SetText(entry.macro.name or "") end
        eb:ClearFocus()
        self.suppressSync = false
    end)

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
    slotUsageText:SetPoint("LEFT", acctScopeBtn, "RIGHT", 10, 0)
    self.edSlotUsage = slotUsageText

    -- Mouseover Cast Row
    local mouseoverCb = CreateCheckboxWithLabel(
        macroBox,
        "Mouseover Cast",
        "Mouseover Cast",
        "Wraps your cast line with [@mouseover,...][] so casting over unit frames or characters targets your mouseover first and falls back to your normal target.\n\nAlso makes %t resolve to your mouseover target."
    )
    mouseoverCb:SetPoint("TOPLEFT", 8, -55)
    mouseoverCb:SetScript("OnClick", function(cb)
        self:FlushFocusedEditBox()
        local entry = self:GetSelectedSpell()
        if not entry then return end
        if cb:GetChecked() then
            entry.macro.mouseover = ns.MacroManager.DetectDefaultMouseoverMode(entry.spellName)
        else
            entry.macro.mouseover = false
        end
        self:RefreshMouseoverControls(entry.macro.mouseover, entry.macro.castLine)
        self:RefreshMacroState()
    end)
    self.edMouseoverCb = mouseoverCb

    local moTargetLabel = macroBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    moTargetLabel:SetPoint("LEFT", mouseoverCb.label, "RIGHT", 14, 0)
    moTargetLabel:SetText("Target:")
    self.edMouseoverModeLabel = moTargetLabel

    local moManualNote = macroBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    moManualNote:SetPoint("LEFT", mouseoverCb.label, "RIGHT", 14, 0)
    moManualNote:SetText("(Using manual @mouseover from Cast line)")
    moManualNote:Hide()
    self.edMouseoverManualNote = moManualNote

    self.edMouseoverModeBtns = {}
    local prevMoBtn = nil
    for i = 1, #ns.MacroManager.MOUSEOVER_MODES do
        local mode = ns.MacroManager.MOUSEOVER_MODES[i]
        local label = ns.MacroManager.MOUSEOVER_LABELS[mode] or mode
        local tip = ns.MacroManager.MOUSEOVER_TOOLTIPS[mode]
        local btn = CreateStyledToggleButton(macroBox, 44, 19, label)
        if prevMoBtn then
            btn:SetPoint("LEFT", prevMoBtn, "RIGHT", 3, 0)
        else
            btn:SetPoint("LEFT", moTargetLabel, "RIGHT", 6, 0)
        end
        btn:SetScript("OnClick", function()
            self:FlushFocusedEditBox()
            local entry = self:GetSelectedSpell()
            if not entry then return end
            entry.macro.mouseover = mode
            self:RefreshMouseoverControls(mode, entry.macro.castLine)
            self:RefreshMacroState()
        end)
        AttachTooltip(btn, "Mouseover Mode: " .. label, tip)
        self.edMouseoverModeBtns[mode] = btn
        prevMoBtn = btn
    end

    -- Cast Line Row
    local castLabel = macroBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    castLabel:SetPoint("TOPLEFT", 10, -84)
    castLabel:SetText("Cast:")

    local castBox = CreateFrame("EditBox", nil, macroBox, "InputBoxTemplate")
    castBox:SetPoint("LEFT", castLabel, "RIGHT", 12, 0)
    castBox:SetPoint("RIGHT", macroBox, "RIGHT", -12, 0)
    castBox:SetHeight(20)
    castBox:SetAutoFocus(false)
    self.edCastLine = castBox

    local function CommitCastLine(eb)
        if self.suppressSync then return end
        local entry = self:GetSelectedSpell()
        if not entry or (eb and eb.boundKey and eb.boundKey ~= entry.key) then return end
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
    castBox:SetScript("OnEditFocusGained", function(eb)
        local entry = self:GetSelectedSpell()
        eb.originalValue = entry and entry.macro and entry.macro.castLine or ""
    end)
    castBox:SetScript("OnTextChanged", function(eb)
        if self.suppressSync then return end
        local entry = self:GetSelectedSpell()
        if not entry or (eb.boundKey and eb.boundKey ~= entry.key) then return end
        entry.macro.castLine = eb:GetText() or ""
        self:RefreshMouseoverControls(entry.macro.mouseover, entry.macro.castLine)
        self:RefreshMacroPreviewOnly()
    end)
    castBox:SetScript("OnEnterPressed", function(eb) CommitCastLine(eb); eb:ClearFocus() end)
    castBox:SetScript("OnEditFocusLost", CommitCastLine)
    castBox:SetScript("OnEscapePressed", function(eb)
        local entry = self:GetSelectedSpell()
        self.suppressSync = true
        if entry and eb.originalValue ~= nil then
            entry.macro.castLine = eb.originalValue
            eb:SetText(eb.originalValue)
        end
        eb:ClearFocus()
        self.suppressSync = false
        if entry then
            self:RefreshMouseoverControls(entry.macro.mouseover, entry.macro.castLine)
        end
        self:RefreshMacroPreviewOnly()
    end)

    -- Live Macro Body Preview + Action Row
    local previewBox = CreateFrame("Frame", nil, macroBox, ns.Compat.GetBackdropTemplate())
    previewBox:SetPoint("TOPLEFT", 10, -108)
    previewBox:SetPoint("BOTTOMRIGHT", -168, 26)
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
    saveMacroBtn:SetPoint("TOPRIGHT", -48, -112)
    saveMacroBtn:SetText("Create Macro")
    saveMacroBtn:SetScript("OnClick", function()
        self:FlushFocusedEditBox()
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
    end)
    self.edSaveMacroBtn = saveMacroBtn

    -- Draggable Macro Icon Button
    local dragBtn = CreateFrame("Button", nil, macroBox, ns.Compat.GetBackdropTemplate())
    dragBtn:SetSize(34, 34)
    dragBtn:SetPoint("TOPRIGHT", -10, -109)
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
        if status == "CONFLICT" then
            GameTooltip:AddLine("Macro name conflict — rename this macro first.", 1, 0.35, 0.35)
        elseif status == "NOT_CREATED" or status == "INVALID" then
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

function UI:RefreshMouseoverControls(mode, castLine)
    local normalized = ns.MacroManager.NormalizeMouseoverMode(mode)
    local hasManualMo = ns.Engine.InferMouseoverModeFromCastLine(castLine) ~= nil
    if self.edMouseoverCb then
        self.edMouseoverCb:SetChecked(normalized and true or false)
    end
    local showPills = (normalized ~= false) and (not hasManualMo)
    if self.edMouseoverModeLabel then
        if showPills then
            self.edMouseoverModeLabel:Show()
        else
            self.edMouseoverModeLabel:Hide()
        end
    end
    if self.edMouseoverManualNote then
        if normalized and hasManualMo then
            self.edMouseoverManualNote:Show()
        else
            self.edMouseoverManualNote:Hide()
        end
    end
    if self.edMouseoverModeBtns then
        for m, btn in pairs(self.edMouseoverModeBtns) do
            if showPills then
                btn:Show()
                btn:SetSelected(m == normalized)
            else
                btn:Hide()
            end
        end
    end
end

function UI:RefreshChannelButtons(activeChannel)
    if not self.channelButtons then return end
    for ch, btn in pairs(self.channelButtons) do
        btn:SetSelected(ch == activeChannel)
    end
    local isGroup = (activeChannel == "PARTY" or activeChannel == "RAID" or activeChannel == "INSTANCE_CHAT")
    if self.edFallbackToSay then
        if isGroup then
            self.edFallbackToSay:Show()
            self.edFallbackToSay.label:Show()
        else
            self.edFallbackToSay:Hide()
            self.edFallbackToSay.label:Hide()
        end
    end
end

function UI:RefreshHint()
    local entry = self:GetSelectedSpell()
    if not (entry and self.edHint) then
        return
    end
    local valid = ns.Engine.GetValidPhrases(entry.phrases)
    if ns:IsMuted() then
        self.edHint:SetText("Global Mute is ON — click 'MUTED' in the header or type /sf mute to unmute.")
        self.edHint:SetTextColor(1, 0.4, 0.4)
    elseif not entry.enabled then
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

function UI:UpdateSelectedSpellRowSummary()
    local entry = self:GetSelectedSpell()
    if not (entry and self.spellRows) then
        return
    end
    for i = 1, #self.spellRows do
        local row = self.spellRows[i]
        if row and row:IsShown() and row.entryKey == entry.key then
            local phraseCount = #ns.Engine.GetValidPhrases(entry.phrases)
            row.subText:SetText(string.format("%g%%  |  %d %s", entry.chance, phraseCount, phraseCount == 1 and "phrase" or "phrases"))
            break
        end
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
            nameText:SetPoint("RIGHT", -24, 0)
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

        row.entryKey = entry.key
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
        elseif status == "CONFLICT" or status == "INVALID" then
            row.statusDot:SetText("|cffff4444*|r")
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

    if self.syncAllBtn then
        if #spells == 0 or ns.Compat.InCombatLockdown() then
            self.syncAllBtn:Disable()
        else
            self.syncAllBtn:Enable()
        end
    end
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
            row:SetSize(418, PHRASE_ROW_HEIGHT)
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
        row.editBox.boundKey = entry.key
        row.editBox:SetText(phrases[i] or "")
        row.editBox:SetCursorPosition(0)

        local index = i
        local boundKey = entry.key
        local function CommitRowEdit(eb)
            if self.suppressSync then return end
            local currentEntry = self:GetSelectedSpell()
            if not currentEntry or currentEntry.key ~= boundKey then return end
            if index > #currentEntry.phrases then return end
            local ok, cleanedOrErr = ns.Engine.ValidatePhrase(eb:GetText())
            if ok then
                if cleanedOrErr == currentEntry.phrases[index] then
                    eb:SetText(cleanedOrErr)
                    return
                end
                currentEntry.phrases[index] = cleanedOrErr
                eb:SetText(cleanedOrErr)
                ns.Engine.ResetShuffleBag(currentEntry.key)
                self:UpdateSelectedSpellRowSummary()
                self:RefreshHint()
            else
                eb:SetText(currentEntry.phrases[index] or "")
                self:SetStatusMessage(cleanedOrErr, 1, 0.35, 0.35)
            end
        end

        row.editBox:SetScript("OnEnterPressed", function(eb) CommitRowEdit(eb); eb:ClearFocus() end)
        row.editBox:SetScript("OnEditFocusLost", CommitRowEdit)
        row.editBox:SetScript("OnEscapePressed", function(eb)
            local currentEntry = self:GetSelectedSpell()
            self.suppressSync = true
            if currentEntry and currentEntry.key == boundKey then
                eb:SetText(currentEntry.phrases[index] or "")
            end
            eb:ClearFocus()
            self.suppressSync = false
        end)

        row.delBtn:SetScript("OnClick", function()
            self:FlushFocusedEditBox()
            local currentEntry = self:GetSelectedSpell()
            if not currentEntry or currentEntry.key ~= boundKey then return end
            table.remove(currentEntry.phrases, index)
            ns.Engine.ResetShuffleBag(currentEntry.key)
            self:RefreshPhrases()
            self:UpdateSelectedSpellRowSummary()
            self:RefreshHint()
        end)

        row:Show()
    end

    for i = #phrases + 1, #self.phraseRows do
        self.phraseRows[i]:Hide()
    end

    self.phraseContent:SetHeight(math.max(1, #phrases * PHRASE_ROW_HEIGHT))
end

function UI:UpdateMacroActionWidgets(entry, status, valid)
    local inCombat = ns.Compat.InCombatLockdown()
    if self.edSyncBadge and self.edSaveMacroBtn then
        if inCombat then
            self.edSyncBadge:SetText("|cffff9933Unavailable in combat|r")
            self.edSaveMacroBtn:Disable()
        elseif not valid or status == "INVALID" then
            self.edSyncBadge:SetText("|cffff4444Macro Too Long|r")
            self.edSaveMacroBtn:SetText("Create Macro")
            self.edSaveMacroBtn:Disable()
        elseif status == "SYNCED" then
            self.edSyncBadge:SetText("|cff44dd66Synced|r")
            self.edSaveMacroBtn:SetText("Update Macro")
            self.edSaveMacroBtn:Enable()
        elseif status == "OUT_OF_SYNC" then
            self.edSyncBadge:SetText("|cffffcc33Out of Sync|r")
            self.edSaveMacroBtn:SetText("Update Macro")
            self.edSaveMacroBtn:Enable()
        elseif status == "CONFLICT" then
            self.edSyncBadge:SetText("|cffff4444Name Conflict|r")
            self.edSaveMacroBtn:SetText("Create Macro")
            self.edSaveMacroBtn:Disable()
        else
            self.edSyncBadge:SetText("|cff9999a5Not Created|r")
            self.edSaveMacroBtn:SetText("Create Macro")
            self.edSaveMacroBtn:Enable()
        end
    end

    if self.edDragBtn and entry then
        self.edDragBtn.icon:SetTexture(entry.icon or 134400)
        if status == "SYNCED" or status == "OUT_OF_SYNC" then
            self.edDragBtn.icon:SetDesaturated(false)
            self.edDragBtn:SetAlpha(1.0)
        else
            self.edDragBtn.icon:SetDesaturated(true)
            self.edDragBtn:SetAlpha(0.5)
        end
    end
end

function UI:RefreshMacroPreviewOnly()
    local entry = self:GetSelectedSpell()
    if not (entry and self.edMacroPreview) then
        return nil
    end
    local body, byteLen, valid = ns.MacroManager.BuildMacroBody(entry)
    self.edMacroPreview:SetText(body)
    self.edMacroBytes:SetText(string.format("%d / %d", byteLen, ns.MacroManager.MAX_BODY_LENGTH))
    if valid then
        self.edMacroBytes:SetTextColor(0.65, 0.65, 0.7)
    else
        self.edMacroBytes:SetTextColor(1, 0.3, 0.3)
    end

    local status = valid and ns.MacroManager.GetSyncStatus(entry) or "INVALID"
    self:UpdateMacroActionWidgets(entry, status, valid)
    return status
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
    self.edChanceBox.boundKey = entry.key
    self.edChanceBox:SetText(tostring(entry.chance))
    self.edCooldownBox.boundKey = entry.key
    self.edCooldownBox:SetText(tostring(entry.cooldown))
    self.edRequireReady:SetChecked(entry.requireReady ~= false)
    self.edNoRepeat:SetChecked(entry.noRepeat ~= false)
    self.edFallbackToSay:SetChecked(entry.fallbackToSay and true or false)
    self.edMacroName.boundKey = entry.key
    self.edMacroName:SetText(entry.macro.name or "")
    self.edCastLine.boundKey = entry.key
    self.edCastLine:SetText(entry.macro.castLine or "")
    self.suppressSync = false

    self:RefreshChannelButtons(entry.channel)
    self:RefreshMouseoverControls(entry.macro.mouseover, entry.macro.castLine)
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
    self:RefreshHeaderState()
    self:RefreshSpellList()
    self:RefreshEditor()
end

function UI:Show()
    local f = self:CreateMainFrame()
    f:Show()
    self:RefreshAll()
end

function UI:Hide()
    self:FlushFocusedEditBox()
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
