local _, ns = ...
ns = ns or {}

local SpellPicker = {}
ns.SpellPicker = SpellPicker

local ROW_HEIGHT = 28
local PICKER_WIDTH = 380
local PICKER_HEIGHT = 460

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

local function ApplySubBackdrop(frame)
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

local function BuildExistingSpellLookup()
    local map = {}
    if not (ns.charDB and ns.charDB.spells) then
        return map
    end
    for _, entry in pairs(ns.charDB.spells) do
        if type(entry) == "table" and type(entry.spellName) == "string" then
            map[entry.spellName:lower()] = entry
        end
    end
    return map
end

function SpellPicker:CreateFrame()
    if self.frame then
        return self.frame
    end

    local f = CreateFrame("Frame", "SpellFlavorPickerFrame", UIParent, ns.Compat.GetBackdropTemplate())
    f:SetSize(PICKER_WIDTH, PICKER_HEIGHT)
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
        table.insert(UISpecialFrames, "SpellFlavorPickerFrame")
    end

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -14)
    title:SetText("Add Spell from Spellbook")

    local closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -4, -4)

    -- Search box
    local searchLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    searchLabel:SetPoint("TOPLEFT", 16, -44)
    searchLabel:SetText("Search:")

    local searchBox = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    searchBox:SetSize(PICKER_WIDTH - 92, 22)
    searchBox:SetPoint("LEFT", searchLabel, "RIGHT", 10, 0)
    searchBox:SetAutoFocus(false)
    searchBox:SetScript("OnTextChanged", function(editBox)
        self:RefreshList(editBox:GetText())
    end)
    searchBox:SetScript("OnEscapePressed", function(editBox)
        editBox:ClearFocus()
    end)
    self.searchBox = searchBox

    -- Scroll container
    local listBox = CreateFrame("Frame", nil, f, ns.Compat.GetBackdropTemplate())
    listBox:SetPoint("TOPLEFT", 14, -72)
    listBox:SetPoint("BOTTOMRIGHT", -14, 96)
    ApplySubBackdrop(listBox)

    local scrollFrame = CreateFrame("ScrollFrame", "SpellFlavorPickerScrollFrame", listBox, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", 6, -6)
    scrollFrame:SetPoint("BOTTOMRIGHT", -28, 6)

    local content = CreateFrame("Frame", nil, scrollFrame)
    content:SetSize(PICKER_WIDTH - 68, 1)
    scrollFrame:SetScrollChild(content)

    self.scrollFrame = scrollFrame
    self.content = content
    self.rows = {}

    local emptyText = listBox:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    emptyText:SetPoint("CENTER")
    emptyText:SetText("No matching spells found.")
    emptyText:Hide()
    self.emptyText = emptyText

    -- Custom spell fallback footer
    local customLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    customLabel:SetPoint("BOTTOMLEFT", 16, 66)
    customLabel:SetText("Or enter a spell name manually (pets, racials, custom macros):")

    local customBox = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    customBox:SetSize(PICKER_WIDTH - 122, 24)
    customBox:SetPoint("BOTTOMLEFT", 20, 34)
    customBox:SetAutoFocus(false)
    self.customBox = customBox

    local function SubmitCustom()
        local rawName = ns.Engine.Trim(customBox:GetText() or "")
        if rawName == "" then
            return
        end
        local info = ns.Compat.GetSpellInfo(rawName)
        local payload = {
            spellName = (info and info.name) or rawName,
            spellID = info and info.spellID or nil,
            icon = (info and info.icon) or 134400,
        }
        customBox:SetText("")
        customBox:ClearFocus()
        self:SelectSpell(payload)
    end

    customBox:SetScript("OnEnterPressed", SubmitCustom)
    customBox:SetScript("OnEscapePressed", function(editBox)
        editBox:ClearFocus()
    end)

    local addCustomBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    addCustomBtn:SetSize(84, 24)
    addCustomBtn:SetPoint("LEFT", customBox, "RIGHT", 8, 0)
    addCustomBtn:SetText("Add")
    addCustomBtn:SetScript("OnClick", SubmitCustom)

    local hint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("BOTTOMLEFT", 16, 12)
    hint:SetText("Click a spell to add it. Already-added spells jump to their editor.")

    self.frame = f
    return f
end

function SpellPicker:GetOrCreateRow(index)
    local row = self.rows[index]
    if row then
        return row
    end

    row = CreateFrame("Button", nil, self.content)
    row:SetSize(PICKER_WIDTH - 70, ROW_HEIGHT)
    row:SetPoint("TOPLEFT", 0, -((index - 1) * ROW_HEIGHT))

    local bg = row:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(1, 1, 1, 0.04)
    row.bg = bg

    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(0.3, 0.6, 1.0, 0.22)

    local icon = row:CreateTexture(nil, "ARTWORK")
    icon:SetSize(22, 22)
    icon:SetPoint("LEFT", 4, 0)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.icon = icon

    local nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    nameText:SetPoint("LEFT", icon, "RIGHT", 8, 0)
    nameText:SetPoint("RIGHT", -64, 0)
    nameText:SetJustifyH("LEFT")
    nameText:SetWordWrap(false)
    row.nameText = nameText

    local badge = row:CreateFontString(nil, "OVERLAY", "GameFontGreenSmall")
    badge:SetPoint("RIGHT", -6, 0)
    badge:SetText("Added")
    badge:Hide()
    row.badge = badge

    self.rows[index] = row
    return row
end

function SpellPicker:SelectSpell(spellPayload)
    if self.onSelect then
        self.onSelect(spellPayload)
    end
    if self.frame then
        self.frame:Hide()
    end
end

function SpellPicker:RefreshList(filterText)
    local source = self.cachedSpells or ns.Compat.GetPlayerSpellbookSpells()
    local spells = ns.SpellBook.FilterSpells(source, filterText or "")
    local existingByLower = BuildExistingSpellLookup()
    for i = 1, #spells do
        local spell = spells[i]
        local row = self:GetOrCreateRow(i)
        row.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.04 or 0.01)
        row.icon:SetTexture(spell.icon or 134400)
        row.nameText:SetText(spell.name)

        local existing = spell.name and existingByLower[spell.name:lower()] or nil
        if existing then
            row.badge:Show()
            row.nameText:SetTextColor(0.75, 0.85, 0.75)
        else
            row.badge:Hide()
            row.nameText:SetTextColor(1, 1, 1)
        end

        row:SetScript("OnClick", function()
            if existing then
                self:SelectSpell({ existingKey = existing.key })
            else
                self:SelectSpell({
                    spellName = spell.name,
                    spellID = spell.spellID,
                    icon = spell.icon,
                })
            end
        end)
        row:Show()
    end

    for i = #spells + 1, #self.rows do
        self.rows[i]:Hide()
    end

    self.content:SetHeight(math.max(1, #spells * ROW_HEIGHT))
    if #spells == 0 then
        self.emptyText:Show()
    else
        self.emptyText:Hide()
    end
end

function SpellPicker:Open(onSelect, anchorFrame)
    local f = self:CreateFrame()
    self.onSelect = onSelect
    self.cachedSpells = ns.Compat.GetPlayerSpellbookSpells()
    self.searchBox:SetText("")
    self.customBox:SetText("")
    self:RefreshList("")

    f:ClearAllPoints()
    if anchorFrame then
        f:SetPoint("CENTER", anchorFrame, "CENTER", 20, 0)
    else
        f:SetPoint("CENTER")
    end
    f:Show()
    f:Raise()
end

return SpellPicker
