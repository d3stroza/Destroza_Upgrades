-- Destroza_Upgrades EnchantPage.lua
-- The Enchants tab: your gear slot by slot with the enchant it carries now and
-- the one you want, scored with a stat profile, and what the new ones cost.
--   * enchants: Naowh's Enchanting recipes (P.EnchantSlots) and their reagents
--     (P.RecipeReagents); the arcanums for head and legs come from librams
--     (Lorekeeper Lydros in Dire Maul, Mathredis Firestar in Burning Steppes);
--   * score: the profile's weights; health counts as stamina and mana as
--     intellect at 16.5 : 1 (15 per point, +10 % Blessing of Kings), weapon damage as the weapon's DPS. An enchant whose
--     stats the profile does not weight shows "?";
--   * prices: Naowh's AH market price; what your characters hold (bags, bank,
--     mail, via Syndicator) is not bought again; soulbound parts you must loot.
--   * a mini view: the chosen enchants as a checklist with their materials.
-- Nothing runs until the tab or the mini view is opened.

local ADDON_NAME, ns = ...
local W = ns.W
local C = W.C

local E = {}
ns.EnchantPage = E

local SLOTS = { 1, 3, 15, 5, 9, 10, 6, 7, 8, 16, 17 }
local SLOT_NAME = {
    [1] = "Head", [3] = "Shoulder", [5] = "Chest", [6] = "Waist", [7] = "Legs", [8] = "Feet",
    [9] = "Wrist", [10] = "Hands", [15] = "Back", [16] = "Main Hand", [17] = "Off Hand",
}
local ROW_H = 30
local LYDROS = "Lorekeeper Lydros (Dire Maul, Athenaeum)"
local MATHREDIS = "Mathredis Firestar (Burning Steppes, Flame Crest 65, 24)"

-------------------------------------------------------------------------------
--  Arcanums (head and legs) from librams. Classic quest data; Forever kept them.
-------------------------------------------------------------------------------
local PBD, LBS, BD = 18335, 14344, 11754   -- Pristine Black Diamond, Large Brilliant Shard, Black Diamond
local ARCANA = {
    -- Dire Maul: soulbound arcanums, no gold
    { item = 18329, libram = 18332, giver = LYDROS, mats = { { PBD, 1 }, { LBS, 2 }, { 12938, 2 } },
      lines = { "Equip: Increases your attack speed by 1%." } },                      -- Rapidity
    { item = 18330, libram = 18333, giver = LYDROS, mats = { { PBD, 1 }, { LBS, 4 }, { 12753, 2 } },
      lines = { "Equip: Increases damage and healing done by magical spells and effects by up to 8." } }, -- Focus
    { item = 18331, libram = 18334, giver = LYDROS, mats = { { PBD, 1 }, { LBS, 2 }, { 12735, 1 } },
      lines = { "Equip: Increases your chance to dodge an attack by 1%." } },        -- Protection
    -- Burning Steppes: lesser arcanums (tradeable, also on the AH), 30 gold each
    { item = 11642, libram = 11733, giver = MATHREDIS, gold = 300000, tradeable = true,
      mats = { { BD, 1 }, { 8411, 1 }, { 11952, 4 } }, lines = { "+100 Health" } },  -- Constitution
    { item = 11643, libram = 11734, giver = MATHREDIS, gold = 300000, tradeable = true,
      mats = { { BD, 1 }, { 11564, 4 }, { 11753, 1 } }, lines = { "+125 Armor" } },  -- Tenacity
    { item = 11644, libram = 11736, giver = MATHREDIS, gold = 300000, tradeable = true,
      mats = { { BD, 1 }, { 11567, 4 }, { 11751, 1 } }, lines = { "+20 Fire Resistance" } }, -- Resilience
    { item = 11622, libram = 11732, giver = MATHREDIS, gold = 300000, tradeable = true,
      mats = { { BD, 1 }, { 11752, 1 }, { 8424, 1 } }, lines = { "+150 Mana" } },    -- Rumination
}
-- Lesser Arcanum of Voracity: one quest, five rewards (+8 of one stat): the
-- stat is read from each item's use text.
for _, id in ipairs({ 11645, 11646, 11647, 11648, 11649 }) do
    ARCANA[#ARCANA + 1] = { item = id, libram = 11737, giver = MATHREDIS, gold = 300000, tradeable = true,
        mats = { { BD, 1 }, { 11563, 4 }, { 11951, 4 } }, voracity = true }
end
local ARC_BY_ITEM = {}
for _, a in ipairs(ARCANA) do ARC_BY_ITEM[a.item] = a end
local ARC_SLOTS = { [1] = true, [7] = true }

-- Soulbound Blasted Lands buffs some librams want: priced by their mats.
local MADE_FROM = {
    [8411] = { { 8392, 3 }, { 8393, 2 }, { 8394, 1 } },   -- Lung Juice Cocktail
    [8424] = { { 8396, 10 }, { 8391, 2 } },               -- Gizzard Gum
}

-------------------------------------------------------------------------------
--  Data helpers
-------------------------------------------------------------------------------
local function CDB()
    DestrozaStatWeightsCharDB = DestrozaStatWeightsCharDB or {}
    local c = DestrozaStatWeightsCharDB
    c.enchantPlan = c.enchantPlan or {}
    return c
end
local function Plan() return CDB().enchantPlan end

local function Naowh() return _G.NaowhForever end

local function Market(id)
    local nf = Naowh()
    if nf and type(nf.AuctionPrice) == "function" then
        local ok, p = pcall(nf.AuctionPrice, id)
        if ok and type(p) == "number" and p > 0 then return p end
    end
    local vp = nf and nf.Professions and nf.Professions.VendorPrices
    local v = vp and vp[id]
    if type(v) == "number" and v > 0 then return v end
end

-- How many of an item your characters hold (bags, bank, mail). Syndicator
-- when it is there, else this character's bags and bank.
local function Held(id)
    local S = _G.Syndicator
    if S and S.API and S.API.GetInventoryInfoByItemID then
        local ok, info = pcall(S.API.GetInventoryInfoByItemID, id, true, false)
        if ok and type(info) == "table" and info.characters then
            local n = 0
            for _, c in ipairs(info.characters) do
                n = n + (c.bags or 0) + (c.bank or 0) + (c.mail or 0)
            end
            return n
        end
    end
    return C_Item.GetItemCount(id, true) or 0
end

local function ItemName(id)
    local n = C_Item.GetItemNameByID(id)
    if not n and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
    return n
end
local function ItemIcon(id)
    return (C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or select(5, C_Item.GetItemInfoInstant(id)) or 134400
end

local function SpellName(spell)
    local n = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spell)
    if not n and GetSpellInfo then n = GetSpellInfo(spell) end
    return n
end
-- "Enchant Boots - Minor Speed" -> "Minor Speed"
local function ShortName(e)
    if e.kind == "arc" then
        local n = ItemName(e.id) or "Arcanum"
        local a = ARC_BY_ITEM[e.id]
        if a and a.voracity and a.stat then n = n .. " (" .. a.stat .. ")" end
        return n
    end
    local n = SpellName(e.id) or ("Enchant " .. e.id)
    return (n:gsub("^Enchant [%a%s]- %- ", ""))
end

-- enchant ID in an item link (0 = none)
local function EnchantID(link)
    local e = link and link:match("item:%d+:(%d*)")
    return tonumber(e) or 0
end

-------------------------------------------------------------------------------
--  What an enchant gives
-------------------------------------------------------------------------------
local arcStats = {}
local function ArcanumStats(a)
    if arcStats[a.item] then return arcStats[a.item] end
    local lines = a.lines
    if a.voracity then
        if not a.stat then
            local _, spell = C_Item.GetItemSpell(a.item)
            local desc = spell and C_Spell and C_Spell.GetSpellDescription and C_Spell.GetSpellDescription(spell)
            local n, stat = desc and desc:lower():match("(%d+) (%a+)")
            if not stat then
                if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(a.item) end
                if spell and Spell and Spell.CreateFromSpellID then
                    pcall(function() Spell:CreateFromSpellID(spell):ContinueOnSpellLoad(function() E.Queue() end) end)
                end
                return nil
            end
            a.stat = stat:gsub("^%l", string.upper)
            a.amount = tonumber(n)
        end
        lines = { "+" .. (a.amount or 8) .. " " .. a.stat }
    end
    local stats = {}
    for _, l in ipairs(lines) do ns._ParseLine(l, stats) end
    ns.HealthManaToStats(stats)
    arcStats[a.item] = stats
    return stats
end

-- stats of a choice on an item (bare item string); nil while loading
local function ChoiceStats(e, bare)
    if e.kind == "arc" then return ArcanumStats(ARC_BY_ITEM[e.id]) end
    local s = ns.EnchantStats(e.id)
    if not s then return nil end
    return bare and ns.EnchantStatsFor(s, bare) or s
end

local function Profile()
    local c = CDB()
    local id = c.enchantProfile
    if id and ns.GetProfile(id) then return id end
    return ns.ActiveProfiles()[1] or ns.SelectedId()
end

-- score of a choice: number, "?" (nothing weighted), or nil (loading)
local function ChoiceScore(e, bare)
    local stats = ChoiceStats(e, bare)
    if not stats then return nil end
    if not next(stats) then
        if e.kind ~= "arc" and ns.EnchantIsUtility and ns.EnchantIsUtility(e.id) then return "utility" end
        return "?"
    end
    local s = ns.ScoreStats(Profile(), stats)
    if not s then return "?" end
    if s == 0 then
        -- nothing of it is weighted in this profile
        local p = ns.GetProfile(Profile())
        local any = false
        for st in pairs(stats) do if p and p.weights and p.weights[st] then any = true end end
        if not any then return "?" end
    end
    return s
end

-------------------------------------------------------------------------------
--  Cost: what to buy, what to loot, what you have
-------------------------------------------------------------------------------
-- needs = { [item] = n } of one choice (made-from items expanded); gold in copper
local function ChoiceNeeds(e)
    local needs, gold, steps = {}, 0, nil
    local function Add(id, n)
        local mf = MADE_FROM[id]
        if mf and not Market(id) then
            for _, m in ipairs(mf) do needs[m[1]] = (needs[m[1]] or 0) + m[2] * n end
        else
            needs[id] = (needs[id] or 0) + n
        end
    end
    if e.kind == "arc" then
        local a = ARC_BY_ITEM[e.id]
        if a.tradeable and Market(a.item) then
            -- a lesser arcanum on the AH: compare with the libram turn-in
            local turnIn = (a.gold or 0) + (Market(a.libram) or math.huge)
            for _, m in ipairs(a.mats) do turnIn = turnIn + (Market(m[1]) or math.huge) * m[2] end
            if Market(a.item) <= turnIn then
                needs[a.item] = 1
                return needs, 0, { buy = true }
            end
        end
        Add(a.libram, 1)
        for _, m in ipairs(a.mats) do Add(m[1], m[2]) end
        gold = a.gold or 0
        steps = { giver = a.giver, libram = a.libram }
    else
        local nf = Naowh()
        local R = nf and nf.Professions and nf.Professions.RecipeReagents
        local r = R and R[e.id]
        if r then
            for i = 1, #r - 1, 2 do Add(r[i], r[i + 1]) end
        end
    end
    return needs, gold, steps
end

-- cost of the needs (copper), items without a price (loot yourself)
local function NeedsCost(needs, gold)
    local cost, loot = gold or 0, {}
    for id, n in pairs(needs) do
        local p = Market(id)
        if p then cost = cost + p * n else loot[#loot + 1] = id end
    end
    return cost, loot
end

-------------------------------------------------------------------------------
--  The choices for one slot
-------------------------------------------------------------------------------
local function Choices(slot, link)
    local out = {}
    if not link then return out end
    for spell in pairs(ns.EnchantSpells()) do
        if ns.EnchantFits(spell, link) then out[#out + 1] = { kind = "spell", id = spell } end
    end
    if ARC_SLOTS[slot] then
        for _, a in ipairs(ARCANA) do out[#out + 1] = { kind = "arc", id = a.item } end
    end
    return out
end

-- current enchant: its text from the tooltip (lines the bare item lacks)
local scan
local function TooltipLines(setter, ...)
    if not scan then
        scan = CreateFrame("GameTooltip", "DestrozaUpgradesEnchantScan", nil, "GameTooltipTemplate")
        scan:SetOwner(UIParent, "ANCHOR_NONE")
    end
    scan:ClearLines()
    scan:SetOwner(UIParent, "ANCHOR_NONE")
    local ok = pcall(scan[setter], scan, ...)
    local out = {}
    if not ok then return out end
    for i = 2, (scan:NumLines() or 0) do
        local fs = _G["DestrozaUpgradesEnchantScanTextLeft" .. i]
        local t = fs and fs:GetText()
        if t then
            local r, g, b = fs:GetTextColor()
            out[#out + 1] = { text = t, green = g > 0.9 and r < 0.2 and b < 0.2 }
        end
    end
    return out
end
local curCache = {}
local function CurrentEnchantText(slot, link)
    local key = link
    if curCache[key] ~= nil then return curCache[key] end
    if EnchantID(link) == 0 then curCache[key] = false return false end
    local with = TooltipLines("SetInventoryItem", "player", slot)
    local bare = {}
    local bs = ns.ItemString(link)
    local blink = bs and ("|cffffffff|H" .. bs .. "|h[x]|h|r")
    for _, l in ipairs(blink and TooltipLines("SetHyperlink", bs) or {}) do bare[l.text] = true end
    local txt
    for _, l in ipairs(with) do
        if l.green and not bare[l.text] and not l.text:find("^Equip:") and not l.text:find("^Use:")
            and not l.text:find("^%(") and not l.text:find("Set:") then
            txt = l.text
            break
        end
    end
    curCache[key] = txt or "Enchanted"
    return curCache[key]
end
local function CurrentScore(slot, link)
    if EnchantID(link) == 0 then return 0 end
    local id = Profile()
    local with, bare = ns.Score(id, ns.BuildItemString(link, true)), ns.Score(id, ns.ItemString(link))
    if with == nil or bare == nil then return nil end
    if not with or not bare then return "?" end
    return with - bare
end

-------------------------------------------------------------------------------
--  Totals over the plan: needs, cost, what is left to buy
-------------------------------------------------------------------------------
local function PlannedSlots()
    local out = {}
    for _, slot in ipairs(SLOTS) do
        local p = Plan()[slot]
        local link = GetInventoryItemLink("player", slot)
        if p and link then
            p.done = EnchantID(link) ~= 0 and EnchantID(link) ~= (p.was or 0)
            out[#out + 1] = { slot = slot, plan = p, link = link }
        end
    end
    return out
end

local function Totals()
    local all, gold, givers = {}, 0, {}
    for _, s in ipairs(PlannedSlots()) do
        if not s.plan.done then
            local needs, g, steps = ChoiceNeeds(s.plan)
            for id, n in pairs(needs) do all[id] = (all[id] or 0) + n end
            gold = gold + (g or 0)
            if steps and steps.giver then
                givers[#givers + 1] = { slot = s.slot, plan = s.plan, giver = steps.giver, libram = steps.libram, gold = g }
            end
        end
    end
    local rows, cost, buy, loot = {}, gold, 0, 0
    for id, n in pairs(all) do
        local have = Held(id)
        local p = Market(id)
        local short = math.max(0, n - have)
        rows[#rows + 1] = { id = id, need = n, have = have, each = p, short = short }
        if p then
            cost = cost + p * n
            buy = buy + p * short
        elseif short > 0 then
            loot = loot + 1
        end
    end
    table.sort(rows, function(a, b)
        if (a.short > 0) ~= (b.short > 0) then return a.short > 0 end
        return (ItemName(a.id) or "") < (ItemName(b.id) or "")
    end)
    return { rows = rows, cost = cost, buy = buy + gold, gold = gold, loot = loot, givers = givers }
end
E.Totals = Totals

-------------------------------------------------------------------------------
--  Shopping list (Naowh)
-------------------------------------------------------------------------------
function E.Shop()
    local nf = Naowh()
    local shop = nf and nf.Professions and nf.Professions.Shopping
    if not (shop and shop.AddItem) then ns.Print("Naowh's Shopping List is not available.") return end
    local n = 0
    for _, r in ipairs(Totals().rows) do
        if r.short > 0 and r.each then shop.AddItem(r.id, r.short); n = n + 1 end
    end
    ns.Print(n > 0 and ("%d lines added to Naowh's Shopping List."):format(n) or "Nothing to buy - you have it all.")
end

-------------------------------------------------------------------------------
--  "Best for my profile": per slot the choice with the highest score
-------------------------------------------------------------------------------
function E.Best()
    local changed = 0
    for _, slot in ipairs(SLOTS) do
        local link = GetInventoryItemLink("player", slot)
        if link then
            local cur = CurrentScore(slot, link)
            local bare = ns.ItemString(link)
            local best, bestS, bestCost
            for _, e in ipairs(Choices(slot, link)) do
                local s = ChoiceScore(e, bare)
                if type(s) == "number" and s > 0 then
                    local cost = NeedsCost(ChoiceNeeds(e))
                    if not bestS or s > bestS + 1e-6 or (math.abs(s - bestS) < 1e-6 and cost < bestCost) then
                        best, bestS, bestCost = e, s, cost
                    end
                end
            end
            if best and (type(cur) ~= "number" or bestS > cur + 1e-6) then
                Plan()[slot] = { kind = best.kind, id = best.id, was = EnchantID(link) }
                changed = changed + 1
            end
        end
    end
    ns.Print(changed > 0 and ("%d slots got a better enchant for %s."):format(changed, (ns.GetProfile(Profile()) or {}).name or "?")
        or "Your enchants are already the best for this profile.")
    E.Refresh()
end

-------------------------------------------------------------------------------
--  Page
-------------------------------------------------------------------------------
local page, scroll, rows, foot, matList, profileBtn
local picker

local function Fmt(v)
    if v == "?" then return "|cff6b6b70?|r" end
    if v == "utility" then return "|cff6b6b70Utility|r" end
    if not v then return "|cff6b6b70...|r" end
    return ns.FormatNumber and ns.FormatNumber(v) or ("%.1f"):format(v)
end

local OpenPicker   -- below

local function NewRow(parent)
    local r = CreateFrame("Frame", nil, parent)
    r:SetHeight(ROW_H)
    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints()
    r.bg:SetColorTexture(1, 1, 1, 0.025)
    r.slot = W.Text(r, 10, C.muted)
    r.slot:SetPoint("TOPLEFT", 8, -4)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(24, 24)
    r.icon:SetPoint("LEFT", 8, -4)
    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.iconHit = CreateFrame("Frame", nil, r)
    r.iconHit:SetAllPoints(r.icon)
    r.iconHit:EnableMouse(true)
    r.iconHit:SetScript("OnEnter", function(self)
        local p = self:GetParent()
        if not p.link then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetInventoryItem("player", p.slotID)
        GameTooltip:Show()
    end)
    r.iconHit:SetScript("OnLeave", GameTooltip_Hide)
    r.item = W.Text(r, 11)
    r.item:SetPoint("LEFT", r.icon, "RIGHT", 8, 6)
    r.item:SetWidth(210)
    r.cur = W.Text(r, 10, C.good)
    r.cur:SetPoint("LEFT", r.icon, "RIGHT", 8, -8)
    r.cur:SetWidth(210)
    r.curScore = W.Text(r, 11, C.dim, "RIGHT")
    r.curScore:SetPoint("LEFT", r, "LEFT", 260, 0)
    r.curScore:SetWidth(50)
    r.pick = W.Button(r, "", 250, 24, function(self) OpenPicker(self:GetParent()) end)
    r.pick:SetPoint("LEFT", r, "LEFT", 320, 0)
    r.pick.label:ClearAllPoints()
    r.pick.label:SetPoint("LEFT", 8, 0)
    r.pick.label:SetPoint("RIGHT", -16, 0)
    r.pick.label:SetJustifyH("LEFT")
    local arrow = W.Text(r.pick, 10, C.dim)
    arrow:SetPoint("RIGHT", -6, 0)
    arrow:SetText("v")
    W.Tooltip(r.pick, "Pick an enchant", "Every enchant for this slot, the best for your profile first. Right-click: clear.")
    r.pick:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r.pick:SetScript("OnClick", function(self, button)
        local p = self:GetParent()
        if button == "RightButton" then
            W.OpenMenu(self, { { text = "Keep the current enchant (clear)", func = function() Plan()[p.slotID] = nil; E.Refresh() end } })
            return
        end
        OpenPicker(p)
    end)
    r.newScore = W.Text(r, 11, C.text, "RIGHT")
    r.newScore:SetPoint("LEFT", r.pick, "RIGHT", 6, 0)
    r.newScore:SetWidth(70)
    r.cost = W.Text(r, 11, C.text, "RIGHT")
    r.cost:SetPoint("RIGHT", r, "RIGHT", -10, 0)
    r.cost:SetWidth(110)
    local costHit = CreateFrame("Frame", nil, r)
    costHit:SetAllPoints(r.cost)
    costHit:EnableMouse(true)
    costHit:SetScript("OnEnter", function(self)
        local p = self:GetParent()
        local plan = Plan()[p.slotID]
        if not plan then return end
        local needs, gold, steps = ChoiceNeeds(plan)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine(ShortName(plan), 1, 1, 1)
        if steps and steps.buy then GameTooltip:AddLine("Cheaper to buy the arcanum on the AH than to hand in the libram.", 0.6, 0.9, 1, true) end
        if steps and steps.giver then GameTooltip:AddLine("Hand in at " .. steps.giver, 0.6, 0.9, 1, true) end
        for id, n in pairs(needs) do
            local pr = Market(id)
            GameTooltip:AddDoubleLine(("%dx %s  |cff888888(%d held)|r"):format(n, ItemName(id) or ("item " .. id), Held(id)),
                pr and W.Money(pr * n) or "|cffff9933loot yourself|r", 1, 1, 1, 1, 1, 1)
        end
        if gold and gold > 0 then GameTooltip:AddDoubleLine("Gold for the turn-in", W.Money(gold), 1, 1, 1, 1, 1, 1) end
        GameTooltip:Show()
    end)
    costHit:SetScript("OnLeave", GameTooltip_Hide)
    return r
end

local function PaintRow(r, slot)
    r.slotID = slot
    local link = GetInventoryItemLink("player", slot)
    r.link = link
    r.slot:SetText("")
    if not link then
        r.icon:SetTexture(nil)
        r.item:SetText("|cff6b6b70" .. SLOT_NAME[slot] .. ": nothing equipped|r")
        r.cur:SetText("")
        r.curScore:SetText("")
        r.pick:Hide(); r.newScore:SetText(""); r.cost:SetText("")
        return
    end
    local itemID = C_Item.GetItemInfoInstant(link)
    r.icon:SetTexture(ItemIcon(itemID))
    local name, _, q = C_Item.GetItemInfo(link)
    local hex = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q] and ITEM_QUALITY_COLORS[q].hex or "|cffffffff"
    r.item:SetText("|cff6b6b70" .. SLOT_NAME[slot] .. "|r  " .. hex .. (name or "...") .. "|r")
    local cur = CurrentEnchantText(slot, link)
    r.cur:SetText(cur and cur or "|cff6b6b70no enchant|r")
    local cs = CurrentScore(slot, link)
    r.curScore:SetText(Fmt(cs))
    local choices = Choices(slot, link)
    r.pick:SetShown(#choices > 0)
    local plan = Plan()[slot]
    if #choices == 0 then
        r.newScore:SetText("")
        r.cost:SetText("|cff6b6b70no enchants|r")
        return
    end
    if plan then
        local done = EnchantID(link) ~= 0 and EnchantID(link) ~= (plan.was or 0)
        r.pick:SetLabel((done and "|cff40ff40done:|r " or "") .. ShortName(plan))
        local s = ChoiceScore(plan, ns.ItemString(link))
        local gain = (type(s) == "number" and type(cs) == "number") and (s - cs) or nil
        r.newScore:SetText(Fmt(s) .. (gain and (gain > 0 and (" |cff40ff40+" .. Fmt(gain) .. "|r") or "") or ""))
        if done then
            r.cost:SetText("|cff40ff40on the gear|r")
        else
            local cost, loot = NeedsCost(ChoiceNeeds(plan))
            r.cost:SetText(W.Money(cost) .. (#loot > 0 and " |cffff9933*|r" or ""))
        end
    else
        r.pick:SetLabel("|cff9a9a9ekeep current|r")
        r.newScore:SetText("")
        r.cost:SetText("")
    end
end

local matRows = {}
local function PaintMats(t)
    for _, m in ipairs(matRows) do m:Hide() end
    local y = 0
    for i, row in ipairs(t.rows) do
        local m = matRows[i]
        if not m then
            m = CreateFrame("Frame", nil, matList.child)
            m:SetHeight(18)
            m.icon = m:CreateTexture(nil, "ARTWORK")
            m.icon:SetSize(16, 16)
            m.icon:SetPoint("LEFT", 4, 0)
            m.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            m.name = W.Text(m, 11)
            m.name:SetPoint("LEFT", m.icon, "RIGHT", 6, 0)
            m.name:SetWidth(300)
            m.have = W.Text(m, 11, C.text, "RIGHT")
            m.have:SetPoint("LEFT", m, "LEFT", 330, 0)
            m.have:SetWidth(80)
            m.price = W.Text(m, 11, C.text, "RIGHT")
            m.price:SetPoint("RIGHT", -10, 0)
            m.price:SetWidth(140)
            matRows[i] = m
        end
        m:ClearAllPoints()
        m:SetPoint("TOPLEFT", 0, -y)
        m:SetPoint("RIGHT", matList.child, "RIGHT")
        m.icon:SetTexture(ItemIcon(row.id))
        m.name:SetText(ItemName(row.id) or ("item " .. row.id))
        local col = row.short == 0 and "50e050" or "ff6060"
        m.have:SetText(("|cff%s%d/%d|r"):format(col, math.min(row.have, row.need), row.need))
        if row.each then
            m.price:SetText(row.short > 0 and ("buy %d: %s"):format(row.short, W.Money(row.each * row.short)) or "|cff50e050have|r")
        else
            m.price:SetText(row.short > 0 and "|cffff9933loot yourself|r" or "|cff50e050have|r")
        end
        m:Show()
        y = y + 18
    end
    for _, g in ipairs(t.givers) do
        -- libram turn-ins: where
        local i = #t.rows + _
        local m = matRows[i]
        if not m then
            m = CreateFrame("Frame", nil, matList.child)
            m:SetHeight(18)
            m.icon = m:CreateTexture(nil, "ARTWORK"); m.icon:SetSize(16, 16); m.icon:SetPoint("LEFT", 4, 0)
            m.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            m.name = W.Text(m, 11); m.name:SetPoint("LEFT", m.icon, "RIGHT", 6, 0); m.name:SetWidth(560)
            m.have = W.Text(m, 11); m.price = W.Text(m, 11)
            matRows[i] = m
        end
        m:ClearAllPoints()
        m:SetPoint("TOPLEFT", 0, -y)
        m:SetPoint("RIGHT", matList.child, "RIGHT")
        m.icon:SetTexture(ItemIcon(g.libram))
        m.name:SetText(("|cff88ccffTurn in|r %s at %s%s"):format(ItemName(g.libram) or "libram", g.giver,
            (g.gold or 0) > 0 and (" (" .. W.Money(g.gold) .. ")") or ""))
        m.have:SetText(""); m.price:SetText("")
        m:Show()
        y = y + 18
    end
    matList:SetContentHeight(y)
    if y == 0 then
        foot.empty:Show()
    else
        foot.empty:Hide()
    end
end

function E.Refresh()
    if not (page and page:IsVisible()) then
        if E.mini and E.mini:IsShown() then E.PaintMini() end
        return
    end
    for i, slot in ipairs(SLOTS) do PaintRow(rows[i], slot) end
    local t = Totals()
    foot.cost:SetText(W.Money(t.cost))
    foot.buy:SetText(t.buy > 0 and W.Money(t.buy) or "|cff50e050nothing|r")
    foot.loot:SetText(t.loot > 0 and ("|cffff9933%d to loot yourself (not counted)|r"):format(t.loot) or "")
    profileBtn:Refresh()
    PaintMats(t)
    if picker and picker:IsShown() and picker.row then E.PaintPicker() end
    if E.mini and E.mini:IsShown() then E.PaintMini() end
end

local queued = false
function E.Queue()
    if queued then return end
    queued = true
    C_Timer.After(0.3, function() queued = false; wipe(curCache); E.Refresh() end)
end

-------------------------------------------------------------------------------
--  Picker: every enchant for the slot, best score first
-------------------------------------------------------------------------------
local PICK_LINES, PICK_H = 16, 20

local function PickerRows(row)
    local link = row.link
    local bare = ns.ItemString(link)
    local cur = CurrentScore(row.slotID, link)
    local out = {}
    for _, e in ipairs(Choices(row.slotID, link)) do
        local s = ChoiceScore(e, bare)
        local cost, loot = NeedsCost(ChoiceNeeds(e))
        out[#out + 1] = { e = e, score = s, cost = cost, loot = #loot > 0, name = ShortName(e),
            gain = (type(s) == "number" and type(cur) == "number") and s - cur or nil }
    end
    table.sort(out, function(a, b)
        local sa = type(a.score) == "number" and a.score or -1
        local sb = type(b.score) == "number" and b.score or -1
        if sa ~= sb then return sa > sb end
        if a.cost ~= b.cost then return a.cost < b.cost end
        return a.name < b.name
    end)
    return out
end

local function BuildPicker()
    picker = CreateFrame("Frame", "DestrozaUpgradesEnchantPicker", UIParent, "BackdropTemplate")
    picker:SetSize(520, 64 + PICK_LINES * PICK_H)
    picker:SetFrameStrata("TOOLTIP")
    picker:SetClampedToScreen(true)
    picker:EnableMouse(true)
    W.Backdrop(picker, W.C.bg, W.C.border)
    tinsert(UISpecialFrames, "DestrozaUpgradesEnchantPicker")
    pcall(picker.RegisterEvent, picker, "GLOBAL_MOUSE_DOWN")
    picker:SetScript("OnEvent", function(self)
        if self:IsShown() and not self:IsMouseOver() and not (self.row and self.row.pick:IsMouseOver()) then self:Hide() end
    end)
    picker.title = W.Text(picker, 13)
    picker.title:SetPoint("TOPLEFT", 12, -10)
    local heads = { { "Enchant", 34, "LEFT" }, { "Score", 300, "RIGHT" }, { "Cost", 400, "RIGHT" }, { "per 1g", 480, "RIGHT" } }
    for _, h in ipairs(heads) do
        local t = W.Text(picker, 10, C.muted, h[3])
        if h[3] == "LEFT" then t:SetPoint("TOPLEFT", h[2], -32) else t:SetPoint("TOPRIGHT", picker, "TOPLEFT", h[2] + 30, -32) end
        t:SetText(h[1]:upper())
    end
    picker.lines = {}
    for i = 1, PICK_LINES do
        local l = CreateFrame("Button", nil, picker)
        l:SetHeight(PICK_H)
        l:SetPoint("TOPLEFT", 6, -46 - (i - 1) * PICK_H)
        l:SetPoint("RIGHT", picker, "RIGHT", -6, 0)
        local hl = l:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.06)
        l.mark = l:CreateTexture(nil, "ARTWORK"); l.mark:SetSize(6, 6); l.mark:SetPoint("LEFT", 6, 0); l.mark:SetTexture(W.FLAT)
        l.icon = l:CreateTexture(nil, "ARTWORK"); l.icon:SetSize(16, 16); l.icon:SetPoint("LEFT", 16, 0)
        l.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        l.name = W.Text(l, 11); l.name:SetPoint("LEFT", l.icon, "RIGHT", 6, 0); l.name:SetWidth(230)
        l.score = W.Text(l, 11, C.text, "RIGHT"); l.score:SetPoint("RIGHT", l, "LEFT", 318, 0); l.score:SetWidth(80)
        l.cost = W.Text(l, 11, C.text, "RIGHT"); l.cost:SetPoint("RIGHT", l, "LEFT", 418, 0); l.cost:SetWidth(96)
        l.per = W.Text(l, 11, C.dim, "RIGHT"); l.per:SetPoint("RIGHT", l, "LEFT", 498, 0); l.per:SetWidth(76)
        l:SetScript("OnClick", function(self)
            if not self.data then return end
            local r = picker.row
            Plan()[r.slotID] = { kind = self.data.e.kind, id = self.data.e.id, was = EnchantID(r.link) }
            picker:Hide()
            E.Refresh()
        end)
        l:SetScript("OnEnter", function(self)
            if not self.data then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            local e = self.data.e
            if e.kind == "arc" then GameTooltip:SetItemByID(e.id) else GameTooltip:SetSpellByID(e.id) end
            if self.data.loot then GameTooltip:AddLine("Some parts are soulbound: loot them yourself (not in the cost).", 1, 0.6, 0.2, true) end
            GameTooltip:Show()
        end)
        l:SetScript("OnLeave", GameTooltip_Hide)
        picker.lines[i] = l
    end
    picker:EnableMouseWheel(true)
    picker:SetScript("OnMouseWheel", function(self, d)
        local max = math.max(0, #(self.data or {}) - PICK_LINES)
        self.offset = math.max(0, math.min(max, (self.offset or 0) - d * 3))
        E.PaintPicker()
    end)
    picker.hint = W.Text(picker, 10, C.muted)
    picker.hint:SetPoint("BOTTOMLEFT", 12, 6)
    picker:Hide()
end

function E.PaintPicker()
    local r = picker.row
    if not (r and r.link) then picker:Hide() return end
    local data = PickerRows(r)
    picker.data = data
    local cur = Plan()[r.slotID]
    local off = picker.offset or 0
    for i, l in ipairs(picker.lines) do
        local d = data[i + off]
        l.data = d
        if d then
            local isPick = cur and cur.kind == d.e.kind and cur.id == d.e.id
            local ar, ag, ab = ns.Accent()
            l.mark:SetVertexColor(ar, ag, ab)
            l.mark:SetShown(isPick and true or false)
            l.icon:SetTexture(d.e.kind == "arc" and ItemIcon(d.e.id) or 136244)
            l.name:SetText(d.name)
            l.score:SetText(Fmt(d.score) .. (d.gain and d.gain > 0 and (" |cff40ff40+" .. Fmt(d.gain) .. "|r") or ""))
            l.cost:SetText(W.Money(d.cost) .. (d.loot and " |cffff9933*|r" or ""))
            l.per:SetText((type(d.score) == "number" and d.cost > 0) and Fmt(d.score / (d.cost / 10000)) or "")
            l:Show()
        else
            l:Hide()
        end
    end
    picker.hint:SetText(#data > PICK_LINES and ("Mouse wheel: more (%d enchants)"):format(#data) or "")
end

OpenPicker = function(row)
    if not row.link then return end
    if not picker then BuildPicker() end
    if picker:IsShown() and picker.row == row then picker:Hide() return end
    picker.row = row
    picker.offset = 0
    picker.title:SetText("Enchants for " .. SLOT_NAME[row.slotID] .. "  |cff6b6b70(" .. ((ns.GetProfile(Profile()) or {}).name or "?") .. ")|r")
    picker:ClearAllPoints()
    picker:SetPoint("TOPLEFT", row.pick, "BOTTOMLEFT", 0, -2)
    picker:Show()
    E.PaintPicker()
end

-------------------------------------------------------------------------------
--  Build the tab
-------------------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function() E.Queue() end)
local function Listen(on)
    ev:UnregisterAllEvents()
    if on then
        for _, e in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED", "UNIT_INVENTORY_CHANGED" }) do
            pcall(ev.RegisterEvent, ev, e)
        end
    end
end

function E.Build(parent)
    page = CreateFrame("Frame", nil, parent)
    page:SetAllPoints(parent)

    -- top bar
    profileBtn = W.Dropdown(page, 200, function()
        local p = ns.GetProfile(Profile())
        return "Profile: " .. (p and (ns.ProfileHex(Profile()) .. p.name .. "|r") or "?")
    end, function()
        local items = {}
        for _, id in ipairs(ns.SortedProfileIds()) do
            local p = ns.GetProfile(id)
            items[#items + 1] = { text = ns.ProfileHex(id) .. p.name .. "|r", checked = id == Profile(),
                func = function() CDB().enchantProfile = id; E.Refresh() end }
        end
        return items
    end, "The stat profile that scores the enchants.")
    profileBtn:SetPoint("TOPLEFT", 10, -8)
    local best = W.Button(page, "Best for my profile", 140, 22, function() E.Best() end, true)
    best:SetPoint("LEFT", profileBtn, "RIGHT", 8, 0)
    W.Tooltip(best, "Best for my profile", "Picks for every slot the enchant with the highest score for this profile, when it beats the one you have.")
    local clear = W.Button(page, "Clear", 70, 22, function()
        wipe(Plan()); E.Refresh()
    end)
    clear:SetPoint("LEFT", best, "RIGHT", 6, 0)
    W.Tooltip(clear, "Clear", "Forget every picked enchant.")
    local mini = W.Button(page, "Mini view", 90, 22, function() E.ShowMini() end)
    mini:SetPoint("TOPRIGHT", -10, -8)
    W.Tooltip(mini, "Mini view", "A small checklist of the picked enchants and their materials. Closes this window.")
    local shop = W.Button(page, "Shopping List", 110, 22, function() E.Shop() end)
    shop:SetPoint("RIGHT", mini, "LEFT", -6, 0)
    W.Tooltip(shop, "Shopping List", "Puts what is missing for the picked enchants on Naowh's Shopping List. What your characters hold (bags, bank, mail) is not bought again; soulbound parts you have to loot.")

    -- column heads
    local hy = -38
    local function Head(text, x, w, j)
        local t = W.Text(page, 10, C.muted, j or "LEFT")
        t:SetPoint("TOPLEFT", x, hy)
        if w then t:SetWidth(w) end
        t:SetText(text:upper())
    end
    Head("Item / current enchant", 40)
    Head("Score", 260, 50, "RIGHT")
    Head("New enchant", 320)
    Head("Score", 576, 70, "RIGHT")
    Head("Cost", 720, 110, "RIGHT")

    rows = {}
    for i = 1, #SLOTS do
        local r = NewRow(page)
        r:SetPoint("TOPLEFT", 0, -52 - (i - 1) * (ROW_H + 1))
        r:SetPoint("RIGHT", page, "RIGHT")
        rows[i] = r
    end

    -- footer: totals + materials
    local top = -52 - #SLOTS * (ROW_H + 1) - 6
    foot = CreateFrame("Frame", nil, page, "BackdropTemplate")
    foot:SetPoint("TOPLEFT", 0, top)
    foot:SetPoint("BOTTOMRIGHT")
    W.Backdrop(foot, C.panel, { 0, 0, 0, 0 })
    local l1 = W.Text(foot, 10, C.muted); l1:SetPoint("TOPLEFT", 10, -6); l1:SetText("ALL PICKED")
    foot.cost = W.Text(foot, 15); foot.cost:SetPoint("TOPLEFT", 10, -20)
    local l2 = W.Text(foot, 10, C.muted); l2:SetPoint("TOPLEFT", 160, -6); l2:SetText("STILL TO BUY")
    foot.buy = W.Text(foot, 15); foot.buy:SetPoint("TOPLEFT", 160, -20)
    foot.loot = W.Text(foot, 11); foot.loot:SetPoint("TOPLEFT", 320, -22)
    local l3 = W.Text(foot, 10, C.muted); l3:SetPoint("TOPLEFT", 10, -44); l3:SetText("MATERIALS  |cff6b6b70held = bags, bank, mail of all characters|r")
    matList = W.Scroll(foot)
    matList:SetPoint("TOPLEFT", 6, -58)
    matList:SetPoint("BOTTOMRIGHT", -6, 6)
    foot.empty = W.Text(foot, 11, C.muted)
    foot.empty:SetPoint("TOPLEFT", 12, -62)
    foot.empty:SetText("Pick an enchant for a slot, or press Best for my profile.")

    page:SetScript("OnShow", function() Listen(true); E.Refresh() end)
    page:SetScript("OnHide", function()
        if not (E.mini and E.mini:IsShown()) then Listen(false) end
        if picker then picker:Hide() end
    end)
    return page
end

-------------------------------------------------------------------------------
--  Mini view: the picked enchants as a checklist
-------------------------------------------------------------------------------
local MINI_W = 300
function E.BuildMini()
    local f = CreateFrame("Frame", "DestrozaUpgradesEnchantMini", UIParent, "BackdropTemplate")
    f:SetSize(MINI_W, 80)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint(1)
        CDB().enchantMiniPos = { p, rp, x, y }
    end)
    W.Backdrop(f, W.C.bg, W.C.border)
    f.title = W.Text(f, 12)
    f.title:SetPoint("TOPLEFT", 10, -8)
    local close = CreateFrame("Button", nil, f)
    close:SetSize(18, 18); close:SetPoint("TOPRIGHT", -4, -4)
    close.t = W.Text(close, 13); close.t:SetPoint("CENTER"); close.t:SetText("x"); close.t:SetTextColor(1, 1, 1, 0.6)
    close:SetScript("OnClick", function() f:Hide() end)
    -- maximize: back to the big window, the mini view closes
    local max = CreateFrame("Button", nil, f)
    max:SetSize(18, 18); max:SetPoint("RIGHT", close, "LEFT", -2, 0)
    max.t = W.Text(max, 12); max.t:SetPoint("CENTER"); max.t:SetText("[ ]"); max.t:SetTextColor(1, 1, 1, 0.6)
    max:SetScript("OnClick", function() f:Hide(); if ns.Window and ns.Window.ShowPage then ns.Window.ShowPage("enchants") end end)
    W.Tooltip(max, "Maximize", "Opens the big window on the Enchants tab and closes the mini view.")
    f.lines = {}
    f:SetScript("OnHide", function() if not (page and page:IsVisible()) then Listen(false) end end)
    local pos = CDB().enchantMiniPos
    if pos and pos[1] then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else f:SetPoint("RIGHT", -200, 0) end
    E.mini = f
    return f
end

local function MiniLine(i)
    local f = E.mini
    local l = f.lines[i]
    if l then return l end
    l = CreateFrame("Frame", nil, f)
    l:SetHeight(18)
    l.icon = l:CreateTexture(nil, "ARTWORK"); l.icon:SetSize(16, 16); l.icon:SetPoint("LEFT", 0, 0)
    l.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    l.text = W.Text(l, 11); l.text:SetPoint("LEFT", l.icon, "RIGHT", 6, 0); l.text:SetPoint("RIGHT", -60, 0)
    l.right = W.Text(l, 11, C.text, "RIGHT"); l.right:SetPoint("RIGHT", 0, 0); l.right:SetWidth(58)
    f.lines[i] = l
    return l
end

function E.PaintMini()
    local f = E.mini
    if not f then return end
    f.title:SetText("Enchants")
    local n, y = 0, -30
    local function Line(icon, text, right, dim)
        n = n + 1
        local l = MiniLine(n)
        l:ClearAllPoints()
        l:SetPoint("TOPLEFT", 10, y)
        l:SetPoint("RIGHT", f, "RIGHT", -10, 0)
        l.icon:SetTexture(icon)
        l.icon:SetDesaturated(dim and true or false)
        l.text:SetText(text)
        l.text:SetAlpha(dim and 0.5 or 1)
        l.right:SetText(right or "")
        l:Show()
        y = y - 18
    end
    local planned = PlannedSlots()
    for _, s in ipairs(planned) do
        local itemID = C_Item.GetItemInfoInstant(s.link)
        Line(ItemIcon(itemID), ("|cff9a9a9e%s:|r %s"):format(SLOT_NAME[s.slot], ShortName(s.plan)),
            s.plan.done and "|cff40ff40done|r" or "", s.plan.done)
    end
    local t = Totals()
    if #t.rows > 0 then
        y = y - 4
        for _, r in ipairs(t.rows) do
            local col = r.short == 0 and "50e050" or (r.each and "ff6060" or "ff9933")
            Line(ItemIcon(r.id), ItemName(r.id) or ("item " .. r.id), ("|cff%s%d/%d|r"):format(col, math.min(r.have, r.need), r.need), r.short == 0)
        end
    end
    for _, g in ipairs(t.givers) do
        Line(ItemIcon(g.libram), "|cff88ccffTurn in|r at " .. g.giver:gsub(" %(.*", ""), "")
    end
    if #planned == 0 then Line(134400, "|cff6b6b70No enchants picked.|r") end
    for i = n + 1, #f.lines do f.lines[i]:Hide() end
    f:SetHeight(-y + 8)
end

function E.ShowMini()
    if not E.mini then E.BuildMini() end
    -- the mini view replaces the big window
    local big = _G.DestrozaStatWeightsFrame
    if big and big:IsShown() then big:Hide() end
    E.mini:Show()
    Listen(true)
    E.PaintMini()
end

-- spell / item text arriving later
local prevRefresh = ns.RequestRefresh
function ns.RequestRefresh(...)
    if prevRefresh then prevRefresh(...) end
    if (page and page:IsVisible()) or (E.mini and E.mini:IsShown()) then E.Queue() end
end

-- weights or the profile changed: new scores
ns.OnChange(function()
    if (page and page:IsVisible()) or (E.mini and E.mini:IsShown()) then E.Queue() end
end)
