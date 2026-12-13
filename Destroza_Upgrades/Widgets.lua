-- Destroza_Upgrades Widgets.lua
-- Small flat widget set in EllesmereUI's look: dark panels, 1-pixel borders,
-- the EUI accent color. Used by the settings window and the AH Upgrades window.

local ADDON_NAME, ns = ...

local W = {}
ns.W = W

local FLAT = "Interface\\Buttons\\WHITE8x8"
W.FLAT = FLAT
W.ARROW = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\arrow"

-- Colours shared with Destroza_QoL / Destroza_Crafts (EllesmereUI's warm dark
-- panel, faint white borders, the EUI accent).
W.C = {
    bg      = { 0.069, 0.058, 0.047, 0.97 },
    panel   = { 0.085, 0.072, 0.060, 1 },
    field   = { 0.03, 0.025, 0.02, 0.6 },
    hover   = { 0.06, 0.05, 0.04, 0.8 },
    border  = { 1, 1, 1, 0.15 },
    line    = { 1, 1, 1, 0.08 },
    text    = { 0.92, 0.92, 0.92 },
    dim     = { 0.60, 0.60, 0.62 },
    muted   = { 0.42, 0.42, 0.45 },
    good    = { 0.25, 0.85, 0.45 },
    warn    = { 1.00, 0.72, 0.20 },
    bad     = { 1.00, 0.35, 0.30 },
}
local MEDIA = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\"

-- EllesmereUI's font, like the other Destroza addons
function W.FontPath()
    local eui = _G.EllesmereUI
    if eui and eui.GetFontPath then
        local ok, path = pcall(eui.GetFontPath)
        if ok and path then return path end
    end
    return STANDARD_TEXT_FONT
end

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
    fs:SetFont(W.FontPath(), size or 12, "")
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
-- Same look as the Destroza_QoL / Destroza_Crafts buttons: dark warm field,
-- faint white border, accent border on hover. "primary" gets an accent tint.
function W.Button(parent, text, width, height, onClick, primary)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(width or 80, height or 22)
    b.label = W.Text(b, 11)
    b.label:SetPoint("CENTER")
    b.label:SetText(text or "")
    function b:Paint()
        local over = self:IsMouseOver() and self:IsEnabled()
        local r, g, bl = ns.Accent()
        if self.primary then
            local f = over and 0.55 or 0.4
            W.Backdrop(self, { r * f, g * f, bl * f, 1 }, { r, g, bl, 1 })
        else
            W.Backdrop(self, W.C.field, over and { r, g, bl, 0.9 } or W.C.border)
        end
        if self:IsEnabled() then
            self.label:SetTextColor(1, 1, 1, over and 1 or 0.9)
        else
            local c = W.C.muted
            self.label:SetTextColor(c[1], c[2], c[3], 1)
        end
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
-- The standard switch of the Destroza addons (EllesmereUI pill and knob).
local TG = { W = 40, H = 20, PAD = 2, OFF = { 0.267, 0.267, 0.267, 0.65 }, ON_A = 0.75, KNOB_OFF_A = 0.5 }
function W.Toggle(parent, get, set, label, tip)
    local f = CreateFrame("Button", nil, parent)
    f:SetHeight(TG.H)
    local track = CreateFrame("Frame", nil, f)
    track:SetSize(TG.W, TG.H)
    track:SetPoint("LEFT")
    local pill = track:CreateTexture(nil, "BACKGROUND")
    pill:SetAllPoints()
    pill:SetTexture(MEDIA .. "toggle-pill")
    local knobD = TG.H - 2 * TG.PAD
    local knob = track:CreateTexture(nil, "ARTWORK")
    knob:SetSize(knobD, knobD)
    knob:SetTexture(MEDIA .. "toggle-knob")
    f.track, f.knob = track, knob
    if label then
        f.label = W.Text(f, 11)
        f.label:SetPoint("LEFT", track, "RIGHT", 6, 0)
        f.label:SetText(label)
        f:SetWidth(TG.W + 8 + f.label:GetStringWidth())
    else
        f:SetWidth(TG.W)
    end
    function f:Refresh()
        local on = get() and true or false
        knob:ClearAllPoints()
        if on then
            local r, g, b = ns.Accent()
            pill:SetVertexColor(r, g, b, TG.ON_A)
            knob:SetVertexColor(1, 1, 1, 1)
            knob:SetPoint("RIGHT", track, "RIGHT", -TG.PAD, 0)
        else
            pill:SetVertexColor(TG.OFF[1], TG.OFF[2], TG.OFF[3], TG.OFF[4])
            knob:SetVertexColor(1, 1, 1, TG.KNOB_OFF_A)
            knob:SetPoint("LEFT", track, "LEFT", TG.PAD, 0)
        end
    end
    f:SetScript("OnClick", function(self)
        W.Safe(set, not get())
        self:Refresh()
    end)
    if f.label then
        f:SetScript("OnEnter", function() f.label:SetTextColor(1, 1, 1, 1) end)
        f:SetScript("OnLeave", function() local c = W.C.text; f.label:SetTextColor(c[1], c[2], c[3], 1) end)
    end
    if tip then W.Tooltip(f, label, tip) end
    f:Refresh()
    return f
end

-------------------------------------------------------------------------------
--  Edit box
-------------------------------------------------------------------------------
function W.Edit(parent, width, onCommit, numeric)
    local e = CreateFrame("EditBox", nil, parent, "BackdropTemplate")
    e:SetSize(width or 60, 22)
    e:SetAutoFocus(false)
    e:SetFont(W.FontPath(), 11, "")
    e:SetTextColor(1, 1, 1, 1)
    e:SetTextInsets(6, 6, 0, 0)
    e:SetJustifyH(numeric and "RIGHT" or "LEFT")
    W.Backdrop(e, { 0, 0, 0, 0.5 }, W.C.border)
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
        local c = W.C.border
        self:SetBackdropBorderColor(c[1], c[2], c[3], c[4])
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
    bar:SetColorTexture(1, 1, 1, 0.16)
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
        fill:SetVertexColor(r * f, g * f, b * f, 0.75)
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
local MENU_ROW = 20

local function MenuFrame()
    if menu then return menu end
    menu = CreateFrame("Frame", "DestrozaStatWeightsMenu", UIParent, "BackdropTemplate")
    menu:SetFrameStrata("TOOLTIP")
    menu:SetClampedToScreen(true)
    menu:EnableMouse(true)
    W.Backdrop(menu, { W.C.bg[1], W.C.bg[2], W.C.bg[3], 0.98 }, W.C.border)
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
    hl:SetColorTexture(1, 1, 1, 0.06)
    r.check = r:CreateTexture(nil, "OVERLAY")
    r.check:SetTexture(FLAT)
    r.check:SetSize(6, 6)
    r.check:SetPoint("LEFT", 6, 0)
    r.text = W.Text(r, 11)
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
    local b = W.Button(parent, "", width or 120, 22)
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
    bar:SetWidth(4)
    bar:SetPoint("TOPRIGHT", sf, "TOPRIGHT", 0, 0)
    bar:SetPoint("BOTTOMRIGHT", sf, "BOTTOMRIGHT", 0, 0)
    local thumb = bar:CreateTexture(nil, "OVERLAY")
    thumb:SetTexture(FLAT)
    sf.thumb = thumb
    function sf:UpdateBar()
        local h, ch = self:GetHeight(), child:GetHeight()
        if ch <= h + 1 then thumb:Hide() return end
        thumb:SetVertexColor(1, 1, 1, 0.27)
        local th = math.max(20, h * h / ch)
        local frac = self:GetVerticalScroll() / (ch - h)
        thumb:ClearAllPoints()
        thumb:SetPoint("TOP", bar, "TOP", 0, -frac * (h - th))
        thumb:SetSize(4, th)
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

    -- head as in Destroza QoL / Crafts: "Destroza <name>" left, text tabs,
    -- version and a plain x at the right, a thin line under it
    local head = CreateFrame("Frame", nil, f)
    head:SetPoint("TOPLEFT")
    head:SetPoint("TOPRIGHT")
    head:SetHeight(38)
    f.head = head
    local mark = head:CreateTexture(nil, "OVERLAY")   -- kept for old callers, not shown
    mark:Hide()
    f.mark = mark
    f.title = W.Text(head, 14)
    f.title:SetPoint("TOPLEFT", 14, -12)
    function f:PaintTitle()
        local r, g, b = ns.Accent()
        local rest = title:gsub("^Destroza%s*", "")
        self.title:SetText(("|cff%02x%02x%02xDestroza|r %s"):format(r * 255, g * 255, b * 255, rest))
    end
    f:PaintTitle()
    local line = f:CreateTexture(nil, "BORDER")
    line:SetColorTexture(1, 1, 1, 0.08)
    line:SetPoint("TOPLEFT", 1, -38)
    line:SetPoint("TOPRIGHT", -1, -38)
    line:SetHeight(1)

    local close = W.WinButton(head, "close", 24, nil, nil, function() f:Hide() end)
    close:SetPoint("TOPRIGHT", -6, -6)
    f.close = close

    -- text tabs with an accent line under the open one
    f.tabList = {}
    function f:AddTab(key, label, onClick)
        local t = CreateFrame("Button", nil, head)
        t:SetHeight(30)
        t.text = W.Text(t, 13)
        t.text:SetPoint("CENTER")
        t.text:SetJustifyH("CENTER")
        t.text:SetText(label)
        t:SetWidth(math.ceil(t.text:GetStringWidth()) + 22)
        t.under = t:CreateTexture(nil, "OVERLAY")
        t.under:SetPoint("BOTTOMLEFT", 10, 0)
        t.under:SetPoint("BOTTOMRIGHT", -10, 0)
        t.under:SetHeight(2)
        local prev = self.tabList[#self.tabList]
        if prev then t:SetPoint("LEFT", prev, "RIGHT", 0, 0)
        else t:SetPoint("TOPLEFT", self.title, "TOPRIGHT", 24, 7) end
        t.key = key
        t:SetScript("OnClick", onClick)
        self.tabList[#self.tabList + 1] = t
        return t
    end
    function f:PaintTabs(current)
        local r, g, b = ns.Accent()
        for _, t in ipairs(self.tabList) do
            local on = t.key == current
            t.text:SetTextColor(1, 1, 1, on and 1 or 0.6)
            t.under:SetColorTexture(r, g, b, 1)
            t.under:SetShown(on)
        end
    end

    f.body = CreateFrame("Frame", nil, f)
    f.body:SetPoint("TOPLEFT", 0, -39)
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

-- Windows-style title buttons, drawn from lines (no font glyphs):
--   "close"   = X  (hover: red background, like Windows)
--   "max"     = one square: open the big window (from a mini view)
--   "restore" = two overlapping squares: make it smaller (big window -> mini view)
function W.WinButton(parent, kind, size, tipTitle, tipText, onClick)
    size = size or 20
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.bg:SetColorTexture(1, 1, 1, 0)
    b.parts = {}
    local function Line(x1, y1, x2, y2)
        -- horizontal or vertical 1px line, from the centre; y up
        local t = b:CreateTexture(nil, "ARTWORK")
        t:SetColorTexture(1, 1, 1, 1)
        if y1 == y2 then
            t:SetSize(math.abs(x2 - x1), 1)
            t:SetPoint("CENTER", b, "CENTER", (x1 + x2) / 2, y1)
        else
            t:SetSize(1, math.abs(y2 - y1))
            t:SetPoint("CENTER", b, "CENTER", x1, (y1 + y2) / 2)
        end
        b.parts[#b.parts + 1] = t
        return t
    end
    local s = math.floor(size * 0.24 + 0.5)        -- half the square's side
    if kind == "max" then
        Line(-s, s, s, s); Line(-s, -s, s, -s)
        Line(-s, -s, -s, s); Line(s, -s, s, s)
        Line(-s, s - 1, s, s - 1)                   -- the title bar of the window
    elseif kind == "restore" then
        local o = math.max(2, math.floor(s * 0.45))
        -- front window, bottom left
        Line(-s, s - o, s - o, s - o); Line(-s, -s, s - o, -s)
        Line(-s, -s, -s, s - o); Line(s - o, -s, s - o, s - o)
        -- back window, top right: only the edges you see
        Line(-s + o, s, s, s); Line(s, s, s, -s + o)
        Line(-s + o, s, -s + o, s - o); Line(s - o, -s + o, s, -s + o)
    else -- close: two diagonal lines
        for _, rot in ipairs({ math.pi / 4, -math.pi / 4 }) do
            local t = b:CreateTexture(nil, "ARTWORK")
            t:SetColorTexture(1, 1, 1, 1)
            t:SetSize(math.floor(size * 0.62), 1.2)
            t:SetPoint("CENTER")
            t:SetRotation(rot)
            b.parts[#b.parts + 1] = t
        end
    end
    local function Tint(a) for _, t in ipairs(b.parts) do t:SetVertexColor(1, 1, 1, a) end end
    Tint(0.6)
    b:SetScript("OnEnter", function(self)
        Tint(1)
        if kind == "close" then self.bg:SetColorTexture(0.78, 0.16, 0.16, 0.9)
        else self.bg:SetColorTexture(1, 1, 1, 0.12) end
        if tipTitle then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(tipTitle, 1, 1, 1)
            if tipText then GameTooltip:AddLine(tipText, 0.85, 0.85, 0.85, true) end
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function(self)
        Tint(0.6)
        self.bg:SetColorTexture(1, 1, 1, 0)
        GameTooltip:Hide()
    end)
    if onClick then b:SetScript("OnClick", onClick) end
    return b
end
