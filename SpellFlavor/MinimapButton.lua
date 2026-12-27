local _, ns = ...
ns = ns or {}

local MinimapButton = {}
ns.MinimapButton = MinimapButton

local ICON_TEXTURE = "Interface\\Icons\\INV_Misc_Book_09"
local atan2 = math.atan2 or math.atan

-- Standard WoW GetMinimapShape() quadrant map: true = round, false = square
-- Quadrants: { Q1 (+x,+y), Q2 (-x,+y), Q3 (-x,-y), Q4 (+x,-y) }
local MINIMAP_SHAPES = {
    ["ROUND"] = { true, true, true, true },
    ["SQUARE"] = { false, false, false, false },
    ["CORNER-TOPLEFT"] = { false, false, false, true },
    ["CORNER-TOPRIGHT"] = { false, false, true, false },
    ["CORNER-BOTTOMLEFT"] = { false, true, false, false },
    ["CORNER-BOTTOMRIGHT"] = { true, false, false, false },
    ["SIDE-LEFT"] = { false, true, true, false },
    ["SIDE-RIGHT"] = { true, false, false, true },
    ["SIDE-TOP"] = { false, false, true, true },
    ["SIDE-BOTTOM"] = { true, true, false, false },
    ["TRICORNER-TOPLEFT"] = { false, true, true, true },
    ["TRICORNER-TOPRIGHT"] = { true, false, true, true },
    ["TRICORNER-BOTTOMLEFT"] = { true, true, false, true },
    ["TRICORNER-BOTTOMRIGHT"] = { true, true, true, false },
}

function MinimapButton:UpdatePosition()
    if not (self.button and _G and _G.Minimap) then
        return
    end
    local angle = (ns.db and ns.db.minimap and ns.db.minimap.angle) or 220
    local rad = math.rad(angle)
    local cos = math.cos(rad)
    local sin = math.sin(rad)
    local radius = ((_G.Minimap:GetWidth() or 140) / 2) + 6

    local shape = (_G.GetMinimapShape and _G.GetMinimapShape()) or "ROUND"
    local quadTable = MINIMAP_SHAPES[shape] or MINIMAP_SHAPES["ROUND"]
    local quadIdx = 1
    if cos < 0 and sin >= 0 then
        quadIdx = 2
    elseif cos < 0 and sin < 0 then
        quadIdx = 3
    elseif cos >= 0 and sin < 0 then
        quadIdx = 4
    end

    local x, y
    if quadTable[quadIdx] then
        x = cos * radius
        y = sin * radius
    else
        local maxAxis = math.max(math.abs(cos), math.abs(sin))
        local scale = (maxAxis > 0) and (radius / maxAxis) or radius
        x = cos * scale
        y = sin * scale
    end

    self.button:ClearAllPoints()
    self.button:SetPoint("CENTER", _G.Minimap, "CENTER", x, y)
end

function MinimapButton:Refresh()
    if not self.button then
        return
    end
    local show = not (ns.db and ns.db.minimap and ns.db.minimap.show == false)
    if show then
        self.button:Show()
    else
        self.button:Hide()
    end

    local muted = ns:IsMuted()
    if self.button.icon then
        self.button.icon:SetDesaturated(muted)
        if muted then
            self.button.icon:SetVertexColor(0.95, 0.35, 0.35)
        else
            self.button.icon:SetVertexColor(1, 1, 1)
        end
    end
    if self.button.muteDot then
        if muted then
            self.button.muteDot:Show()
        else
            self.button.muteDot:Hide()
        end
    end

    self:UpdatePosition()
end

function MinimapButton:Init()
    if self.button or not (_G and _G.CreateFrame and _G.Minimap) then
        return
    end

    local btn = _G.CreateFrame("Button", "SpellFlavorMinimapButton", _G.Minimap)
    btn:SetSize(31, 31)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")
    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(22, 22)
    bg:SetPoint("CENTER")
    bg:SetColorTexture(0.05, 0.05, 0.08, 0.85)

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER")
    icon:SetTexture(ICON_TEXTURE)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    btn.icon = icon

    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    local muteDot = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    muteDot:SetPoint("BOTTOMRIGHT", -4, 4)
    muteDot:SetText("|cffff3333X|r")
    muteDot:Hide()
    btn.muteDot = muteDot

    btn:SetScript("OnClick", function(selfBtn, mouseButton)
        if selfBtn.isDragging then
            return
        end
        if selfBtn.lastDragTime and (ns.Compat.GetTime() - selfBtn.lastDragTime) < 0.15 then
            return
        end
        if mouseButton == "RightButton" then
            ns:ToggleMute()
        else
            if ns.UI and ns.UI.Toggle then
                ns.UI:Toggle()
            end
        end
    end)

    btn:SetScript("OnDragStart", function(selfBtn)
        selfBtn.isDragging = true
        selfBtn:SetScript("OnUpdate", function()
            local mx, my = _G.GetCursorPosition()
            local scale = _G.Minimap:GetEffectiveScale() or 1
            mx = mx / scale
            my = my / scale
            local cx, cy = _G.Minimap:GetCenter()
            if cx and cy then
                local angle = math.deg(atan2(my - cy, mx - cx))
                if ns.db and ns.db.minimap then
                    ns.db.minimap.angle = angle
                end
                MinimapButton:UpdatePosition()
            end
        end)
    end)

    btn:SetScript("OnDragStop", function(selfBtn)
        selfBtn.isDragging = false
        selfBtn.lastDragTime = ns.Compat.GetTime()
        selfBtn:SetScript("OnUpdate", nil)
    end)

    btn:SetScript("OnHide", function(selfBtn)
        selfBtn.isDragging = false
        selfBtn:SetScript("OnUpdate", nil)
    end)

    btn:SetScript("OnEnter", function(selfBtn)
        if not _G.GameTooltip then return end
        _G.GameTooltip:SetOwner(selfBtn, "ANCHOR_LEFT")
        _G.GameTooltip:SetText("SpellFlavor", 1, 1, 1)
        local count = ns:GetSpellCount()
        _G.GameTooltip:AddLine(string.format("Configured spells: %d", count), 0.75, 0.85, 1.0)
        if ns:IsMuted() then
            _G.GameTooltip:AddLine("Status: MUTED", 1.0, 0.35, 0.35)
        else
            _G.GameTooltip:AddLine("Status: Active", 0.35, 1.0, 0.45)
        end
        _G.GameTooltip:AddLine(" ")
        _G.GameTooltip:AddLine("Left-Click: Open / Close editor", 0.85, 0.85, 0.85)
        _G.GameTooltip:AddLine("Right-Click: Toggle Global Mute", 0.85, 0.85, 0.85)
        _G.GameTooltip:AddLine("Drag: Move around minimap", 0.65, 0.65, 0.7)
        _G.GameTooltip:Show()
    end)

    btn:SetScript("OnLeave", function()
        if _G.GameTooltip then
            _G.GameTooltip:Hide()
        end
    end)

    self.button = btn
    self:Refresh()
end

return MinimapButton
