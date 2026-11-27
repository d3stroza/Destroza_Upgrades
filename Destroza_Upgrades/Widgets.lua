-- Destroza_Upgrades Widgets.lua
-- Small flat widget set in EllesmereUI's look: dark panels, 1-pixel borders,
-- the EUI accent color. Used by the settings window and the AH Upgrades window.

local ADDON_NAME, ns = ...

local W = {}
ns.W = W

local FLAT = "Interface\\Buttons\\WHITE8x8"
W.FLAT = FLAT
W.ARROW = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\arrow"

W.C = {
    bg      = { 0.05, 0.05, 0.06, 0.97 },
    panel   = { 0.09, 0.09, 0.10, 1 },
    field   = { 0.12, 0.12, 0.13, 1 },
    hover   = { 0.17, 0.17, 0.19, 1 },
    border  = { 0, 0, 0, 1 },
    line    = { 0.22, 0.22, 0.24, 1 },
    text    = { 0.92, 0.92, 0.92 },
    dim     = { 0.60, 0.60, 0.62 },
    muted   = { 0.42, 0.42, 0.45 },
    good    = { 0.25, 0.85, 0.45 },
    warn    = { 1.00, 0.72, 0.20 },
    bad     = { 1.00, 0.35, 0.30 },
}

function W.Safe(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then geterrorhandler()(err) end
    return ok
end

function W.Accent() return ns.Accent() end

function W.AccentHex()
    local r, g, b = ns.Accent()
    return ("|cff%02x%02x%02x"):format(math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end

local function Pixel(f)
    if PixelUtil and PixelUtil.GetNearestPixelSize and f.GetEffectiveScale then
        local ok, size = pcall(PixelUtil.GetNearestPixelSize, 1, f:GetEffectiveScale(), 1)
        if ok and size and size > 0 then return size end
    end
    return 1
end
W.Pixel = Pixel

function W.Backdrop(f, bg, border)
    if not f.SetBackdrop then Mixin(f, BackdropTemplateMixin) end
    local px = Pixel(f)
    f:SetBackdrop({ bgFile = FLAT, edgeFile = FLAT, edgeSize = px })
    bg, border = bg or W.C.panel, border or W.C.border
    f:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
    f:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 1)
end

function W.Text(parent, size, color, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    local font = GameFontHighlight and GameFontHighlight:GetFont() or STANDARD_TEXT_FONT
    fs:SetFont(font, size or 12, "")
    local c = color or W.C.text
    fs:SetTextColor(c[1], c[2], c[3])
    fs:SetJustifyH(justify or "LEFT")
    fs:SetWordWrap(false)
    return fs
end

function W.Line(parent, vertical)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetTexture(FLAT)
    local c = W.C.line
    t:SetVertexColor(c[1], c[2], c[3], c[4])
    if vertical then t:SetWidth(Pixel(parent)) else t:SetHeight(Pixel(parent)) end
    return t
end

function W.Tooltip(region, title, text)
    region:HookScript("OnEnter", function(self)
        local t = type(title) == "function" and title() or title
        local x = type(text) == "function" and text() or text
        if not t and not x then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if t then GameTooltip:SetText(t, 1, 1, 1) end
        if x then GameTooltip:AddLine(x, 1, 0.82, 0, true) end
        GameTooltip:Show()
    end)
    region:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

-------------------------------------------------------------------------------
--  Button
-------------------------------------------------------------------------------
function W.Button(parent, text, width, height, onClick, primary)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(width or 80, height or 20)
    b.label = W.Text(b, 11)
    b.label:SetPoint("CENTER")
    b.label:SetText(text or "")
    function b:Paint()
        local over = self:IsMouseOver() and self:IsEnabled()
        if self.primary then
            local r, g, bl = ns.Accent()
            local f = over and 0.55 or 0.4
            W.Backdrop(self, { r * f, g * f, bl * f, 1 }, { r, g, bl, 1 })
        else
            W.Backdrop(self, over and W.C.hover or W.C.field, W.C.border)
        end
        local c = self:IsEnabled() and W.C.text or W.C.muted
        self.label:SetTextColor(c[1], c[2], c[3])
    end
    b.primary = primary
    b:SetScript("OnEnter", b.Paint)
    b:SetScript("OnLeave", b.Paint)
    b:SetScript("OnEnable", b.Paint)
    b:SetScript("OnDisable", b.Paint)
    b:SetScript("OnShow", b.Paint)
    if onClick then b:SetScript("OnClick", function(self, ...) W.Safe(onClick, self, ...) end) end
    function b:SetLabel(t) self.label:SetText(t or "") end
    b:Paint()
    return b
end

-- Square icon button (Tabler-like glyph from a texture or a letter).
function W.IconButton(parent, size, texture, onClick, tip)
    local b = W.Button(parent, "", size, size, onClick)
    if texture then
        b.icon = b:CreateTexture(nil, "OVERLAY")
        b.icon:SetTexture(texture)
        b.icon:SetPoint("TOPLEFT", 3, -3)
        b.icon:SetPoint("BOTTOMRIGHT", -3, 3)
    end
    if tip then W.Tooltip(b, tip) end
    return b
end

-------------------------------------------------------------------------------
--  Toggle switch (accent when on)
-------------------------------------------------------------------------------
function W.Toggle(parent, get, set, label, tip)
    local f = CreateFrame("Button", nil, parent)
    f:SetHeight(18)
    local track = CreateFrame("Frame", nil, f, "BackdropTemplate")
    track:SetSize(28, 14)
    track:SetPoint("LEFT")
    local knob = track:CreateTexture(nil, "OVERLAY")
    knob:SetTexture(FLAT)
    knob:SetSize(10, 10)
    f.track, f.knob = track, knob
    if label then
        f.label = W.Text(f, 12)
        f.label:SetPoint("LEFT", track, "RIGHT", 6, 0)
        f.label:SetText(label)
        f:SetWidth(36 + f.label:GetStringWidth())
    else
        f:SetWidth(28)
    end
    function f:Refresh()
        local on = get() and true or false
        knob:ClearAllPoints()
        if on then
            local r, g, b = ns.Accent()
            W.Backdrop(track, { r * 0.45, g * 0.45, b * 0.45, 1 }, { r, g, b, 1 })
            knob:SetVertexColor(1, 1, 1)
            knob:SetPoint("RIGHT", track, "RIGHT", -2, 0)
        else
            W.Backdrop(track, W.C.field, W.C.line)
            knob:SetVertexColor(0.55, 0.55, 0.58)
            knob:SetPoint("LEFT", track, "LEFT", 2, 0)
        end
    end
    f:SetScript("OnClick", function(self)
        W.Safe(set, not get())
        self:Refresh()
    end)
    if tip then W.Tooltip(f, label, tip) end
    f:Refresh()
    return f
end

-------------------------------------------------------------------------------
--  Edit box
-------------------------------------------------------------------------------
function W.Edit(parent, width, onCommit, numeric)
    local e = CreateFrame("EditBox", nil, parent, "BackdropTemplate")
    e:SetSize(width or 60, 20)
    e:SetAutoFocus(false)
    e:SetFontObject(GameFontHighlightSmall)
    e:SetTextInsets(5, 5, 0, 0)
    e:SetJustifyH(numeric and "RIGHT" or "LEFT")
    W.Backdrop(e, W.C.field, W.C.border)
    local function Commit(self)
        self:ClearFocus()
        if onCommit then W.Safe(onCommit, self:GetText(), self) end
    end
    e:SetScript("OnEnterPressed", Commit)
    e:SetScript("OnTabPressed", Commit)
    e:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
        if self.Revert then self:Revert() end
    end)
    e:SetScript("OnEditFocusGained", function(self)
        local r, g, b = ns.Accent()
        self:SetBackdropBorderColor(r, g, b, 1)
        self:HighlightText()
    end)
    e:SetScript("OnEditFocusLost", function(self)
        self:SetBackdropBorderColor(0, 0, 0, 1)
        self:HighlightText(0, 0)
    end)
    return e
end

-------------------------------------------------------------------------------
--  Slider: flat bar with an accent fill, drag or click. The mouse wheel is
--  left to the scroll area around it, so scrolling never changes a value.
-------------------------------------------------------------------------------
function W.Slider(parent, width, onChange)
    local s = CreateFrame("Slider", nil, parent)
    s:SetSize(width or 120, 14)
    s:SetOrientation("HORIZONTAL")
    s:SetObeyStepOnDrag(true)
    s:EnableMouseWheel(false)
    local bar = s:CreateTexture(nil, "BACKGROUND")
    bar:SetTexture(FLAT)
    bar:SetVertexColor(W.C.field[1], W.C.field[2], W.C.field[3])
    bar:SetPoint("LEFT")
    bar:SetPoint("RIGHT")
    bar:SetHeight(4)
    local fill = s:CreateTexture(nil, "ARTWORK")
    fill:SetTexture(FLAT)
    fill:SetPoint("LEFT", bar, "LEFT")
    fill:SetHeight(4)
    local thumb = s:CreateTexture(nil, "OVERLAY")
    thumb:SetTexture(FLAT)
    thumb:SetSize(8, 12)
    s:SetThumbTexture(thumb)
    s.fill, s.thumb = fill, thumb
    function s:Paint()
        local r, g, b = ns.Accent()
        local dim = not self:IsEnabled()
        local f = dim and 0.35 or 1
        fill:SetVertexColor(r * f, g * f, b * f)
        thumb:SetVertexColor(dim and 0.4 or 0.95, dim and 0.4 or 0.95, dim and 0.4 or 0.95)
        local lo, hi = self:GetMinMaxValues()
        local v = self:GetValue()
        local frac = (hi > lo) and (v - lo) / (hi - lo) or 0
        fill:SetWidth(math.max(0.01, frac * self:GetWidth()))
    end
    s:SetScript("OnValueChanged", function(self, value, user)
        self:Paint()
        if user and onChange and not self.silent then W.Safe(onChange, value, self) end
    end)
    s:SetScript("OnEnable", s.Paint)
    s:SetScript("OnDisable", s.Paint)
    function s:SetQuiet(lo, hi, step, value)
        self.silent = true
        self:SetMinMaxValues(lo, hi)
        self:SetValueStep(step)
        self:SetValue(value)
        self.silent = nil
        self:Paint()
    end
    return s
end

-------------------------------------------------------------------------------
--  Color swatch (Blizzard color picker)
-------------------------------------------------------------------------------
function W.Swatch(parent, get, set)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(16, 16)
    function b:Refresh()
        local r, g, bl = get()
        W.Backdrop(self, { r, g, bl, 1 }, W.C.border)
    end
    b:SetScript("OnClick", function(self)
        local r, g, bl = get()
        local function Cancel()
            W.Safe(set, r, g, bl)
            self:Refresh()
        end
        -- EllesmereUI's own color picker (its look, its favorites), shown above
        -- this window. Its options module loads on the first click only.
        local E = _G.EllesmereUI
        if E and E.ShowColorPicker and E.EnsureLoaded then
            pcall(E.EnsureLoaded, E)
            local ok = pcall(E.ShowColorPicker, E, {
                r = r, g = g, b = bl, hasOpacity = false,
                swatchFunc = function()
                    local p = E._colorPickerPopup
                    if not p then return end
                    local nr, ng, nb = p:GetColorRGB()
                    if nr then W.Safe(set, nr, ng, nb); self:Refresh() end
                end,
                cancelFunc = Cancel,
            }, self)
            local p = E._colorPickerPopup
            if ok and p then
                if not p._destrozaSWRaise then
                    p._destrozaSWRaise = true
                    p:HookScript("OnHide", function(f)
                        if f._destrozaSWStrata then
                            f:SetFrameStrata(f._destrozaSWStrata)
                            f._destrozaSWStrata = nil
                        end
                    end)
                end
                p._destrozaSWStrata = p._destrozaSWStrata or p:GetFrameStrata()
                p:SetFrameStrata("TOOLTIP")
                p:Raise()
                return
            end
        end
        -- Fallback: Blizzard's picker, lifted above this window while it is open.
        local function Apply()
            local nr, ng, nb = ColorPickerFrame:GetColorRGB()
            W.Safe(set, nr, ng, nb)
            self:Refresh()
        end
        local info = {
            r = r, g = g, b = bl, hasOpacity = false,
            swatchFunc = Apply,
            cancelFunc = function(prev)
                local pr, pg, pb = r, g, bl
                if type(prev) == "table" then pr, pg, pb = prev.r or r, prev.g or g, prev.b or bl end
                W.Safe(set, pr, pg, pb)
                self:Refresh()
            end,
        }
        local cp = ColorPickerFrame
        if not cp._destrozaSWRaise then
            cp._destrozaSWRaise = true
            cp:HookScript("OnHide", function(f)
                if f._destrozaSWStrata then f:SetFrameStrata(f._destrozaSWStrata); f._destrozaSWStrata = nil end
            end)
        end
        cp._destrozaSWStrata = cp._destrozaSWStrata or cp:GetFrameStrata()
        cp:SetFrameStrata("TOOLTIP")
        if cp.SetupColorPickerAndShow then
            cp:SetupColorPickerAndShow(info)
        else
            cp.func, cp.cancelFunc = info.swatchFunc, info.cancelFunc
            cp:SetColorRGB(r, g, bl)
            cp.previousValues = { r = r, g = g, b = bl }
            cp:Show()
        end
    end)
    b:Refresh()
    return b
end

-------------------------------------------------------------------------------
--  Dropdown: a field showing the current choice and one shared flat menu.
--  items() returns { { text, checked, func, color = {r,g,b}, header, keep } }
-------------------------------------------------------------------------------
local menu
local MENU_ROW = 18

local function MenuFrame()
    if menu then return menu end
    menu = CreateFrame("Frame", "DestrozaStatWeightsMenu", UIParent, "BackdropTemplate")
    menu:SetFrameStrata("TOOLTIP")
    menu:SetClampedToScreen(true)
    menu:EnableMouse(true)
    W.Backdrop(menu, { 0.07, 0.07, 0.08, 0.98 }, W.C.border)
    menu.rows = {}
    menu:Hide()
    pcall(menu.RegisterEvent, menu, "GLOBAL_MOUSE_DOWN")
    menu:SetScript("OnEvent", function(self)
        if self:IsShown() and not self:IsMouseOver() and not (self.owner and self.owner:IsMouseOver()) then
            self:Hide()
        end
    end)
    tinsert(UISpecialFrames, "DestrozaStatWeightsMenu")
    return menu
end

local function MenuRow(i)
    local m = MenuFrame()
    local r = m.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, m)
    r:SetHeight(MENU_ROW)
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)
    r.check = r:CreateTexture(nil, "OVERLAY")
    r.check:SetTexture(FLAT)
    r.check:SetSize(6, 6)
    r.check:SetPoint("LEFT", 6, 0)
    r.text = W.Text(r, 12)
    r.text:SetPoint("LEFT", 18, 0)
    r.text:SetPoint("RIGHT", -6, 0)
    r:SetScript("OnClick", function(self)
        local it = self.item
        if not it or it.header or it.disabled then return end
        if it.func then W.Safe(it.func) end
        if it.keep and m.rebuild then m.rebuild() else m:Hide() end
        if m.onPick then W.Safe(m.onPick) end
    end)
    m.rows[i] = r
    return r
end

function W.OpenMenu(owner, items, width, onPick)
    local m = MenuFrame()
    if m:IsShown() and m.owner == owner then m:Hide() return end
    m.owner, m.onPick = owner, onPick
    local function Build()
        local list = type(items) == "function" and items() or items
        local maxRows = 22
        local n = math.min(#list, maxRows)
        local w = width or owner:GetWidth()
        for i = 1, n do
            local it, r = list[i], MenuRow(i)
            r.item = it
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", m, "TOPLEFT", 1, -4 - (i - 1) * MENU_ROW)
            r:SetPoint("RIGHT", m, "RIGHT", -1, 0)
            r.text:SetText(it.text or "")
            local c = it.header and W.C.dim or (it.disabled and W.C.muted) or it.color or W.C.text
            r.text:SetTextColor(c[1], c[2], c[3])
            r.text:SetPoint("LEFT", it.header and 8 or 18, 0)
            if it.checked then
                local ar, ag, ab = ns.Accent()
                r.check:SetVertexColor(ar, ag, ab)
                r.check:Show()
            else
                r.check:Hide()
            end
            r:EnableMouse(not it.header)
            r:Show()
            w = math.max(w, r.text:GetStringWidth() + 30)
        end
        for i = n + 1, #m.rows do m.rows[i]:Hide() end
        m:SetSize(w, n * MENU_ROW + 8)
    end
    m.rebuild = Build
    Build()
    m:ClearAllPoints()
    m:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -2)
    m:Show()
end

function W.CloseMenu() if menu then menu:Hide() end end

function W.Dropdown(parent, width, getText, items, tip)
    local b = W.Button(parent, "", width or 120, 20)
    b.label:ClearAllPoints()
    b.label:SetPoint("LEFT", 6, 0)
    b.label:SetPoint("RIGHT", -16, 0)
    b.label:SetJustifyH("LEFT")
    local arrow = W.Text(b, 10, W.C.dim)
    arrow:SetPoint("RIGHT", -5, 0)
    arrow:SetText("v")
    function b:Refresh() self.label:SetText(getText() or "") end
    b:SetScript("OnClick", function(self)
        W.OpenMenu(self, items, nil, function() self:Refresh() end)
    end)
    if tip then W.Tooltip(b, tip) end
    b:Refresh()
    return b
end

-------------------------------------------------------------------------------
--  Scroll area: child frame, mouse wheel, thin bar on the right.
-------------------------------------------------------------------------------
function W.Scroll(parent)
    local sf = CreateFrame("ScrollFrame", nil, parent)
    sf:EnableMouseWheel(true)
    local child = CreateFrame("Frame", nil, sf)
    child:SetSize(10, 10)
    sf:SetScrollChild(child)
    sf.child = child
    local bar = CreateFrame("Frame", nil, sf)
    bar:SetWidth(3)
    bar:SetPoint("TOPRIGHT", sf, "TOPRIGHT", 0, 0)
    bar:SetPoint("BOTTOMRIGHT", sf, "BOTTOMRIGHT", 0, 0)
    local thumb = bar:CreateTexture(nil, "OVERLAY")
    thumb:SetTexture(FLAT)
    sf.thumb = thumb
    function sf:UpdateBar()
        local h, ch = self:GetHeight(), child:GetHeight()
        if ch <= h + 1 then thumb:Hide() return end
        local r, g, b = ns.Accent()
        thumb:SetVertexColor(r, g, b, 0.7)
        local th = math.max(20, h * h / ch)
        local frac = self:GetVerticalScroll() / (ch - h)
        thumb:ClearAllPoints()
        thumb:SetPoint("TOP", bar, "TOP", 0, -frac * (h - th))
        thumb:SetSize(3, th)
        thumb:Show()
    end
    sf:SetScript("OnMouseWheel", function(self, delta)
        local max = math.max(0, child:GetHeight() - self:GetHeight())
        local v = math.max(0, math.min(max, self:GetVerticalScroll() - delta * 40))
        self:SetVerticalScroll(v)
        self:UpdateBar()
    end)
    sf:SetScript("OnSizeChanged", function(self, w)
        child:SetWidth(w)
        self:UpdateBar()
    end)
    function sf:SetContentHeight(h)
        local w = self:GetWidth()
        if w and w > 1 then child:SetWidth(w) end
        child:SetHeight(math.max(h, 1))
        local max = math.max(0, h - self:GetHeight())
        if self:GetVerticalScroll() > max then self:SetVerticalScroll(max) end
        self:UpdateBar()
    end
    return sf
end

-------------------------------------------------------------------------------
--  Window: title bar with accent mark, close button, drag, Escape closes.
-------------------------------------------------------------------------------
function W.Window(name, width, height, title, posKey)
    local f = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    f:SetSize(width, height)
    f:SetFrameStrata("FULLSCREEN_DIALOG")   -- above bags, character panel, guides, AH
    f:SetFrameLevel(50)
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    W.Backdrop(f, W.C.bg, W.C.border)
    -- fully opaque base, so nothing behind the window shines through
    local solid = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    solid:SetPoint("TOPLEFT", 1, -1)
    solid:SetPoint("BOTTOMRIGHT", -1, 1)
    solid:SetColorTexture(W.C.bg[1], W.C.bg[2], W.C.bg[3], 1)
    f:Hide()
    tinsert(UISpecialFrames, name)

    local head = CreateFrame("Frame", nil, f)
    head:SetPoint("TOPLEFT")
    head:SetPoint("TOPRIGHT")
    head:SetHeight(30)
    f.head = head
    local mark = head:CreateTexture(nil, "OVERLAY")
    mark:SetTexture(W.ARROW)
    mark:SetSize(14, 14)
    mark:SetPoint("LEFT", 10, 0)
    mark:SetVertexColor(ns.Accent())
    f.mark = mark
    f.title = W.Text(head, 13)
    f.title:SetPoint("LEFT", mark, "RIGHT", 6, 0)
    f.title:SetText(title)
    local line = W.Line(f)
    line:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, 0)
    line:SetPoint("TOPRIGHT", head, "BOTTOMRIGHT", 0, 0)

    f.close = W.Button(head, "x", 20, 20, function() f:Hide() end)
    f.close:SetPoint("RIGHT", -6, 0)

    f.body = CreateFrame("Frame", nil, f)
    f.body:SetPoint("TOPLEFT", 0, -31)
    f.body:SetPoint("BOTTOMRIGHT")

    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local s = ns.Settings()
        if s and posKey then
            local p, _, rp, x, y = self:GetPoint(1)
            s[posKey] = { p, rp, x, y }
        end
    end)
    function f:RestorePosition()
        local s = ns.Settings()
        local pos = s and posKey and s[posKey]
        self:ClearAllPoints()
        if type(pos) == "table" and pos[1] then
            self:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
        else
            self:SetPoint("CENTER")
        end
    end
    return f
end

-------------------------------------------------------------------------------
--  Popup: input / confirm / copy, centered over everything.
-------------------------------------------------------------------------------
local popup
local function Popup()
    if popup then return popup end
    local p = CreateFrame("Frame", "DestrozaStatWeightsPopup", UIParent, "BackdropTemplate")
    p:SetSize(420, 150)
    p:SetPoint("CENTER", 0, 120)
    p:SetFrameStrata("TOOLTIP")
    p:EnableMouse(true)
    W.Backdrop(p, W.C.bg, W.C.border)
    p.title = W.Text(p, 13)
    p.title:SetPoint("TOPLEFT", 12, -10)
    p.msg = W.Text(p, 11, W.C.dim)
    p.msg:SetPoint("TOPLEFT", 12, -30)
    p.msg:SetPoint("RIGHT", -12, 0)
    p.msg:SetWordWrap(true)
    p.edit = W.Edit(p, 396)
    p.edit:SetPoint("TOPLEFT", 12, -70)
    p.ok = W.Button(p, "OK", 90, 22, nil, true)
    p.ok:SetPoint("BOTTOMRIGHT", -12, 10)
    p.cancel = W.Button(p, "Cancel", 90, 22, function() p:Hide() end)
    p.cancel:SetPoint("RIGHT", p.ok, "LEFT", -6, 0)
    p:Hide()
    tinsert(UISpecialFrames, "DestrozaStatWeightsPopup")
    popup = p
    return p
end

-- o = { title, text, input = bool, initial, okText, onOk(text), copy = bool }
function W.Popup(o)
    local p = Popup()
    p.title:SetText(o.title or "")
    p.msg:SetText(o.text or "")
    p.ok:SetLabel(o.okText or "OK")
    if o.input or o.copy then
        p.edit:Show()
        p.edit:SetText(o.initial or "")
        p.edit:SetFocus()
        p.edit:HighlightText()
    else
        p.edit:Hide()
    end
    p.cancel:SetShown(not o.copy)
    p.ok:SetScript("OnClick", function()
        local text = p.edit:GetText()
        p:Hide()
        if o.onOk then W.Safe(o.onOk, text) end
    end)
    p.edit:SetScript("OnEnterPressed", function() p.ok:Click() end)
    p:Show()
end

-------------------------------------------------------------------------------
--  Money text: 1g 20s / 35s / 12c
-------------------------------------------------------------------------------
function W.Money(copper)
    copper = math.floor((copper or 0) + 0.5)
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    if g > 0 then
        if s > 0 then return ("%d|cffffd100g|r %d|cffc7c7cfs|r"):format(g, s) end
        return ("%d|cffffd100g|r"):format(g)
    end
    if s > 0 then
        if g == 0 and c > 0 and s < 10 then return ("%d|cffc7c7cfs|r %d|cffeda55fc|r"):format(s, c) end
        return ("%d|cffc7c7cfs|r"):format(s)
    end
    return ("%d|cffeda55fc|r"):format(c)
end
