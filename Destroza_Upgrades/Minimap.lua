-- Destroza_Upgrades Minimap.lua
-- Minimap button: left-click the settings window, right-click AH Upgrades,
-- drag moves it around the minimap. Hidden under Darstellung > Sonstiges.

local ADDON_NAME, ns = ...

local ICON = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\arrow"
local btn

local function UpdatePos()
    local s = ns.Settings()
    if not (btn and s) then return end
    local a = math.rad(s.minimapAngle or 210)
    local r = (Minimap:GetWidth() / 2) + 5
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local function Create()
    btn = CreateFrame("Button", "DestrozaStatWeightsMinimapButton", Minimap)
    btn:SetSize(31, 31)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")
    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(20, 20)
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetPoint("TOPLEFT", 7, -5)

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetSize(17, 17)
    icon:SetTexture(ICON)
    icon:SetVertexColor(ns.Accent())
    icon:SetPoint("TOPLEFT", 7, -6)

    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetPoint("TOPLEFT")

    btn:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            if ns.AH then ns.AH.Toggle() end
        elseif ns.Window then
            ns.Window.Toggle()
        end
    end)
    btn:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            cx, cy = cx / scale, cy / scale
            ns.Settings().minimapAngle = math.deg(math.atan2(cy - my, cx - mx))
            UpdatePos()
        end)
    end)
    btn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(ns.ACCENT_HEX .. ns.TITLE .. "|r")
        GameTooltip:AddLine("Left-click: profiles and weights", 1, 1, 1)
        GameTooltip:AddLine("Right-click: AH Upgrades", 1, 1, 1)
        GameTooltip:AddLine("Drag: move the button", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function ns.UpdateMinimapButton()
    local s = ns.Settings()
    if not s then return end
    if s.minimapButton == false then
        if btn then btn:Hide() end
        return
    end
    if not btn then Create() end
    btn:Show()
    UpdatePos()
end

ns.OnChange(function(what)
    if what == "settings" then ns.UpdateMinimapButton() end
end)

local prevLogin = ns.OnLogin
function ns.OnLogin()
    if prevLogin then prevLogin() end
    local ok, err = pcall(ns.UpdateMinimapButton)
    if not ok then geterrorhandler()(err) end
end
