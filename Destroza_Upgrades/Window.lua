-- Destroza_Upgrades Window.lua
-- The settings window: one page instead of three.
--   left:  the profiles (your class first, the others folded away), with a
--          check box "active on this character";
--   right: everything about the selected profile -- name, class, color,
--          priority, arrows / tooltip -- and its weights as sliders with the
--          number beside them. Level scaling sits in the row itself (a chip
--          like "0.6 -> 1.2"), exclusions are red chips, and a test field
--          shows how each stat of a dropped item adds up to its score.
--   The gear button swaps the right side for the display settings (arrows,
--   tooltip, rules, minimap button).

local ADDON_NAME, ns = ...
local W = ns.W
local C = W.C

local Window = {}
ns.Window = Window

local WIDTH, HEIGHT = 840, 600
local LEFT_W = 210
local ROW_H = 24
local LIST_ROW = 20

local frame, list, right, profileView, displayView
local page = "weights"          -- "weights" | "ah"
local weightsPage, ahPage
local showOther = false
local mode = "profile"   -- "profile" | "display"
local quiet = 0          -- >0 while we change data ourselves (no full rebuild)

local function Quiet(fn, ...)
    quiet = quiet + 1
    local ok, err = pcall(fn, ...)
    quiet = quiet - 1
    if not ok then geterrorhandler()(err) end
end

local function Fmt(v) return ns.FormatNumber(v or 0) end

local function Selected()
    local id = ns.SelectedId()
    return id, ns.GetProfile(id)
end

-------------------------------------------------------------------------------
--  Profile list (left)
-------------------------------------------------------------------------------
local listRows = {}

local function ListRow(i)
    local r = listRows[i]
    if r then return r end
    r = CreateFrame("Button", nil, list.child)
    r:SetHeight(LIST_ROW)
    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints()
    r.bg:SetTexture(W.FLAT)
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.05)
    r.dot = r:CreateTexture(nil, "OVERLAY")
    r.dot:SetTexture(W.FLAT)
    r.dot:SetSize(8, 8)
    r.dot:SetPoint("LEFT", 8, 0)
    r.text = W.Text(r, 12)
    r.text:SetPoint("LEFT", 22, 0)
    r.text:SetPoint("RIGHT", -28, 0)
    r.box = CreateFrame("Button", nil, r, "BackdropTemplate")
    r.box:SetSize(14, 14)
    r.box:SetPoint("RIGHT", -8, 0)
    r.box.tick = r.box:CreateTexture(nil, "OVERLAY")
    r.box.tick:SetTexture(W.FLAT)
    r.box.tick:SetPoint("TOPLEFT", 3, -3)
    r.box.tick:SetPoint("BOTTOMRIGHT", -3, 3)
    r.box:SetScript("OnClick", function(self)
        local id = self:GetParent().id
        if id then ns.SetActiveHere(id, not ns.IsActiveHere(id)) end
    end)
    W.Tooltip(r.box, "Active", "This profile counts on this character: arrows and tooltip scores.")
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r:SetScript("OnClick", function(self, button)
        if self.header then
            if self.header == "other" then showOther = not showOther; Window.Refresh() end
            return
        end
        ns.Select(self.id)
        mode = "profile"
        Window.Refresh()
        if button == "RightButton" then Window.ProfileMenu(self, self.id) end
    end)
    listRows[i] = r
    return r
end

-- Right-click menu of a profile in the list.
function Window.ProfileMenu(owner, id)
    local p = ns.GetProfile(id)
    if not p then return end
    local shipped = ns.ExampleFor(id) ~= nil
    local items = {
        { header = true, text = ns.ProfileHex(id) .. p.name .. "|r" },
        { text = "Rename", func = function()
            W.Popup({ title = "Rename profile", input = true, initial = p.name, okText = "Save",
                onOk = function(text) ns.RenameProfile(id, text) end })
        end },
        { text = "Copy", func = function()
            local nid = ns.DuplicateProfile(id)
            if nid then ns.Select(nid) end
        end },
        { text = "Update from string", func = function()
            W.Popup({ title = "Update \"" .. p.name .. "\"", input = true, initial = "", okText = "Update",
                text = "Paste a Pawn scale string. Its weights replace this profile's weights - name, color and switches stay.",
                onOk = function(text)
                    local ok, err = ns.UpdateFromScaleTag(id, text)
                    if ok then ns.Print("\"" .. p.name .. "\" updated.")
                    else ns.Print("Not updated: " .. tostring(err)) end
                end })
        end },
        { text = "Export", func = function()
            W.Popup({ title = "Export (Pawn scale)", text = "Ctrl+C copies the text.", copy = true,
                initial = ns.ExportProfile(id) or "" })
        end },
        { text = "Reset to shipped values", disabled = not shipped, func = function()
            W.Popup({ title = "Reset profile?", text = "The weights of \"" .. p.name
                .. "\" go back to the shipped values. Name, color and switches stay.",
                okText = "Reset", onOk = function() ns.ResetToExample(id) end })
        end },
        { text = shipped and "Delete  |cff6b6b70(shipped profile)|r" or "|cffff6050Delete|r", disabled = shipped, func = function()
            W.Popup({ title = "Delete profile?", text = "\"" .. p.name .. "\" is deleted for all characters.",
                okText = "Delete", onOk = function() ns.DeleteProfile(id) end })
        end },
    }
    W.OpenMenu(owner, items, 200)
end

local function BuildList()
    local me = ns.PlayerClass()
    local own, other = {}, {}
    for _, id in ipairs(ns.SortedProfileIds()) do
        if ns.GetProfile(id).class == me then own[#own + 1] = id else other[#other + 1] = id end
    end
    local entries = {}
    entries[#entries + 1] = { header = "own", text = ns.ClassColored(me) .. "  |cff9d9d9d(" .. #own .. ")|r" }
    for _, id in ipairs(own) do entries[#entries + 1] = { id = id } end
    if #other > 0 then
        entries[#entries + 1] = { header = "other",
            text = (showOther and "- " or "+ ") .. "Other classes  |cff9d9d9d(" .. #other .. ")|r" }
        if showOther then
            local lastClass
            for _, id in ipairs(other) do
                local cls = ns.GetProfile(id).class
                if cls ~= lastClass then
                    lastClass = cls
                    entries[#entries + 1] = { header = "class", text = "   " .. ns.ClassColored(cls) }
                end
                entries[#entries + 1] = { id = id, other = true }
            end
        end
    end
    local sel = ns.SelectedId()
    local ar, ag, ab = ns.Accent()
    for i, e in ipairs(entries) do
        local r = ListRow(i)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", list.child, "TOPLEFT", 0, -(i - 1) * LIST_ROW)
        r:SetPoint("RIGHT", list.child, "RIGHT", -4, 0)
        r.id, r.header = e.id, e.header
        if e.header then
            r.dot:Hide()
            r.box:Hide()
            r.text:SetPoint("LEFT", 8, 0)
            r.text:SetText(e.text)
            r.text:SetTextColor(C.dim[1], C.dim[2], C.dim[3])
            r.bg:SetVertexColor(0, 0, 0, 0)
        else
            local p = ns.GetProfile(e.id)
            r.dot:Show()
            r.dot:SetVertexColor(ns.ProfileColor(e.id))
            r.text:SetPoint("LEFT", e.other and 30 or 22, 0)
            r.dot:SetPoint("LEFT", e.other and 16 or 8, 0)
            r.text:SetText(p.name)
            local active = ns.IsActiveHere(e.id)
            local c = (e.id == sel) and C.text or (active and C.text or C.dim)
            r.text:SetTextColor(c[1], c[2], c[3])
            if e.id == sel then
                r.bg:SetVertexColor(ar * 0.3, ag * 0.3, ab * 0.3, 0.9)
            else
                r.bg:SetVertexColor(0, 0, 0, 0)
            end
            if e.other then
                r.box:Hide()
            else
                r.box:Show()
                W.Backdrop(r.box, C.field, active and { ar, ag, ab, 1 } or C.line)
                r.box.tick:SetVertexColor(ar, ag, ab)
                r.box.tick:SetShown(active)
            end
        end
        r:Show()
    end
    for i = #entries + 1, #listRows do listRows[i]:Hide() end
    list:SetContentHeight(#entries * LIST_ROW + 4)
end

-------------------------------------------------------------------------------
--  Level scaling popover
-------------------------------------------------------------------------------
local scalePop

local function ScalePopover()
    if scalePop then return scalePop end
    local p = CreateFrame("Frame", "DestrozaStatWeightsScale", frame, "BackdropTemplate")
    p:SetSize(250, 128)
    p:SetFrameStrata("TOOLTIP")
    p:EnableMouse(true)
    W.Backdrop(p, { 0.07, 0.07, 0.08, 0.99 }, W.C.border)
    p.title = W.Text(p, 12)
    p.title:SetPoint("TOPLEFT", 10, -8)
    local l1 = W.Text(p, 11, C.dim); l1:SetPoint("TOPLEFT", 10, -32); l1:SetText("Level 1")
    local l2 = W.Text(p, 11, C.dim); l2:SetPoint("TOPLEFT", 130, -32); l2:SetText("Level " .. ns.MAX_LEVEL)
    local function Commit(which)
        return function(text, e)
            local v = tonumber(text)
            if v then Quiet(ns.SetLevelScaleValue, p.id, p.stat, which, v) end
            Window.RefreshWeights()
            p:Fill()
        end
    end
    p.lo = W.Edit(p, 60, Commit("lo"), true); p.lo:SetPoint("TOPLEFT", 60, -28)
    p.hi = W.Edit(p, 60, Commit("hi"), true); p.hi:SetPoint("TOPLEFT", 180, -28)
    local l3 = W.Text(p, 11, C.dim); l3:SetPoint("TOPLEFT", 10, -62); l3:SetText("Curve")
    p.curve = W.Dropdown(p, 120, function()
        local ls = ns.LevelScale(p.id, p.stat)
        if ls and ls.from then return "Late from level" end
        return "Even"
    end, function()
        local ls = ns.LevelScale(p.id, p.stat)
        return {
            { text = "Even (1 to 60)", checked = not (ls and ls.from),
              func = function() Quiet(ns.SetLevelScaleCurve, p.id, p.stat, nil); Window.RefreshWeights(); p:Fill() end },
            { text = "Late from level ...", checked = ls and ls.from and true,
              func = function() Quiet(ns.SetLevelScaleCurve, p.id, p.stat, 55); Window.RefreshWeights(); p:Fill() end },
        }
    end)
    p.curve:SetPoint("TOPLEFT", 60, -58)
    p.from = W.Edit(p, 40, function(text)
        local v = tonumber(text)
        if v then Quiet(ns.SetLevelScaleCurve, p.id, p.stat, v) end
        Window.RefreshWeights()
        p:Fill()
    end, true)
    p.from:SetPoint("LEFT", p.curve, "RIGHT", 6, 0)
    p.toggle = W.Button(p, "", 150, 20, function()
        local on = ns.LevelScale(p.id, p.stat) ~= nil
        Quiet(ns.SetLevelScaled, p.id, p.stat, not on)
        Window.RefreshWeights()
        p:Fill()
    end)
    p.toggle:SetPoint("BOTTOMLEFT", 10, 10)
    p.close = W.Button(p, "Done", 70, 20, function() p:Hide() end, true)
    p.close:SetPoint("BOTTOMRIGHT", -10, 10)
    function p:Fill()
        local ls = ns.LevelScale(self.id, self.stat)
        self.title:SetText(ns.STAT_LABEL[self.stat] or self.stat)
        local on = ls ~= nil
        self.lo:SetEnabled(on); self.hi:SetEnabled(on)
        self.lo:SetText(on and Fmt(ls.lo) or "")
        self.hi:SetText(on and Fmt(ls.hi) or "")
        self.curve:SetEnabled(on)
        self.curve:Refresh()
        self.from:SetShown(on and ls.from ~= nil)
        self.from:SetText(on and ls.from and tostring(ls.from) or "")
        self.toggle:SetLabel(on and "Make fixed (current value)" or "Scale with level")
    end
    p:Hide()
    tinsert(UISpecialFrames, "DestrozaStatWeightsScale")
    scalePop = p
    return p
end

local function OpenScale(anchor, stat)
    local p = ScalePopover()
    p.id, p.stat = ns.SelectedId(), stat
    p:ClearAllPoints()
    p:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2)
    p:Fill()
    p:Show()
end

-------------------------------------------------------------------------------
--  Weights (right side, scrolling)
-------------------------------------------------------------------------------
local wRows, wHeaders = {}, {}
local weightsScroll, addStatBtn, showAllToggle, excludeLabel, excludeAdd
local chips = {}
local pendingSet = {}   -- stat -> value, written a moment after the slider stops

local function NiceMax(v)
    v = math.abs(v or 0)
    for _, n in ipairs({ 1, 2, 3, 5, 10, 15, 20, 30, 50, 75, 100, 200 }) do
        if v * 1.5 <= n then return n end
    end
    return math.ceil(v * 1.5)
end

local function FlushSet(stat)
    local id = ns.SelectedId()
    local v = pendingSet[stat]
    pendingSet[stat] = nil
    if id and v ~= nil then Quiet(ns.SetWeight, id, stat, v) end
end

local function WeightRow(i)
    local r = wRows[i]
    if r then return r end
    local parent = weightsScroll.child
    r = CreateFrame("Frame", nil, parent)
    r:SetHeight(ROW_H)
    local hl = r:CreateTexture(nil, "BACKGROUND")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.03)
    hl:Hide()
    r:EnableMouse(true)
    r:SetScript("OnEnter", function(self) hl:Show() end)
    r:SetScript("OnLeave", function(self) hl:Hide() end)
    r.label = W.Text(r, 12)
    r.label:SetPoint("LEFT", 4, 0)
    r.label:SetWidth(150)
    W.Tooltip(r, function() return ns.STAT_LABEL[r.stat] end, function() return r.desc end)
    r.slider = W.Slider(r, 180, function(value)
        local v = tonumber(Fmt(value))
        r.edit:SetText(Fmt(v))
        pendingSet[r.stat] = v
        if r.timer then r.timer:Cancel() end
        local stat = r.stat
        r.timer = C_Timer.NewTimer(0.25, function() r.timer = nil; FlushSet(stat) end)
    end)
    r.slider:SetPoint("LEFT", 160, 0)
    r.edit = W.Edit(r, 54, function(text)
        text = strtrim(text or "")
        local id = ns.SelectedId()
        if text == "" then
            Quiet(ns.SetWeight, id, r.stat, nil)
        elseif text:upper() == "X" then
            Quiet(ns.SetWeight, id, r.stat, "X")
        elseif tonumber(text) then
            Quiet(ns.SetWeight, id, r.stat, tonumber(text))
        end
        Window.RefreshWeights()
    end, true)
    r.edit:SetPoint("LEFT", r.slider, "RIGHT", 8, 0)
    function r.edit:Revert() self:SetText(r.valueText or "") end
    r.chip = W.Button(r, "", 120, 18, function(self) OpenScale(self, r.stat) end)
    r.chip:SetPoint("LEFT", r.edit, "RIGHT", 8, 0)
    r.chip.label:SetFont(r.chip.label:GetFont(), 11, "")
    W.Tooltip(r.chip, "Level Scaling", "Weight at level 1 and level " .. ns.MAX_LEVEL
        .. ", evenly in between or only from a given level. Click to set it up.")
    r.remove = W.Button(r, "x", 18, 18, function()
        local id = ns.SelectedId()
        if ns.LevelScale(id, r.stat) then Quiet(ns.SetLevelScaled, id, r.stat, false) end
        Quiet(ns.SetWeight, id, r.stat, nil)
        Window.RefreshWeights()
    end)
    r.remove:SetPoint("LEFT", r.chip, "RIGHT", 6, 0)
    W.Tooltip(r.remove, "Remove", "The stat no longer counts (same as an empty weight).")
    wRows[i] = r
    return r
end

local function Header(i)
    local h = wHeaders[i]
    if h then return h end
    h = W.Text(weightsScroll.child, 11, C.dim)
    wHeaders[i] = h
    return h
end

local function Chip(i)
    local c = chips[i]
    if c then return c end
    c = CreateFrame("Button", nil, weightsScroll.child, "BackdropTemplate")
    c:SetHeight(18)
    c.text = W.Text(c, 11, { 1, 0.55, 0.5 })
    c.text:SetPoint("LEFT", 7, 0)
    W.Backdrop(c, { 0.35, 0.08, 0.07, 1 }, { 0.6, 0.15, 0.12, 1 })
    c:SetScript("OnClick", function(self)
        Quiet(ns.SetWeight, ns.SelectedId(), self.stat, nil)
        Window.RefreshWeights()
    end)
    W.Tooltip(c, "Exclusion", "Items with this stat or type get no arrow. Click to remove.")
    chips[i] = c
    return c
end

local function ChipText(stat, p)
    local ls = p.levelScale and p.levelScale[stat]
    if not ls then return "|cff9d9d9dfixed|r" end
    local pre = ls.from and ("from " .. ls.from .. ": ") or ""
    return W.AccentHex() .. pre .. Fmt(ls.lo) .. " -> " .. Fmt(ls.hi) .. "|r"
end

local function AddStatItems(id, p, hidden, forExclude)
    local items = {}
    for _, sec in ipairs(ns.STAT_SECTIONS) do
        local block = {}
        for _, st in ipairs(sec.stats) do
            local key = st[1]
            local shown = p.weights[key] ~= nil or (p.levelScale and p.levelScale[key])
            local ignored = p.ignore and p.ignore[key]
            if not hidden[key] and not ignored and (forExclude or not shown) then
                block[#block + 1] = { text = st[2], func = function()
                    if forExclude then
                        Quiet(ns.SetWeight, id, key, "X")
                    else
                        Quiet(ns.SetWeight, id, key, 0)
                    end
                    Window.RefreshWeights()
                end }
            end
        end
        if #block > 0 then
            items[#items + 1] = { header = true, text = sec.title }
            for _, it in ipairs(block) do items[#items + 1] = it end
        end
    end
    return items
end

function Window.RefreshWeights()
    if not (frame and frame:IsShown() and mode == "profile") then return end
    local id, p = Selected()
    if not p then return end
    local s = ns.Settings()
    local hidden = ns.HiddenRows(p)
    local sw = weightsScroll:GetWidth()
    if sw and sw > 1 then weightsScroll.child:SetWidth(sw) end
    local y, n, nh = -4, 0, 0
    for _, sec in ipairs(ns.STAT_SECTIONS) do
        local rows = {}
        for _, st in ipairs(sec.stats) do
            local key = st[1]
            local scaled = p.levelScale and p.levelScale[key]
            local ignored = p.ignore and p.ignore[key]
            if not hidden[key] and not ignored and (s.showAllStats or p.weights[key] ~= nil or scaled) then
                rows[#rows + 1] = st
            end
        end
        if #rows > 0 then
            nh = nh + 1
            local h = Header(nh)
            h:ClearAllPoints()
            h:SetPoint("TOPLEFT", weightsScroll.child, "TOPLEFT", 4, y - 6)
            h:SetText(sec.title:sub(1, 1) .. sec.title:sub(2):lower())
            h:Show()
            y = y - 22
            for _, st in ipairs(rows) do
                n = n + 1
                local r = WeightRow(n)
                local key = st[1]
                r.stat, r.desc = key, st[3]
                r:ClearAllPoints()
                r:SetPoint("TOPLEFT", weightsScroll.child, "TOPLEFT", 0, y)
                r:SetPoint("RIGHT", weightsScroll.child, "RIGHT", -8, 0)
                r.label:SetText(st[2])
                local scaled = p.levelScale and p.levelScale[key]
                local v = scaled and (math.floor(ns.EffectiveWeight(p, key) * 100 + 0.5) / 100) or (pendingSet[key] or p.weights[key] or 0)
                local top = NiceMax(scaled and math.max(math.abs(scaled.lo or 0), math.abs(scaled.hi or 0)) or v)
                local lo = (v < 0 or (scaled and ((scaled.lo or 0) < 0 or (scaled.hi or 0) < 0))) and -top or 0
                local step = (top <= 3) and 0.05 or ((top <= 10) and 0.1 or 0.5)
                r.slider:SetQuiet(lo, top, step, v)
                r.slider:SetEnabled(not scaled)
                r.valueText = Fmt(v)
                r.edit:SetText(r.valueText)
                r.edit:SetEnabled(not scaled)
                r.edit:SetTextColor(scaled and 0.6 or 1, scaled and 0.6 or 1, scaled and 0.6 or 1)
                r.chip:SetLabel(ChipText(key, p))
                local zero = not scaled and (p.weights[key] == nil or p.weights[key] == 0)
                local c = zero and C.dim or C.text
                r.label:SetTextColor(c[1], c[2], c[3])
                r:Show()
                y = y - ROW_H
            end
        end
    end
    for i = n + 1, #wRows do wRows[i]:Hide() end
    for i = nh + 1, #wHeaders do wHeaders[i]:Hide() end

    -- add a stat / show all
    y = y - 8
    addStatBtn:ClearAllPoints()
    addStatBtn:SetPoint("TOPLEFT", weightsScroll.child, "TOPLEFT", 4, y)
    showAllToggle:ClearAllPoints()
    showAllToggle:SetPoint("LEFT", addStatBtn, "RIGHT", 14, 0)
    showAllToggle:Refresh()
    y = y - 30

    -- exclusions as chips, wrapping
    excludeLabel:ClearAllPoints()
    excludeLabel:SetPoint("TOPLEFT", weightsScroll.child, "TOPLEFT", 4, y - 3)
    local keys = {}
    for k in pairs(p.ignore or {}) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return (ns.STAT_LABEL[a] or a) < (ns.STAT_LABEL[b] or b) end)
    local x, maxX = 90, math.max(300, (weightsScroll:GetWidth() or 500) - 20)
    for i, k in ipairs(keys) do
        local c = Chip(i)
        c.stat = k
        c.text:SetText((ns.STAT_LABEL[k] or k) .. "  x")
        local w = c.text:GetStringWidth() + 14
        c:SetWidth(w)
        if x + w > maxX then x = 90; y = y - 22 end
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", weightsScroll.child, "TOPLEFT", x, y)
        c:Show()
        x = x + w + 6
    end
    for i = #keys + 1, #chips do chips[i]:Hide() end
    if x + 130 > maxX then x = 90; y = y - 22 end
    excludeAdd:ClearAllPoints()
    excludeAdd:SetPoint("TOPLEFT", weightsScroll.child, "TOPLEFT", x, y)
    y = y - 30
    weightsScroll:SetContentHeight(-y)
end

-------------------------------------------------------------------------------
--  Test field: drop an item, see each stat's share of the score
-------------------------------------------------------------------------------
local testBox, testLink

local function FillTest()
    if not testBox then return end
    local id, p = Selected()
    if not (testLink and p) then
        testBox.title:SetText("|cff9d9d9dDrop an item here: shows how each stat adds to its score|r")
        testBox.body:SetText("")
        return
    end
    local s = ns.ItemString(testLink)
    local info = s and ns.Parse(s)
    if info == nil then
        testBox.title:SetText(testLink .. "  |cff9d9d9d(loading ...)|r")
        C_Timer.After(0.5, FillTest)
        return
    end
    if not info then
        testBox.title:SetText(testLink .. "  |cff9d9d9dis not equipment|r")
        testBox.body:SetText("")
        return
    end
    local score = ns.Score(id, s)
    local head = testLink .. "   " .. ns.ProfileHex(id) .. p.name .. "|r: "
    if score == false then
        head = head .. "|cffff5040excluded|r"
    elseif score then
        head = head .. "|cffffffff" .. Fmt(math.floor(score * 10 + 0.5) / 10) .. "|r"
        local base = ns.Baseline(id, info)
        if type(base) == "number" and not ns.IsEquipped(s) then
            local d = score - base
            head = head .. "  " .. (d >= 0 and "|cff40ff40+" or "|cffff5040") .. Fmt(math.floor(d * 10 + 0.5) / 10)
                .. "|r |cff9d9d9dvs. equipped|r"
        end
    end
    testBox.title:SetText(head)
    local parts = {}
    for st, v in pairs(info.stats) do
        local wt = (p.levelScale and p.levelScale[st]) and ns.EffectiveWeight(p, st) or p.weights[st]
        if wt and wt ~= 0 then
            local b = ns.RaceBonus(st)
            parts[#parts + 1] = { st = st, v = v, w = wt, b = b, c = v * (wt + b) }
        end
    end
    for flag in pairs(info.flags) do
        local wt = p.weights[flag]
        if wt and wt ~= 0 then parts[#parts + 1] = { st = flag, v = 1, w = wt, c = wt } end
    end
    table.sort(parts, function(a, b) return a.c > b.c end)
    local out = {}
    for _, e in ipairs(parts) do
        local wtxt = Fmt(math.floor(e.w * 100 + 0.5) / 100)
        if e.b and e.b ~= 0 then wtxt = "(" .. wtxt .. " + " .. Fmt(e.b) .. " Troll)" end
        out[#out + 1] = ("%s |cff9d9d9d%s x %s =|r %s"):format(ns.STAT_LABEL[e.st] or e.st,
            Fmt(math.floor(e.v * 100 + 0.5) / 100), wtxt, Fmt(math.floor(e.c * 10 + 0.5) / 10))
    end
    testBox.body:SetText(#out > 0 and table.concat(out, "   ·   ") or "|cff9d9d9dNone of this item's stats has a weight.|r")
end

local function CreateTestBox(parent)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    W.Backdrop(b, C.panel, C.line)
    b.title = W.Text(b, 12)
    b.title:SetPoint("TOPLEFT", 10, -8)
    b.title:SetPoint("RIGHT", -10, 0)
    b.body = W.Text(b, 11, C.text)
    b.body:SetPoint("TOPLEFT", 10, -28)
    b.body:SetPoint("BOTTOMRIGHT", -10, 8)
    b.body:SetWordWrap(true)
    b.body:SetJustifyV("TOP")
    local function Take()
        local kind, _, link = GetCursorInfo()
        if kind == "item" and link then
            testLink = link
            ClearCursor()
            FillTest()
            return true
        end
    end
    b:SetScript("OnReceiveDrag", Take)
    b:RegisterForClicks("AnyUp")
    b:SetScript("OnClick", function(self, button)
        if Take() then return end
        if button == "RightButton" then testLink = nil; FillTest() end
    end)
    W.Tooltip(b, "Test field", "Drag an item from your bags here. Right-click clears the field.")
    testBox = b
    return b
end

-------------------------------------------------------------------------------
--  Profile view (right side)
-------------------------------------------------------------------------------
local pv = {}

local function CreateProfileView(parent)
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints()
    pv.frame = v

    pv.name = W.Text(v, 15)
    pv.name:SetPoint("TOPLEFT", 14, -12)
    pv.hint = W.Text(v, 10, C.muted, "RIGHT")
    pv.hint:SetPoint("TOPRIGHT", -14, -14)
    pv.hint:SetText("Right-click a profile on the left: rename, copy, update, export, reset, delete")

    -- second line: class, color, priority, switches
    local y = -40
    local l1 = W.Text(v, 11, C.dim); l1:SetPoint("TOPLEFT", 14, y - 4); l1:SetText("Class")
    pv.class = W.Dropdown(v, 96, function()
        local _, p = Selected()
        return p and ns.ClassColored(p.class) or ""
    end, function()
        local id, p = Selected()
        local items = {}
        for _, c in ipairs(ns.CLASSES) do
            items[#items + 1] = { text = ns.ClassColored(c), checked = p and p.class == c,
                func = function() ns.SetProfileClass(id, c) end }
        end
        return items
    end)
    pv.class:SetPoint("LEFT", l1, "RIGHT", 6, 0)
    local l2 = W.Text(v, 11, C.dim); l2:SetPoint("LEFT", pv.class, "RIGHT", 10, 0); l2:SetText("Color")
    pv.color = W.Swatch(v, function() return ns.ProfileColor(ns.SelectedId()) end,
        function(r, g, b) ns.SetProfileColor(ns.SelectedId(), r, g, b) end)
    pv.color:SetPoint("LEFT", l2, "RIGHT", 6, 0)
    local l3 = W.Text(v, 11, C.dim); l3:SetPoint("LEFT", pv.color, "RIGHT", 10, 0); l3:SetText("Priority")
    pv.prio = W.Dropdown(v, 44, function() return tostring(ns.Priority(ns.SelectedId())) end, function()
        local id = ns.SelectedId()
        local items = {}
        for i = 10, 1, -1 do
            items[#items + 1] = { text = tostring(i), checked = ns.Priority(id) == i,
                func = function() ns.SetPriority(id, i) end }
        end
        return items
    end, "With several upgrade profiles it decides the arrow color and the tooltip order, never the score.")
    pv.prio:SetPoint("LEFT", l3, "RIGHT", 6, 0)
    pv.arrow = W.Toggle(v, function() local _, p = Selected(); return p and p.arrow end,
        function(on) ns.SetProfileFlag(ns.SelectedId(), "arrow", on) end, "Arrows",
        "Upgrade arrows for this profile.")
    pv.tooltip = W.Toggle(v, function() local _, p = Selected(); return p and p.tooltip end,
        function(on) ns.SetProfileFlag(ns.SelectedId(), "tooltip", on) end, "Tooltip",
        "This profile's score in the item tooltip.")
    pv.active = W.Toggle(v, function() return ns.IsActiveHere(ns.SelectedId()) end,
        function(on) ns.SetActiveHere(ns.SelectedId(), on) end, "Active",
        "Counts on this character (only profiles of your class).")
    -- right-aligned, so the switches never run past the window edge
    pv.active:SetPoint("TOPRIGHT", v, "TOPRIGHT", -12, -41)
    pv.tooltip:SetPoint("RIGHT", pv.active, "LEFT", -12, 0)
    pv.arrow:SetPoint("RIGHT", pv.tooltip, "LEFT", -12, 0)

    local line = W.Line(v)
    line:SetPoint("TOPLEFT", 10, -68)
    line:SetPoint("TOPRIGHT", -10, -68)

    weightsScroll = W.Scroll(v)
    weightsScroll:SetPoint("TOPLEFT", 10, -72)
    weightsScroll:SetPoint("BOTTOMRIGHT", -6, 104)

    addStatBtn = W.Button(weightsScroll.child, "+ Add stat", 130, 20, function(self)
        local id, p = Selected()
        if not p then return end
        W.OpenMenu(self, AddStatItems(id, p, ns.HiddenRows(p), false), 200)
    end)
    showAllToggle = W.Toggle(weightsScroll.child, function() return ns.Settings().showAllStats end,
        function(on) ns.Settings().showAllStats = on; Window.RefreshWeights() end, "Show all stats")
    excludeLabel = W.Text(weightsScroll.child, 12, C.dim)
    excludeLabel:SetText("Exclude:")
    excludeAdd = W.Button(weightsScroll.child, "+ Type or stat", 120, 18, function(self)
        local id, p = Selected()
        if not p then return end
        local hidden = ns.HiddenRows(p)
        local items = {}
        -- item types first: that is what one excludes most
        for _, sec in ipairs(ns.STAT_SECTIONS) do
            if sec.typeSection then
                items[#items + 1] = { header = true, text = "Item types" }
                for _, st in ipairs(sec.stats) do
                    if not hidden[st[1]] and not (p.ignore and p.ignore[st[1]]) then
                        local key = st[1]
                        items[#items + 1] = { text = st[2], func = function()
                            Quiet(ns.SetWeight, id, key, "X"); Window.RefreshWeights()
                        end }
                    end
                end
            end
        end
        W.OpenMenu(self, items, 200)
    end)

    local tb = CreateTestBox(v)
    tb:SetPoint("BOTTOMLEFT", 10, 10)
    tb:SetPoint("BOTTOMRIGHT", -10, 10)
    tb:SetHeight(86)
    return v
end

local function FillProfileView()
    local id, p = Selected()
    if not p then
        pv.name:SetText("|cff9d9d9dNo profile - click \"New\" on the left|r")
        return
    end
    pv.name:SetWidth(0)
    pv.name:SetText(ns.ProfileHex(id) .. p.name .. "|r")
    -- long names are cut ("...") before they reach the buttons on the right
    pv.name:SetWidth(math.min(pv.name:GetStringWidth() + 2, 300))
    pv.class:Refresh()
    pv.color:Refresh()
    pv.prio:Refresh()
    pv.arrow:Refresh()
    pv.tooltip:Refresh()
    pv.active:Refresh()
    pv.active:SetShown(p.class == ns.PlayerClass())
    Window.RefreshWeights()
    FillTest()
end

-------------------------------------------------------------------------------
--  Display settings (gear button)
-------------------------------------------------------------------------------
local dv = {}

local function S() return ns.Settings() end
local function SetS(key, value) S()[key] = value; ns.Changed("settings") end

local function CreateDisplayView(parent)
    local v = CreateFrame("Frame", nil, parent)
    v:SetAllPoints()
    v:Hide()
    dv.frame = v
    dv.widgets = {}
    local sc = W.Scroll(v)
    sc:SetPoint("TOPLEFT", 10, -10)
    sc:SetPoint("BOTTOMRIGHT", -6, 10)
    local c = sc.child
    local y = -4
    local function Head(text)
        local h = W.Text(c, 13)
        h:SetPoint("TOPLEFT", 4, y - 6)
        h:SetText(W.AccentHex() .. text .. "|r")
        y = y - 30
    end
    local function Add(widget, x)
        widget:SetPoint("TOPLEFT", c, "TOPLEFT", x or 8, y)
        dv.widgets[#dv.widgets + 1] = widget
        return widget
    end
    local function ToggleSetting(key, label, tip, x)
        return Add(W.Toggle(c, function() return S()[key] end, function(on) SetS(key, on) end, label, tip), x)
    end

    Head("Show upgrade arrows in")
    local spots = {
        { "arrowBags", "Bags" }, { "arrowBank", "Bank" }, { "arrowQuest", "Quest rewards" },
        { "arrowMerchant", "Merchants" }, { "arrowLoot", "Loot and rolls" }, { "arrowAH", "Auction House" },
        { "arrowAtlas", "AtlasLoot" }, { "arrowJournal", "Naowh Dungeon Journal" }, { "arrowCraft", "Naowh Professions" },
        { "arrowEnchant", "Enchants (Naowh Prof.)" },
    }
    dv.spots = spots
    for i, e in ipairs(spots) do
        local col = (i - 1) % 3
        ToggleSetting(e[1], e[2], ("Show the upgrade arrow on item buttons in %s."):format(e[2]), 8 + col * 180)
        if col == 2 then y = y - 26 end
    end
    if #spots % 3 ~= 0 then y = y - 26 end
    y = y - 8

    Head("Arrow")
    local lp = W.Text(c, 12, C.dim); lp:SetPoint("TOPLEFT", 8, y - 3); lp:SetText("Position")
    local POS = { TOPLEFT = "Top left", TOPRIGHT = "Top right", BOTTOMLEFT = "Bottom left", BOTTOMRIGHT = "Bottom right" }
    local posDD = W.Dropdown(c, 120, function() return POS[S().arrowPos] or S().arrowPos end, function()
        local items = {}
        for _, k in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
            items[#items + 1] = { text = POS[k], checked = S().arrowPos == k, func = function() SetS("arrowPos", k) end }
        end
        return items
    end)
    posDD:SetPoint("TOPLEFT", 90, y)
    dv.widgets[#dv.widgets + 1] = posDD
    local ls = W.Text(c, 12, C.dim); ls:SetPoint("TOPLEFT", 240, y - 3); ls:SetText("Size")
    local sizeVal = W.Text(c, 12)
    local size = W.Slider(c, 120, function(value)
        value = math.floor(value + 0.5)
        sizeVal:SetText(value)
        SetS("arrowSize", value)
    end)
    size:SetPoint("TOPLEFT", 290, y - 3)
    sizeVal:SetPoint("LEFT", size, "RIGHT", 8, 0)
    dv.size, dv.sizeVal = size, sizeVal
    y = y - 28

    local lc = W.Text(c, 12, C.dim); lc:SetPoint("TOPLEFT", 8, y - 3); lc:SetText("Color")
    local MODES = { profile = "Profile color", accent = "EUI accent", custom = "Custom color" }
    local colorDD = W.Dropdown(c, 120, function() return MODES[S().arrowColorMode] or MODES.profile end, function()
        local items = {}
        for _, k in ipairs({ "profile", "accent", "custom" }) do
            items[#items + 1] = { text = MODES[k], checked = S().arrowColorMode == k,
                func = function() SetS("arrowColorMode", k); Window.Refresh() end }
        end
        return items
    end)
    colorDD:SetPoint("TOPLEFT", 90, y)
    dv.widgets[#dv.widgets + 1] = colorDD
    dv.swatch = W.Swatch(c, function() return S().arrowR, S().arrowG, S().arrowB end,
        function(r, g, b) local s = S(); s.arrowR, s.arrowG, s.arrowB = r, g, b; ns.Changed("settings") end)
    dv.swatch:SetPoint("LEFT", colorDD, "RIGHT", 8, 0)
    local lm = W.Text(c, 12, C.dim); lm:SetPoint("TOPLEFT", 240, y - 3); lm:SetText("Several")
    local MULTI = { best = "One arrow", each = "Arrow per profile" }
    local multiDD = W.Dropdown(c, 130, function() return MULTI[S().arrowMulti] or MULTI.best end, function()
        return {
            { text = MULTI.best .. " (highest priority)", checked = S().arrowMulti ~= "each", func = function() SetS("arrowMulti", "best") end },
            { text = MULTI.each .. " (max. 3)", checked = S().arrowMulti == "each", func = function() SetS("arrowMulti", "each") end },
        }
    end, "When an item is an upgrade for several profiles.")
    multiDD:SetPoint("TOPLEFT", 300, y)
    dv.widgets[#dv.widgets + 1] = multiDD
    -- greyed out while no place above shows arrows
    dv.arrowWidgets = { lp, posDD, ls, size, sizeVal, lc, colorDD, dv.swatch, lm, multiDD }
    y = y - 36

    Head("Tooltip")
    ToggleSetting("tooltipScores", "Score per profile", "One line per active profile in the item tooltip.")
    ToggleSetting("tooltipDelta", "Difference to equipped",
        "Next to each profile's score: how much better or worse than what you wear in that slot.", 240)
    y = y - 34

    Head("Rules")
    ToggleSetting("bestArmorOnly", "Best armor type only", "Plate wearers see no arrows on leather and so on.")
    ToggleSetting("countEnchants", "Count enchants on equipped items",
        "Stat enchants on your equipped items count in the comparison.", 240)
    y = y - 30
    local lt = W.Text(c, 12, C.dim); lt:SetPoint("TOPLEFT", 8, y - 3); lt:SetText("Troll: Spirit +")
    local trollVal = W.Text(c, 12)
    local troll = W.Slider(c, 140, function(value)
        value = math.floor(value * 20 + 0.5) / 20
        trollVal:SetText(Fmt(value))
        S().trollSpiritBonus = value
        if dv.trollTimer then dv.trollTimer:Cancel() end
        dv.trollTimer = C_Timer.NewTimer(0.25, function() dv.trollTimer = nil; ns.Changed("weights") end)
    end)
    troll:SetPoint("TOPLEFT", 110, y - 3)
    trollVal:SetPoint("LEFT", troll, "RIGHT", 8, 0)
    local trollNote = W.Text(c, 11, C.muted)
    trollNote:SetPoint("LEFT", trollVal, "RIGHT", 14, 0)
    trollNote:SetText("Troll Warriors and Rogues only: Regeneration (+20%, 20% in combat)")
    dv.troll, dv.trollVal = troll, trollVal
    y = y - 34

    Head("Other")
    ToggleSetting("minimapButton", "Minimap button", "The Destroza Upgrades button at the minimap. Off: open the window with /dupgrades.")
    local reset = W.Button(c, "Reset all display settings", 270, 20, function()
        W.Popup({ title = "Reset?", text = "Every setting on this page goes back to its default. Profiles stay.",
            okText = "Reset", onOk = function() ns.ResetSettings(); ns.Changed("settings"); Window.Refresh() end })
    end)
    reset:SetPoint("TOPLEFT", c, "TOPLEFT", 240, y)
    local prof = W.Button(c, "Settings profiles", 160, 20, function()
        if _G.DestrozaProfiles then DestrozaProfiles.Open("statweights") end
    end)
    prof:SetPoint("LEFT", reset, "RIGHT", 10, 0)
    W.Tooltip(prof, "Settings profiles", "Account-wide profiles of the settings on this page: a Default for every character, own choice per character, export and import. Your stat profiles are not part of it.")
    y = y - 40
    sc:SetContentHeight(-y)
    return v
end

local function FillDisplayView()
    for _, w in ipairs(dv.widgets) do if w.Refresh then w:Refresh() end end
    local s = S()
    dv.size:SetQuiet(10, 24, 1, s.arrowSize or 18)
    dv.sizeVal:SetText(s.arrowSize or 18)
    dv.swatch:Refresh()
    dv.swatch:SetShown(s.arrowColorMode == "custom")
    local anyArrow = false
    for _, e in ipairs(dv.spots) do if s[e[1]] then anyArrow = true; break end end
    for _, w in ipairs(dv.arrowWidgets) do
        w:SetAlpha(anyArrow and 1 or 0.35)
        if w.EnableMouse then w:EnableMouse(anyArrow) end
    end
    dv.troll:SetQuiet(0, 1.5, 0.05, s.trollSpiritBonus or 0.75)
    dv.trollVal:SetText(Fmt(s.trollSpiritBonus or 0.75))
end

-------------------------------------------------------------------------------
--  Window
-------------------------------------------------------------------------------
local function Create()
    frame = W.Window("DestrozaStatWeightsFrame", WIDTH, HEIGHT, ns.TITLE, "windowPos")
    local head = frame.head
    -- Version, small and dim, right after the title
    frame.version = W.Text(head, 10, C.muted)
    frame.version:SetPoint("LEFT", frame.title, "RIGHT", 8, -1)
    frame.version:SetText("v" .. (((C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata)(ADDON_NAME, "Version") or "?"))

    frame.gear = W.IconButton(head, 20, "Interface\\Buttons\\UI-OptionsButton", function()
        mode = (mode == "display") and "profile" or "display"
        Window.Refresh()
    end)
    frame.gear:SetPoint("RIGHT", frame.close, "LEFT", -6, 0)
    W.Tooltip(frame.gear, "Settings", "Arrows, tooltip, rules and the minimap button. Click again to go back to the profiles.")
    frame.who = W.Text(head, 11, C.dim, "RIGHT")
    frame.who:SetPoint("RIGHT", frame.gear, "LEFT", -10, 0)

    -- tabs: the window shows one page at a time
    frame.tabs = {}
    local prevTab
    for _, t in ipairs({ { "weights", "Stat Weights" }, { "ah", "AH Upgrades" } }) do
        local tab = W.Button(head, t[2], 100, 20, function() Window.ShowPage(t[1]) end)
        if prevTab then tab:SetPoint("LEFT", prevTab, "RIGHT", 4, 0)
        else tab:SetPoint("LEFT", frame.version, "RIGHT", 14, 1) end
        frame.tabs[t[1]] = tab
        prevTab = tab
    end

    weightsPage = CreateFrame("Frame", nil, frame.body)
    weightsPage:SetAllPoints(frame.body)
    ahPage = CreateFrame("Frame", nil, frame.body)
    ahPage:SetAllPoints(frame.body)
    ahPage:Hide()
    if ns.AH and ns.AH.Build then ns.AH.Build(ahPage):Show() end

    -- left: profiles
    local left = CreateFrame("Frame", nil, weightsPage, "BackdropTemplate")
    left:SetPoint("TOPLEFT")
    left:SetPoint("BOTTOMLEFT")
    left:SetWidth(LEFT_W)
    W.Backdrop(left, C.panel, { 0, 0, 0, 0 })
    local sep = W.Line(weightsPage, true)
    sep:SetPoint("TOPLEFT", left, "TOPRIGHT")
    sep:SetPoint("BOTTOMLEFT", left, "BOTTOMRIGHT")
    local cap = W.Text(left, 11, C.muted)
    cap:SetPoint("TOPLEFT", 8, -8)
    cap:SetText("Profiles  |cff6b6b70· box = active|r")
    list = W.Scroll(left)
    list:SetPoint("TOPLEFT", 2, -26)
    list:SetPoint("BOTTOMRIGHT", -2, 40)
    local new = W.Button(left, "+ New", 64, 22, function()
        W.Popup({ title = "New profile", text = "Name of the new profile (class: yours).", input = true,
            initial = "", okText = "Create", onOk = function(text) ns.CreateProfile(text, ns.PlayerClass()) end })
    end, true)
    new:SetPoint("BOTTOMLEFT", 8, 10)
    local imp = W.Button(left, "Import", 64, 22, function()
        W.Popup({ title = "Import Pawn scale", text = "Paste a Pawn scale tag: ( Pawn: v1: \"Name\": ... )",
            input = true, initial = "", okText = "Import", onOk = function(text)
                local id, err = ns.ImportScaleTag(text)
                if not id then ns.Print("Import failed: " .. tostring(err)) end
            end })
    end)
    imp:SetPoint("LEFT", new, "RIGHT", 6, 0)

    -- right
    right = CreateFrame("Frame", nil, weightsPage)
    right:SetPoint("TOPLEFT", LEFT_W + 1, 0)
    right:SetPoint("BOTTOMRIGHT")
    profileView = CreateProfileView(right)
    displayView = CreateDisplayView(right)

    frame:SetScript("OnShow", function() Window.Refresh() end)
    frame:SetScript("OnHide", function()
        W.CloseMenu()
        if scalePop then scalePop:Hide() end
    end)
    frame:RestorePosition()
end

local function PaintTabs()
    for key, tab in pairs(frame.tabs) do
        tab.primary = (key == page)
        tab:Paint()
    end
    weightsPage:SetShown(page == "weights")
    ahPage:SetShown(page == "ah")
    frame.gear:SetShown(page == "weights")
end

function Window.ShowPage(p)
    if InCombatLockdown() and not frame then ns.Print("Not possible in combat.") return end
    if not frame then Create() end
    page = p
    W.CloseMenu()
    if scalePop then scalePop:Hide() end
    frame:Show()
    PaintTabs()
    Window.Refresh()
end

-- minimap / slash: open on that page, close when it is already showing
function Window.TogglePage(p)
    if frame and frame:IsShown() and page == p then frame:Hide() return end
    Window.ShowPage(p)
end

function Window.Refresh()
    if not (frame and frame:IsShown()) then return end
    PaintTabs()
    local _, cls = UnitClass("player")
    frame.who:SetText((UnitName("player") or "") .. " · " .. ns.ClassColored(cls) .. " " .. (UnitLevel("player") or ""))
    frame.mark:SetVertexColor(ns.Accent())
    -- the gear lights up in the accent color while the settings are open
    frame.gear.primary = (mode == "display")
    frame.gear:Paint()
    BuildList()
    profileView:SetShown(mode == "profile")
    displayView:SetShown(mode == "display")
    if mode == "profile" then FillProfileView() else FillDisplayView() end
end

function Window.Toggle()
    if InCombatLockdown() and not frame then ns.Print("Not possible in combat.") return end
    if not frame then Create() end
    frame:SetShown(not frame:IsShown())
end

function Window.Open()
    if not frame then Create() end
    frame:Show()
end

ns.OnChange(function(what)
    if quiet > 0 then
        -- our own slider / field: the list and the open page keep their state
        if frame and frame:IsShown() and what ~= "weights" then Window.Refresh() end
        if testBox and testLink then FillTest() end
        return
    end
    Window.Refresh()
end)

-------------------------------------------------------------------------------
--  Takeover from EUI-StatWeights (see Core.lua): switch the old addon off for
--  this character and offer a reload.
-------------------------------------------------------------------------------
local prevLogin = ns.OnLogin
function ns.OnLogin()
    if prevLogin then prevLogin() end
    if not ns.OldAddonLoaded() then return end
    if C_AddOns and C_AddOns.DisableAddOn then pcall(C_AddOns.DisableAddOn, "EUI-StatWeights", UnitName("player")) end
    C_Timer.After(3, function()
        local text = ns.migrated
            and "Profiles and settings were taken over from EUI-StatWeights. EUI-StatWeights is now off for this character."
            or "EUI-StatWeights is now off for this character (Destroza Upgrades replaces it)."
        W.Popup({ title = ns.TITLE, okText = "Reload",
            text = text .. " Reload so only Destroza Upgrades runs. Once all characters are taken over, you can delete the EUI-StatWeights folder.",
            onOk = function() ReloadUI() end })
    end)
end
