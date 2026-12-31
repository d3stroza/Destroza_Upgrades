-- Destroza_Upgrades AHUpgrades.lua
-- "AH Upgrades": cheap upgrades from the Auction House for the items you can
-- wear right now, laid out like the character panel.
--   * Prices: Naowh Forever's price list (NaowhForever.AuctionPriceList: the
--     release's daily prices merged with your own scan, whichever is newer),
--     so the list works anywhere, not only at the Auction House.
--   * Each item is scored with one active profile and compared with what you
--     wear (same rules as the arrows). Effective cost = AH price minus what a
--     vendor pays for the item later; value = score gained per gold of that.
--   * "Rank by" decides everywhere what is best: the item a slot shows, its
--     rank and tint, the list in the middle and the order of the offers.
--       Score = biggest gain, Value = most score per gold,
--       Long-term = score x the levels you keep it, per gold.
--   * How long an item stays the best: every item on the Auction House you can
--     wear in the next levels is scored with the weights of its level; the
--     first one that is clearly better ends it ("lasts until 40").
--   * Random-suffix items ("... of the Bear") come with their variants from
--     the last Auction House scan (AHSuffix.lua), no search needed.
--   * Budget: the combination over all slots with the most score for it.
--   * Clicking a slot lists everything better than what you wear there.
--   * Clicking an offer while the Auction House is open searches it there.

local ADDON_NAME, ns = ...
local W = ns.W
local C = W.C

local AH = {}
ns.AH = AH

local SLOT_W, SLOT_H = 175, 42
local ICON = 34
local BUDGET_MS = 6          -- work per frame while scoring
local RETRY_ROUNDS = 60      -- item data still loading: asked again at most this often ...
local STALL_ROUNDS = 6       -- ... and given up after this many rounds without progress
local SPAN = 15              -- levels looked ahead
local LATER_ROUNDS = 8       -- rounds of loading for the items of the next levels
local BETTER = 0.10          -- an item is replaced by one at least this much better
local KEEPER, SOON = 8, 2    -- levels: "keeper" from, "better soon" up to

local SLOT_DEFS = {
    left = {
        { key = "HEAD", slot = "HeadSlot", name = "Head" },
        { key = "NECK", slot = "NeckSlot", name = "Neck" },
        { key = "SHOULDER", slot = "ShoulderSlot", name = "Shoulder" },
        { key = "BACK", slot = "BackSlot", name = "Back" },
        { key = "CHEST", slot = "ChestSlot", name = "Chest" },
        { key = "WRIST", slot = "WristSlot", name = "Wrist" },
    },
    right = {
        { key = "HANDS", slot = "HandsSlot", name = "Hands" },
        { key = "WAIST", slot = "WaistSlot", name = "Waist" },
        { key = "LEGS", slot = "LegsSlot", name = "Legs" },
        { key = "FEET", slot = "FeetSlot", name = "Feet" },
        { key = "FINGER", slot = "Finger0Slot", name = "Finger" },
        { key = "TRINKET", slot = "Trinket0Slot", name = "Trinket" },
    },
    bottom = {
        { key = "MAINHAND", slot = "MainHandSlot", name = "Main Hand" },
        { key = "OFFHAND", slot = "SecondaryHandSlot", name = "Off Hand" },
        { key = "RANGED", slot = "RangedSlot", name = "Ranged" },
    },
}
local SLOT_NAME = {}
for _, group in pairs(SLOT_DEFS) do for _, d in ipairs(group) do SLOT_NAME[d.key] = d.name end end

local EQUIPLOC_SLOT = {
    INVTYPE_HEAD = "HEAD", INVTYPE_NECK = "NECK", INVTYPE_SHOULDER = "SHOULDER", INVTYPE_CLOAK = "BACK",
    INVTYPE_CHEST = "CHEST", INVTYPE_ROBE = "CHEST", INVTYPE_WRIST = "WRIST", INVTYPE_HAND = "HANDS",
    INVTYPE_WAIST = "WAIST", INVTYPE_LEGS = "LEGS", INVTYPE_FEET = "FEET", INVTYPE_FINGER = "FINGER",
    INVTYPE_TRINKET = "TRINKET", INVTYPE_WEAPON = "MAINHAND", INVTYPE_2HWEAPON = "MAINHAND",
    INVTYPE_WEAPONMAINHAND = "MAINHAND", INVTYPE_WEAPONOFFHAND = "OFFHAND", INVTYPE_SHIELD = "OFFHAND",
    INVTYPE_HOLDABLE = "OFFHAND", INVTYPE_RANGED = "RANGED", INVTYPE_RANGEDRIGHT = "RANGED",
    INVTYPE_THROWN = "RANGED", INVTYPE_RELIC = "RANGED",
}

local MAX_PRICES = { 1000, 5000, 10000, 20000, 50000, 100000, 250000, 1000000, 0 }

-------------------------------------------------------------------------------
--  Data
-------------------------------------------------------------------------------
local function NF() return _G.NaowhForever end

local function PriceList()
    local nf = NF()
    if not (nf and type(nf.AuctionPriceList) == "function") then return nil, nil, "noNaowh" end
    local ok, list, at = pcall(nf.AuctionPriceList)
    if not ok or type(list) ~= "table" then return nil, nil, "noPrices" end
    return list, at
end

local function PriceOf(v)
    if type(v) == "number" then return v end
    if type(v) == "table" then return tonumber(v.price or v[1]) end
    return tonumber(v)
end

local function Listed(id)
    local nf = NF()
    if nf and type(nf.AuctionListed) == "function" then
        local ok, n = pcall(nf.AuctionListed, id)
        if ok then return n end
    end
end

-- The profile the list is scored with: the chosen one if it is active here,
-- else the active profile with the highest priority.
function AH.ProfileId()
    local s = ns.Settings()
    local want = s and s.ahProfile
    if want and ns.IsActiveHere(want) then return want end
    return ns.ActiveProfiles()[1]
end

-- A Weapon Skill profile (Intellect + fast weapons, for leveling weapon skills).
local function IsWeaponSkill(pid)
    local p = pid and ns.GetProfile(pid)
    if not p then return false end
    local ex = p.example and p.example.name
    return (ex and ns.OFF_EXAMPLES and ns.OFF_EXAMPLES[ex]) and true
        or ((p.name or ""):find("Weapon Skill") ~= nil)
end
AH.IsWeaponSkill = IsWeaponSkill
-- Weapon slots of a Weapon Skill profile: every weapon type is offered, not
-- only the ones better than what you wield (you level one type at a time).
local WEAPON_LOC = {
    INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true, INVTYPE_WEAPONOFFHAND = true,
    INVTYPE_2HWEAPON = true, INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true,
}

-- Tracked by event: Naowh / other AH skins may hide or replace AuctionHouseFrame.
local ahIsOpen = false
local function AHOpen()
    return ahIsOpen or (_G.AuctionHouseFrame and _G.AuctionHouseFrame:IsShown()) or false
end

-------------------------------------------------------------------------------
--  Engine: build the candidate list, then score a slice of it every frame.
-------------------------------------------------------------------------------
local state = {
    running = false, dirty = true,
    queue = {}, qi = 1, retry = {}, round = 0,
    offers = {},       -- slotKey -> { offer, ... }
    later = {},        -- entries you can wear in the next levels
    next = {},         -- slotKey -> level -> best items from that level on
    nextReady = false,
    why = {},          -- reason -> count, for the status line tooltip
    seen = 0, priced = 0, at = nil, err = nil, pid = nil,
}
local engine = CreateFrame("Frame")
engine:Hide()
local Render   -- forward

-- The max. price limits the AH price, or (ahLimitEff) the effective cost =
-- AH price minus vendor value. In that mode the price list can't be cut
-- before the vendor value is known: the limit is applied per offer instead.
local function PriceLimit()
    local s = ns.Settings()
    return s.ahMaxPrice or 0, s.ahLimitEff and true or false
end
local function PreFilterOK(price)
    local max, eff = PriceLimit()
    return eff or max <= 0 or price <= max
end

local function Quality(q)
    local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    if c and c.hex then return c.hex end
    if c and c.color and c.color.GenerateHexColorMarkup then return c.color:GenerateHexColorMarkup() end
    return "|cffffffff"
end

-- One offer from an item string and what is known about it.
-- Returns "pending" (data still loading), nil (not an upgrade) or the offer.
local function Judge(pid, itemString, meta)
    local info = ns.Parse(itemString)
    if info == nil then return "pending", "parse" end
    if not info then return nil, "notGear" end
    if not ns.CanWear(info) then
        return nil, info.unusable and "unusable" or info.needsTraining and "training" or "armorType"
    end
    if info.randomEnchant and not meta.live then return "random", info end
    if info.unique and ns.IsEquipped(itemString) then return nil, "unique" end
    local score = ns.Score(pid, itemString)
    if score == nil then return "pending", "score" end
    if not score then return nil, "excluded" end
    local base, empty = ns.Baseline(pid, info)
    if base == nil then return "pending", "equipped" end
    if base == false then return nil, "slotRule" end
    if WEAPON_LOC[info.equipLoc] and IsWeaponSkill(pid) then base = 0 end
    local gain = score - base
    if gain <= 0.0001 and not (empty and score > 0) then return nil, "notBetter" end
    if gain <= 0 then gain = score end
    local eff = math.max(0, meta.price - (meta.sell or 0))
    local max, byEff = PriceLimit()
    if byEff and max > 0 and eff > max then return nil, "overEffective" end
    return {
        id = meta.id, itemString = itemString, name = meta.name, quality = meta.quality, tex = meta.tex,
        price = meta.price, sell = meta.sell or 0, eff = eff, gain = gain, score = score,
        value = gain / math.max(eff, 100) * 10000,   -- score per gold (at least 1 silver counted)
        live = meta.live, slot = EQUIPLOC_SLOT[info.equipLoc], equipLoc = info.equipLoc,
        typeFlag = info.typeFlag, info = info,
    }
end

local function AddOffer(o)
    if not o.slot then return end
    local list = state.offers[o.slot]
    if not list then list = {}; state.offers[o.slot] = list end
    -- one entry per item string (keeps the cheaper price)
    for i, old in ipairs(list) do
        if old.itemString == o.itemString then
            if o.price < old.price then list[i] = o end
            return
        end
    end
    list[#list + 1] = o
end

local function Why(reason)
    if type(reason) ~= "string" then reason = "other" end
    state.why[reason] = (state.why[reason] or 0) + 1
end

local function Evaluate(entry)
    local id = entry.id
    local name, _, quality, _, minLevel, _, _, _, _, tex, sell = C_Item.GetItemInfo(id)
    if not name then
        if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
        return "pending"
    end
    if minLevel and minLevel > state.level then
        if minLevel <= state.level + SPAN then
            entry.minLevel, entry.name, entry.sell = minLevel, name, sell or 0
            state.later[#state.later + 1] = entry
        end
        Why("level")
        return nil
    end
    if ns.NO_UPGRADE and ns.NO_UPGRADE[id] then return nil end   -- profession tools
    if entry.live and entry.itemString then
        -- the variant's own name: "Wicked Chain Waistband of the Monkey"
        local vname = C_Item.GetItemInfo(entry.itemString)
        if vname then name = vname end
    end
    local meta = { id = id, name = name, quality = quality, tex = tex, sell = sell, price = entry.price, live = entry.live }
    local res, info = Judge(state.pid, entry.itemString or ("item:" .. id), meta)
    if res == "random" then Why("randomBase") return nil end
    if res == "pending" then return "pending" end
    if res and entry.live and res.name == C_Item.GetItemInfo(id) then
        -- the variant's name is only in its tooltip
        local data = C_TooltipInfo.GetHyperlink(entry.itemString)
        local first = data and data.lines and data.lines[1] and data.lines[1].leftText
        if first and first ~= "" then res.name = first end
    end
    if res then AddOffer(res) Why("upgrade") else Why(info) end
    return nil
end

function AH.WhyText()
    local order = { "upgrade", "notBetter", "level", "armorType", "training", "unusable", "notGear",
        "excluded", "overEffective", "unique", "slotRule", "randomBase", "stillLoading", "error", "other" }
    local out, done = {}, {}
    for _, k in ipairs(order) do
        if state.why and state.why[k] then out[#out + 1] = k .. " " .. state.why[k]; done[k] = true end
    end
    for k, v in pairs(state.why or {}) do
        if not done[k] then out[#out + 1] = k .. " " .. v end
    end
    return table.concat(out, ", ")
end

-------------------------------------------------------------------------------
--  How long an item stays the best: the items of the next levels
-------------------------------------------------------------------------------
-- What an item is worth at a level, comparable within its slot: a two-hander
-- also gives up the off hand.
local function WorthAt(info, level)
    local v = ns.ScoreAt(state.pid, info, level)
    if v and info.equipLoc == "INVTYPE_2HWEAPON" then v = v - (state.offHand or 0) end
    return v
end

local KEEP = 3   -- items remembered per slot and level (rings and trinkets need two)
local function EvaluateLater(entry)
    if ns.NO_UPGRADE and ns.NO_UPGRADE[entry.id] then return nil end
    local itemString = entry.itemString or ("item:" .. entry.id)
    local info = ns.Parse(itemString)
    if info == nil then return "pending" end
    if not info or (info.randomEnchant and not entry.live) or not ns.CanWear(info) then return nil end
    local slot = EQUIPLOC_SLOT[info.equipLoc]
    local max, byEff = PriceLimit()
    if not slot or (byEff and max > 0 and math.max(0, entry.price - entry.sell) > max) then return nil end
    local v = WorthAt(info, entry.minLevel)
    if not v or v <= 0 then return nil end
    local levels = state.next[slot]
    if not levels then levels = {}; state.next[slot] = levels end
    local list = levels[entry.minLevel]
    if not list then list = {}; levels[entry.minLevel] = list end
    -- one per item (its best variant), best first
    for i = #list, 1, -1 do
        if list[i].id == entry.id then
            if list[i].worth >= v then return nil end
            table.remove(list, i)
        end
    end
    list[#list + 1] = { id = entry.id, itemString = itemString, name = entry.name, price = entry.price,
        level = entry.minLevel, worth = v }
    table.sort(list, function(a, b) return a.worth > b.worth end)
    list[KEEP + 1] = nil
    return nil
end

-- levels you keep the offer, whether nothing better was found at all, and
-- what replaces it
local TWO = { FINGER = 2, TRINKET = 2 }
local function Lasts(o)
    local top = math.min(ns.MAX_LEVEL, state.level + SPAN)
    local need, seen, found = TWO[o.slot] or 1, {}, 0
    local levels = state.next[o.slot] or {}
    for level = state.level + 1, top do
        if levels[level] then
            local mine = WorthAt(o.info, level) or 0
            for _, n in ipairs(levels[level]) do
                if not seen[n.id] and n.worth > mine + math.abs(mine) * BETTER + 0.01 then
                    seen[n.id] = true
                    found = found + 1
                    if found >= need then return level - state.level, false, n end
                end
            end
        end
    end
    return top - state.level, true
end

local picks   -- cached result of Picks(), dropped whenever offers or ranking change
local function FinishLater()
    state.phase2 = false
    engine:Hide()
    for _, list in pairs(state.offers) do
        for _, o in ipairs(list) do o.lasts, o.open, o.nextItem = Lasts(o) end
    end
    state.nextReady = true
    picks = nil
    if Render then Render() end
end

local function Finish()
    if state.retry and #state.retry > 0 and not state.phase2 then
        state.why.stillLoading = (state.why.stillLoading or 0) + #state.retry
    end
    state.retry = {}
    if state.phase2 then FinishLater() return end
    state.running = false
    engine:Hide()
    picks = nil
    if not next(state.offers) and (state.seen or 0) > 0 and not state.whyPrinted then
        state.whyPrinted = true   -- once per session: why nothing came out
        ns.Print("AH Upgrades found nothing. Reasons: " .. AH.WhyText())
    end
    -- the list is there; the next levels are worked out behind it
    if state.level < ns.MAX_LEVEL and next(state.offers) then
        local oh = ns.EquippedString(17)
        state.offHand = oh and ns.Score(state.pid, oh) or 0
        state.phase2, state.queue, state.qi, state.round = true, state.later, 1, 0
        state.lastRetry, state.stall = nil, 0
        engine:Show()
    end
    state.later = {}
    if Render then Render() end
end

engine:SetScript("OnUpdate", function(self)
    if InCombatLockdown() then return end
    if not state.running and not state.phase2 then self:Hide() return end
    if state.waitUntil and GetTime() < state.waitUntil then return end
    state.waitUntil = nil
    local start = debugprofilestop()
    local q = state.queue
    while state.qi <= #q do
        local entry = q[state.qi]
        state.qi = state.qi + 1
        local ok, res = pcall(state.phase2 and EvaluateLater or Evaluate, entry)
        if not ok then Why("error") end
        if not ok and not state.reported then
            state.reported = true   -- report the first error of a run, keep going
            geterrorhandler()(res)
        end
        if ok and res == "pending" then state.retry[#state.retry + 1] = entry end
        if debugprofilestop() - start > BUDGET_MS then
            if Render and (state.qi % 200) < 20 then Render(true) end
            return
        end
    end
    -- the queue is done: ask again for what was still loading
    -- The server hands out item data slowly (thousands of items on the first
    -- run), so keep going as long as each round still loads something.
    if #state.retry > 0 and state.round < (state.phase2 and LATER_ROUNDS or RETRY_ROUNDS) then
        if state.lastRetry and #state.retry >= state.lastRetry then
            state.stall = (state.stall or 0) + 1
        else
            state.stall = 0
        end
        state.lastRetry = #state.retry
        if state.stall < STALL_ROUNDS then
            state.round = state.round + 1
            for _, e in ipairs(state.retry) do
                if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(e.id) end
            end
            state.queue, state.qi, state.retry = state.retry, 1, {}
            state.waitUntil = GetTime() + 1.5
            if Render then Render(true) end
            return
        end
    end
    Finish()
end)

-- /dsw explain <item link or ID>: every step of the AH check for one item.
function AH.Explain(arg)
    local id = tonumber(arg) or tonumber((arg or ""):match("item:(%d+)"))
    if not id then ns.Print("Usage: /dsw explain <shift-click an item or type its ID>") return end
    local P = function(...) ns.Print(table.concat({ ... }, " ")) end
    local list, at, err = PriceList()
    if not list then P("Naowh price list:", tostring(err)) return end
    local raw = list[id] or list[tostring(id)]
    P("Item", id, "· in Naowh list:", raw ~= nil and "yes" or "NO", "· price:", tostring(PriceOf(raw)),
        "· raw type:", type(raw))
    if type(raw) == "table" then
        local keys = {}
        for k, v in pairs(raw) do keys[#keys + 1] = tostring(k) .. "=" .. tostring(v) end
        P("  raw:", table.concat(keys, ", "))
    end
    local max = ns.Settings().ahMaxPrice or 0
    P("Max. price:", max, "· profile:", tostring(AH.ProfileId()))
    local name, _, quality, _, minLevel = C_Item.GetItemInfo(id)
    local _, _, _, loc = C_Item.GetItemInfoInstant(id)
    P("Name:", tostring(name), "· quality:", tostring(quality), "· req. level:", tostring(minLevel),
        "· equipLoc:", tostring(loc), "· slot:", tostring(loc and EQUIPLOC_SLOT[loc]))
    local itemString = "item:" .. id
    local info = ns.Parse(itemString)
    if not info then P("Parse:", tostring(info)) return end
    local st = {}
    for k, v in pairs(info.stats) do st[#st + 1] = k .. "=" .. v end
    P("Stats:", table.concat(st, ", "), "· random:", tostring(info.randomEnchant), "· maybeRandom:",
        tostring(info.maybeRandom), "· unusable:", tostring(info.unusable), "· training:", tostring(info.needsTraining))
    P("CanWear:", tostring(ns.CanWear(info)))
    local pid = AH.ProfileId()
    if not pid then return end
    local score = ns.Score(pid, itemString)
    local base, empty = ns.Baseline(pid, info)
    P("Score:", tostring(score), "· equipped:", tostring(base), "· empty slot:", tostring(empty))
    local found = false
    for _, l in pairs(state.offers) do for _, o in ipairs(l) do if o.id == id then found = true end end end
    P("In current offers:", found and "yes" or "no", "· matching offers:", tostring(state.seen))
end

function AH.Start()
    state.dirty = false
    state.offers, state.retry, state.why = {}, {}, {}
    state.later, state.next, state.nextReady, state.phase2 = {}, {}, false, false
    state.level = UnitLevel("player") or 1
    picks = nil
    state.queue, state.qi, state.round = {}, 1, 0
    state.lastRetry, state.stall = nil, 0
    state.err, state.reported = nil, nil
    state.pid = AH.ProfileId()
    if not state.pid then
        state.err = "noProfile"
        state.running = false
        if Render then Render() end
        return
    end
    local list, at, err = PriceList()
    state.at = at
    if not list then
        state.err = err
        state.running = false
        if Render then Render() end
        return
    end
    local max = ns.Settings().ahMaxPrice or 0
    -- Only what is on the Auction House now. Naowh's list fills the gaps of
    -- your own scan with the release's prices (other houses' middle, or a
    -- day old): an item missing from your newest scan was not listed then.
    -- So an item counts when its price is as new as the newest data and its
    -- listing count isn't zero.
    local nf = NF()
    local newest = nf and type(nf.AuctionScanTime) == "function" and select(2, pcall(nf.AuctionScanTime)) or nil
    if type(newest) ~= "number" then newest = nil end
    local function OnAH(id)
        if Listed(id) == 0 then return false end
        if newest and nf and type(nf.AuctionPrice) == "function" then
            local ok, _, pAt = pcall(nf.AuctionPrice, id)
            if ok and type(pAt) == "number" and pAt < newest - 60 then return false end
        end
        return true
    end
    local n, priced, stale = 0, 0, 0
    -- variants of random-suffix items from the last scan
    local variants, variantsAt = ns.AHSuffix.Data()
    variants = variants or {}
    state.suffixAt, state.suffixes = variantsAt, 0
    for id, t in pairs(variants) do
        for suffix, price in pairs(t) do
            if PreFilterOK(price) then
                n = n + 1
                state.suffixes = state.suffixes + 1
                state.queue[n] = { id = id, price = price, itemString = ns.AHSuffix.ItemString(id, suffix),
                    live = suffix ~= "-" }
            end
        end
    end
    for id, v in pairs(list) do
        priced = priced + 1
        local price = PriceOf(v)
        id = tonumber(id)
        if id and price and price > 0 and not variants[id] and PreFilterOK(price) then
            local _, _, _, loc = C_Item.GetItemInfoInstant(id)
            if loc and EQUIPLOC_SLOT[loc] then
                if OnAH(id) then
                    n = n + 1
                    state.queue[n] = { id = id, price = price }
                else
                    stale = stale + 1
                end
            end
        end
    end
    state.seen, state.priced, state.stale = n, priced, stale
    state.total0, state.scanned = n, true
    state.running = true
    engine:Show()
    if Render then Render() end
end

-- Something changed (gear, level, prices, profile, max. price): the list is
-- out of date. Nothing is scanned by itself - the big button in the middle
-- of the page starts a new scan.
function AH.MarkDirty()
    state.dirty = true
    if AH.frame and AH.frame:IsVisible() and Render then Render(true) end
end

-------------------------------------------------------------------------------
--  Searching at the Auction House
-------------------------------------------------------------------------------
function AH.Search(name)
    if not AHOpen() then return false end
    local f = _G.AuctionHouseFrame
    W.Safe(function()
        if f.SetDisplayMode and _G.AuctionHouseFrameDisplayMode then
            f:SetDisplayMode(_G.AuctionHouseFrameDisplayMode.Buy)
        end
        local bar = f.SearchBar
        if bar and bar.SearchBox then
            bar.SearchBox:SetText(name)
            if bar.StartSearch then bar:StartSearch() end
        end
    end)
    return true
end

-------------------------------------------------------------------------------
--  Window
-------------------------------------------------------------------------------
local frame, selected = nil, nil
local slotButtons = {}
local rankRows, offerRows = {}, {}
local shopIndex = 0

-- "Rank by"
local RANKS = {
    { key = "gain", text = "Score", tip = "Biggest score increase, whatever it costs (within the max. price)." },
    { key = "value", text = "Value", tip = "Most score per gold. The vendor value is taken off the price." },
    { key = "long", text = "Long-term", tip = "Score x the levels you keep the item, per gold: an expensive item "
        .. "pays off when you wear it for 10 levels." },
}
local RANK_BY = { gain = RANKS[1], value = RANKS[2], long = RANKS[3] }
local function RankKey()
    local k = ns.Settings().ahSort
    return RANK_BY[k] and k or "gain"
end
local function Metric(o, key)
    if key == "gain" then return o.gain end
    if key == "long" and o.lasts then return o.value * o.lasts end
    return o.value
end
local function Better(a, b, key)
    local x, y = Metric(a, key), Metric(b, key)
    if x ~= y then return x > y end
    if a.gain ~= b.gain then return a.gain > b.gain end
    return a.price < b.price
end

-- Budget: one item per slot, most score in total for at most this much gold at
-- the Auction House (Long-term: score x levels). A two-hander leaves the off
-- hand empty, so both ways are tried.
local STEPS = 500
local function BudgetPicks(budget, long)
    local unit = budget / STEPS
    local function Solve(twoHand)
        local slots = {}
        for key, list in pairs(state.offers) do
            local opts = {}
            for _, o in ipairs(list) do
                local is2H = o.equipLoc == "INVTYPE_2HWEAPON"
                if o.price <= budget and not (key == "MAINHAND" and is2H ~= twoHand) and not (key == "OFFHAND" and twoHand) then
                    opts[#opts + 1] = { o = o, cost = math.ceil(o.price / unit), worth = o.gain * (long and o.lasts or 1) }
                end
            end
            -- only offers that are better than every cheaper one matter
            table.sort(opts, function(a, b)
                if a.cost ~= b.cost then return a.cost < b.cost end
                return a.worth > b.worth
            end)
            local kept, top = {}, 0
            for _, x in ipairs(opts) do
                if x.worth > top then kept[#kept + 1] = x; top = x.worth end
            end
            if #kept > 0 then slots[#slots + 1] = { key = key, opts = kept } end
        end
        local best = {}
        for b = 0, STEPS do best[b] = 0 end
        for _, s in ipairs(slots) do
            s.take = {}
            for b = STEPS, 0, -1 do   -- downwards: best[] still is the round before
                local top, pick = best[b], nil
                for _, x in ipairs(s.opts) do
                    if x.cost > b then break end
                    local v = best[b - x.cost] + x.worth
                    if v > top then top, pick = v, x end
                end
                best[b], s.take[b] = top, pick
            end
        end
        local out, b = {}, STEPS
        for i = #slots, 1, -1 do
            local x = slots[i].take[b]
            if x then out[slots[i].key] = x.o; b = b - x.cost end
        end
        return out, best[STEPS]
    end
    local a, worthA = Solve(false)
    local c, worthC = Solve(true)
    if worthC > worthA then return c end
    return a
end

local function Budget() return ns.Settings().ahBudget or 0 end

-- slotKey -> the offer that slot shows
local function Picks()
    if picks and not state.running then return picks end
    local key = RankKey()
    local out
    if Budget() > 0 and not state.running then
        out = BudgetPicks(Budget(), key == "long" and state.nextReady)
    else
        out = {}
        for slot, list in pairs(state.offers) do
            local best
            for _, o in ipairs(list) do if not best or Better(o, best, key) then best = o end end
            out[slot] = best
        end
        -- a two-hander or something in the off hand, not both: the one that
        -- adds more score (Weapon Skill profiles only list weapon types)
        local two, oh = out.MAINHAND, out.OFFHAND
        if two and oh and two.equipLoc == "INVTYPE_2HWEAPON" and not IsWeaponSkill(state.pid) then
            local one
            for _, o in ipairs(state.offers.MAINHAND) do
                if o.equipLoc ~= "INVTYPE_2HWEAPON" and (not one or Better(o, one, key)) then one = o end
            end
            if (one and one.gain or 0) + oh.gain > two.gain then out.MAINHAND = one else out.OFFHAND = nil end
        end
    end
    picks = out
    return out
end
local function BestOf(key) return Picks()[key] end
-- Why a slot with offers shows none: short, long.
local function WhyEmpty(key)
    local mh = BestOf("MAINHAND")
    if key == "OFFHAND" and mh and mh.equipLoc == "INVTYPE_2HWEAPON" then
        return "two-hander", "The two-hander for your main hand adds more score. Click to see the offers for this slot."
    elseif Budget() > 0 then
        return "not in budget", "Not part of the best combination for your budget. Click to see the offers for this slot."
    end
    return "off hand first", "An off hand item adds more score than the best two-hander. Click to see the offers for this slot."
end

-- The picks, best first.
local function Ranked()
    local out, key = {}, RankKey()
    for _, o in pairs(Picks()) do out[#out + 1] = o end
    table.sort(out, function(a, b) return Better(a, b, key) end)
    return out
end

-- Colour, short and long text of how long an offer lasts; nil while unknown.
local function LastsText(o)
    if not o.lasts then return nil end
    local till = state.level + o.lasts
    local c = (o.open or o.lasts >= KEEPER) and { 0.25, 0.82, 0.5 } or o.lasts <= SOON and { 1, 0.38, 0.31 } or { 0.94, 0.63, 0.19 }
    local hex = ("|cff%02x%02x%02x"):format(c[1] * 255, c[2] * 255, c[3] * 255)
    return c, hex .. (o.open and (till .. "+") or till) .. "|r", hex
end
local function AddLastsTip(o)
    local c, short = LastsText(o)
    if not c then return end
    GameTooltip:AddDoubleLine("Lasts until level", short, 1, 1, 1)
    if o.open then
        GameTooltip:AddLine(("Nothing better for the next %d levels within your price limit."):format(o.lasts), 0.7, 0.7, 0.7, true)
    elseif o.nextItem then
        GameTooltip:AddLine(("Then: %s for %s"):format(o.nextItem.name or "?", W.Money(o.nextItem.price)), 0.7, 0.7, 0.7, true)
    end
    if not o.open and o.lasts <= SOON then GameTooltip:AddLine("Better soon: you may want to wait.", c[1], c[2], c[3])
    elseif o.lasts >= KEEPER then GameTooltip:AddLine("Keeper", c[1], c[2], c[3]) end
    GameTooltip:AddLine("Only items on the Auction House are compared, no drops or quest rewards.", 0.5, 0.5, 0.5, true)
end

-- Thin bar: levels of the look-ahead filled, coloured by how long it lasts.
local function LevelBar(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetHeight(3)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    f.bg:SetColorTexture(1, 1, 1, 0.14)
    f.fill = f:CreateTexture(nil, "ARTWORK")
    f.fill:SetTexture(W.FLAT)
    f.fill:SetPoint("TOPLEFT")
    f.fill:SetPoint("BOTTOMLEFT")
    function f:Set(o, width)
        local c = o and LastsText(o)
        self:SetShown(c ~= nil)
        if not c then return end
        self:SetWidth(width)
        local span = math.max(1, math.min(ns.MAX_LEVEL, state.level + SPAN) - state.level)
        self.fill:SetWidth(math.max(1, width * o.lasts / span))
        self.fill:SetVertexColor(c[1], c[2], c[3], 0.9)
    end
    f:Hide()
    return f
end

local function Tier(key, ranked)
    local best = BestOf(key)
    if not best then return nil end
    local hot = math.max(1, math.ceil(#ranked / 3))
    for i = 1, math.min(hot, #ranked) do
        if ranked[i] == best then return "hot" end
    end
    return "mid"
end

local function GainText(g) return ("+%s"):format(ns.FormatNumber(math.floor(g * 10 + 0.5) / 10)) end

local function SlotButton(parent, def, textLeft)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(SLOT_W, SLOT_H)
    b.def = def
    -- heatmap: the whole slot tinted by how much its best upgrade is worth,
    -- fading towards the text side
    b.heat = b:CreateTexture(nil, "BACKGROUND")
    b.heat:SetAllPoints()
    b.heat:SetTexture(W.FLAT)
    b.heat:Hide()
    b.heatLeft = not textLeft
    b.icon = CreateFrame("Frame", nil, b, "BackdropTemplate")
    b.icon:SetSize(ICON + 4, ICON + 4)
    b.tex = b.icon:CreateTexture(nil, "ARTWORK")
    b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)   -- zoomed in like EllesmereUI
    b.tex:SetPoint("TOPLEFT", 2, -2)
    b.tex:SetPoint("BOTTOMRIGHT", -2, 2)
    b.name = W.Text(b, 12)
    b.line = W.Text(b, 11, C.dim)
    if textLeft then
        b.icon:SetPoint("RIGHT")
        b.name:SetPoint("TOPRIGHT", b.icon, "TOPLEFT", -6, -4)
        b.line:SetPoint("TOPRIGHT", b.name, "BOTTOMRIGHT", 0, -3)
        b.name:SetJustifyH("RIGHT"); b.line:SetJustifyH("RIGHT")
    else
        b.icon:SetPoint("LEFT")
        b.name:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 6, -4)
        b.line:SetPoint("TOPLEFT", b.name, "BOTTOMLEFT", 0, -3)
    end
    b.name:SetText(def.name)
    b.level = LevelBar(b)
    if textLeft then b.level:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMLEFT", -6, 0)
    else b.level:SetPoint("BOTTOMLEFT", b.icon, "BOTTOMRIGHT", 6, 0) end
    -- rank of this slot among all upgrades (1 = best value), square badge
    b.rank = CreateFrame("Frame", nil, b.icon, "BackdropTemplate")
    b.rank:SetSize(16, 16)
    b.rank:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMRIGHT", 3, -3)
    b.rank:SetFrameLevel(b.icon:GetFrameLevel() + 2)
    b.rank.text = W.Text(b.rank, 10)
    b.rank.text:SetPoint("CENTER", 0, 0)
    b.rank:Hide()
    b:SetScript("OnClick", function(self)
        selected = def.key
        Render()
    end)
    b:SetScript("OnEnter", function(self)
        local o = BestOf(def.key)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if o then
            GameTooltip:SetHyperlink(o.itemString)
            GameTooltip:AddLine(" ")
            GameTooltip:AddDoubleLine("Score", GainText(o.gain), 1, 1, 1, 0.25, 1, 0.4)
            GameTooltip:AddDoubleLine("AH price", W.Money(o.price), 1, 1, 1, 1, 1, 1)
            GameTooltip:AddDoubleLine("Effective (minus vendor)", W.Money(o.eff), 1, 1, 1, 1, 1, 1)
            AddLastsTip(o)
            if self.rank:IsShown() then
                GameTooltip:AddLine(("Rank %s of all slots by %s: the stronger the tint, the better.")
                    :format(self.rank.text:GetText() or "?", RANK_BY[RankKey()].text), 0.7, 0.7, 0.7, true)
            end
        else
            GameTooltip:SetText(def.name, 1, 1, 1)
            GameTooltip:AddLine(state.offers[def.key] and select(2, WhyEmpty(def.key)) or "No upgrade within your price limit.", 0.7, 0.7, 0.7, true)
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    slotButtons[#slotButtons + 1] = b
    return b
end

local function PaintSlot(b, ranked)
    local def = b.def
    local id, empty = GetInventorySlotInfo(def.slot)
    local tex = id and GetInventoryItemTexture("player", id)
    local tier = Tier(def.key, ranked)
    local o = BestOf(def.key)
    -- "Upgrades": the item to buy instead of the one you wear
    if o and o.tex and ns.Settings().ahModelNew ~= false then tex = o.tex end
    b.tex:SetTexture(tex or empty)
    b.tex:SetDesaturated(not tex)
    local border = C.line
    if tier == "hot" then border = { 0.12, 0.62, 0.46, 1 }
    elseif tier == "mid" then border = { 0.94, 0.62, 0.15, 1 } end
    if selected == def.key then
        local r, g, bl = ns.Accent()
        W.Backdrop(b.icon, { r * 0.35, g * 0.35, bl * 0.35, 1 }, tier and border or { r, g, bl, 1 })
    else
        W.Backdrop(b.icon, C.panel, border)
    end
    -- heat: share of the best value among all slots (0..1)
    local key = RankKey()
    local rank, top = nil, ranked[1] and Metric(ranked[1], key) or 0
    if o then for i, x in ipairs(ranked) do if x == o then rank = i; break end end end
    if o and top > 0 then
        local t = math.max(0, math.min(1, Metric(o, key) / top))
        local c = tier == "hot" and { 0.12, 0.62, 0.46 } or { 0.94, 0.62, 0.15 }
        local a = 0.06 + 0.22 * t
        if b.heatLeft then
            if not pcall(b.heat.SetGradient, b.heat, "HORIZONTAL", CreateColor(c[1], c[2], c[3], a), CreateColor(c[1], c[2], c[3], 0)) then b.heat:SetVertexColor(c[1], c[2], c[3], a) end
        else
            if not pcall(b.heat.SetGradient, b.heat, "HORIZONTAL", CreateColor(c[1], c[2], c[3], 0), CreateColor(c[1], c[2], c[3], a)) then b.heat:SetVertexColor(c[1], c[2], c[3], a) end
        end
        b.heat:Show()
        W.Backdrop(b.rank, { 0.05, 0.05, 0.06, 0.95 }, { c[1], c[2], c[3], 1 })
        b.rank.text:SetText(rank or "")
        b.rank.text:SetTextColor(1, 1, 1)
        b.rank:SetShown(rank ~= nil)
    else
        b.heat:Hide()
        b.rank:Hide()
    end
    if o then
        local col = tier == "hot" and "|cff40d080" or "|cfff0a030"
        b.line:SetText(col .. GainText(o.gain) .. "|r · " .. (o.eff == 0 and "|cff40d080free|r" or W.Money(o.eff)))
        b.level:Set(o, 100)
    else
        b.level:Set(nil)
        b.line:SetText("|cff6b6b70" .. (state.offers[def.key] and (WhyEmpty(def.key)) or "none") .. "|r")
    end
end

local RANK_ROWS, RANK_H = 7, 25
local function RankRow(parent, i)
    local r = rankRows[i]
    if r then return r end
    r = CreateFrame("Button", nil, parent)
    r:SetHeight(RANK_H - 1)
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.05)
    r.n = W.Text(r, 11, C.muted); r.n:SetPoint("TOPLEFT", 2, -1); r.n:SetWidth(12)
    r.val = W.Text(r, 11, C.text, "RIGHT"); r.val:SetPoint("TOPRIGHT", -2, -1); r.val:SetWidth(92)
    r.item = W.Text(r, 11); r.item:SetPoint("TOPLEFT", 16, -1); r.item:SetPoint("RIGHT", r.val, "LEFT", -4, 0)
    r.slot = W.Text(r, 9, C.dim); r.slot:SetPoint("BOTTOMLEFT", 16, 1); r.slot:SetWidth(52)
    r.till = W.Text(r, 9, C.dim, "RIGHT"); r.till:SetPoint("BOTTOMRIGHT", -2, 1)
    r.level = LevelBar(r)
    r.level:SetPoint("BOTTOMLEFT", 70, 4)
    r:SetScript("OnClick", function(self)
        if self.offer then selected = self.offer.slot; Render() end
    end)
    r:SetScript("OnEnter", function(self)
        if not self.offer then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink(self.offer.itemString)
        GameTooltip:AddLine(" ")
        AddLastsTip(self.offer)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    rankRows[i] = r
    return r
end

local COLS = {
    { key = "name",  title = "Item",      x = 22,  w = 196, justify = "LEFT" },
    { key = "price", title = "AH",        x = 222, w = 70 },
    { key = "lasts", title = "Lasts until", x = 296, w = 64 },
    { key = "eff",   title = "Effective",  x = 364, w = 70 },
    { key = "gain",  title = "Score",     x = 438, w = 50 },
    { key = "value", title = "per gold",  x = 492, w = 64 },
}

-- The two marks in the list of a slot. MARKS_AT = right edge of the name column.
local MARK_W, MARKS_AT = 42, 218
local MARKS = {
    { key = "score", text = "SCORE", r = 0.25, g = 0.82, b = 0.5, tip = "Biggest score increase for this slot" },
    { key = "value", text = "VALUE", r = 1, g = 0.82, b = 0, tip = "Best value for this slot: most score per gold" },
}
local function PaintMarks(r, marks)
    r.marks = marks
    local x = MARKS_AT
    for i = #MARKS, 1, -1 do
        local t = r.tags[MARKS[i].key]
        local on = marks and marks[MARKS[i].key] or false
        t:SetShown(on)
        if on then
            t:ClearAllPoints()
            t:SetPoint("RIGHT", r, "LEFT", x, 0)
            x = x - MARK_W - 3
        end
    end
    r.cells.name:SetWidth(x - 22)
end
-- offer -> { score = true, value = true } for the two best of a list
local function BestMarks(list)
    local gain, value
    for _, o in ipairs(list) do
        if not gain or o.gain > gain.gain or (o.gain == gain.gain and o.eff < gain.eff) then gain = o end
        if not value or o.value > value.value then value = o end
    end
    local out = {}
    if gain then out[gain] = { score = true } end
    if value then out[value] = out[value] or {}; out[value].value = true end
    return out
end

local function OfferRow(parent, i)
    local r = offerRows[i]
    if r then return r end
    r = CreateFrame("Button", nil, parent)
    r:SetHeight(18)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.05)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)   -- zoomed in like EllesmereUI
    r.icon:SetSize(16, 16)
    r.icon:SetPoint("LEFT", 2, 0)
    r.cells = {}
    for _, col in ipairs(COLS) do
        local t = W.Text(r, 11, C.text, col.justify or "RIGHT")
        t:SetPoint("LEFT", col.x, 0)
        t:SetWidth(col.w)
        r.cells[col.key] = t
    end
    r.cells.name:SetWordWrap(false)
    -- marks right of the name: biggest score, best value
    r.tags = {}
    for _, m in ipairs(MARKS) do
        local t = CreateFrame("Frame", nil, r, "BackdropTemplate")
        t:SetSize(MARK_W, 14)
        W.Backdrop(t, { m.r * 0.25, m.g * 0.25, m.b * 0.25, 1 }, { m.r, m.g, m.b, 1 })
        t.text = W.Text(t, 9)
        t.text:SetPoint("CENTER", 0, 0)
        t.text:SetText(m.text)
        t.text:SetTextColor(m.r, m.g, m.b)
        t:Hide()
        r.tags[m.key] = t
    end
    r:SetScript("OnClick", function(self)
        local o = self.offer
        if not o then return end
        if IsModifiedClick("CHATLINK") then
            local _, link = C_Item.GetItemInfo(o.itemString)
            if link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
            return
        end
        if not AH.Search(o.name) then
            ns.Print("At the Auction House a click searches for " .. o.name .. ".")
        end
    end)
    r:SetScript("OnEnter", function(self)
        if not self.offer then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink(self.offer.itemString)
        GameTooltip:AddLine(" ")
        if self.offer.sell > 0 then GameTooltip:AddDoubleLine("Vendor buys it for", W.Money(self.offer.sell), 1, 1, 1, 1, 1, 1) end
        AddLastsTip(self.offer)
        for _, m in ipairs(MARKS) do
            if self.marks and self.marks[m.key] then GameTooltip:AddLine(m.tip, m.r, m.g, m.b) end
        end
        GameTooltip:AddLine(AHOpen() and "Click: search at the Auction House" or "Shift-click: link in chat", 0.6, 0.8, 1)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    offerRows[i] = r
    return r
end

-- Weapon Skill profiles: the weapon slots show the best weapon of every
-- weapon type you can wield (you level one type at a time), type in front.
local WEAPON_SLOT = { MAINHAND = true, OFFHAND = true, RANGED = true }
local PER_TYPE = 1
local TYPE_NAME = {
    IsAxe = "Axe", Is2HAxe = "2H Axe", IsMace = "Mace", Is2HMace = "2H Mace", IsSword = "Sword",
    Is2HSword = "2H Sword", IsDagger = "Dagger", IsFist = "Fist", IsPolearm = "Polearm", IsStaff = "Staff",
    IsBow = "Bow", IsGun = "Gun", IsCrossbow = "Crossbow", IsThrown = "Thrown", IsWand = "Wand",
}
local function WeaponSkillProfile()
    return IsWeaponSkill(AH.ProfileId and AH.ProfileId())
end
local function ByWeaponType(list)
    local count, out = {}, {}
    for _, o in ipairs(list) do
        local t = o.typeFlag or "?"
        count[t] = (count[t] or 0) + 1
        if count[t] <= PER_TYPE then out[#out + 1] = o end
    end
    return out
end

local function SortOffers(list)
    local key = RankKey()
    local out = {}
    for i, o in ipairs(list or {}) do out[i] = o end
    table.sort(out, function(a, b) return Better(a, b, key) end)
    return out
end

-------------------------------------------------------------------------------
--  Best random suffixes
--  Which "... of the X" bonuses are worth most for the profile. Estimate: the
--  suffix's stats at relative amounts (a one-stat suffix = 1 per stat, two
--  stats about 0.65 each, Attack Power / Healing / resistances about twice a
--  stat's points, school spell damage about 1.2) scored with the profile's
--  weights at your level. With variants from an Auction House scan those are
--  used instead: per item, what each suffix adds over
--  the bare item, relative to the best suffix of that item, averaged.
-------------------------------------------------------------------------------
local DUAL = 0.65
local SUFFIXES = {
    { "of Strength", "Str", { Strength = 1 } },
    { "of Agility", "Agi", { Agility = 1 } },
    { "of Stamina", "Sta", { Stamina = 1 } },
    { "of Intellect", "Int", { Intellect = 1 } },
    { "of Spirit", "Spi", { Spirit = 1 } },
    { "of the Bear", "Str + Sta", { Strength = DUAL, Stamina = DUAL } },
    { "of the Tiger", "Str + Agi", { Strength = DUAL, Agility = DUAL } },
    { "of the Gorilla", "Str + Int", { Strength = DUAL, Intellect = DUAL } },
    { "of the Boar", "Str + Spi", { Strength = DUAL, Spirit = DUAL } },
    { "of the Monkey", "Agi + Sta", { Agility = DUAL, Stamina = DUAL } },
    { "of the Falcon", "Agi + Int", { Agility = DUAL, Intellect = DUAL } },
    { "of the Wolf", "Agi + Spi", { Agility = DUAL, Spirit = DUAL } },
    { "of the Eagle", "Sta + Int", { Stamina = DUAL, Intellect = DUAL } },
    { "of the Whale", "Sta + Spi", { Stamina = DUAL, Spirit = DUAL } },
    { "of the Owl", "Int + Spi", { Intellect = DUAL, Spirit = DUAL } },
    { "of Power", "Attack Power", { Ap = 2 } },
    { "of Marksmanship", "Ranged AP", { Rap = 2 } },
    { "of Healing", "Healing", { Healing = 2 } },
    { "of Magic", "Spell Damage", { SpellDamage = 1.2 } },
    { "of Defense", "Defense", { DefenseRating = 1 } },
    { "of Fiery Wrath", "Fire Damage", { FireSpellDamage = 1.2 } },
    { "of Frozen Wrath", "Frost Damage", { FrostSpellDamage = 1.2 } },
    { "of Shadow Wrath", "Shadow Damage", { ShadowSpellDamage = 1.2 } },
    { "of Arcane Wrath", "Arcane Damage", { ArcaneSpellDamage = 1.2 } },
    { "of Nature's Wrath", "Nature Damage", { NatureSpellDamage = 1.2 } },
    { "of Holy Wrath", "Holy Damage", { HolySpellDamage = 1.2 } },
    { "of Fire Protection", "Fire Resist", { FireResist = 2 } },
    { "of Frost Protection", "Frost Resist", { FrostResist = 2 } },
    { "of Shadow Protection", "Shadow Resist", { ShadowResist = 2 } },
    { "of Nature Protection", "Nature Resist", { NatureResist = 2 } },
    { "of Arcane Protection", "Arcane Resist", { ArcaneResist = 2 } },
}
local SUFFIX_LABEL = {}
for _, e in ipairs(SUFFIXES) do SUFFIX_LABEL[e[1]] = e[2] end
local SUFFIX_ROWS = 5
local suffixFilter          -- "of the Wolf": the offers list shows only that suffix

local function SuffixEstimate(pid)
    local out = {}
    for _, e in ipairs(SUFFIXES) do
        local v = ns.ScoreStats(pid, e[3])
        if v and v > 0 then out[#out + 1] = { name = e[1], label = e[2], v = v } end
    end
    table.sort(out, function(a, b) return a.v > b.v end)
    return out
end

local function SuffixLive(pid)
    local groups = {}
    for _, list in pairs(state.offers) do
        for _, o in ipairs(list) do
            local suf = o.live and o.name and o.name:match(" (of .+)$")
            if suf then
                local base = ns.Score(pid, "item:" .. o.id)
                if type(base) == "number" then
                    local g = groups[o.id] or {}
                    groups[o.id] = g
                    local b = o.score - base
                    if not g[suf] or b > g[suf] then g[suf] = b end
                end
            end
        end
    end
    local sum, cnt, kinds = {}, {}, 0
    for _, g in pairs(groups) do
        local best = 0
        for _, b in pairs(g) do if b > best then best = b end end
        if best > 0 then
            for suf, b in pairs(g) do
                if b > 0 then
                    if not sum[suf] then kinds = kinds + 1 end
                    sum[suf] = (sum[suf] or 0) + b / best
                    cnt[suf] = (cnt[suf] or 0) + 1
                end
            end
        end
    end
    if kinds < 3 then return nil end
    local out = {}
    for suf, v in pairs(sum) do
        out[#out + 1] = { name = suf, label = SUFFIX_LABEL[suf] or "", v = v / cnt[suf] }
    end
    table.sort(out, function(a, b) return a.v > b.v end)
    return out
end

local function PaintSuffixes()
    local sb = frame and frame.suffix
    if not sb then return end
    local pid = state.pid or AH.ProfileId()
    local list, isLive
    if pid then
        if state.suffixAt then list = SuffixLive(pid); isLive = list ~= nil end
        list = list or SuffixEstimate(pid)
    end
    list = list or {}
    sb.title:SetText("Best random suffixes " .. (isLive and "|cff40d080(from the scan)|r" or "|cff9d9d9d(estimate)|r"))
    local top = list[1] and list[1].v or 1
    for i = 1, SUFFIX_ROWS do
        local r = sb.rows[i]
        local e = list[i]
        r.entry = e
        if e then
            local on = suffixFilter == e.name
            r.name:SetText((on and "|cffffd200" or "|cffffffff") .. e.name .. "|r")
            r.stats:SetText(e.label)
            local pct = math.floor(e.v / top * 100 + 0.5)
            r.pct:SetText(pct .. "%")
            r.fill:SetWidth(math.max(1, r.track:GetWidth() * e.v / top))
            r.sel:SetShown(on)
            r:Show()
        else
            r:Hide()
        end
    end
    sb.empty:SetShown(#list == 0)
end

local function AgeText(at)
    if not at or at <= 0 then return "" end
    local d = math.max(0, time() - at)
    -- coloured badge: green < 1 h, yellow < 24 h, red older
    local rgb, hex
    if d < 3600 then rgb, hex = "64:255:64", "40ff40"
    elseif d < 86400 then rgb, hex = "255:210:0", "ffd200"
    else rgb, hex = "255:80:80", "ff5050" end
    local txt
    if d < 3600 then txt = ("Prices from %d min ago"):format(math.floor(d / 60))
    elseif d < 86400 then txt = ("Prices from %d h ago"):format(math.floor(d / 3600))
    else txt = ("Prices from %d days ago - rescan"):format(math.floor(d / 86400)) end
    return ("|TInterface\\Buttons\\WHITE8X8:8:8:0:0:8:8:0:8:0:8:%s|t |cff%s%s|r"):format(rgb, hex, txt)
end

local ERRORS = {
    noNaowh = "Naowh Forever is not loaded: without its prices there is no list.",
    noPrices = "Naowh has no prices yet. Scan once at the Auction House or update Naowh.",
    noProfile = "No active profile on this character. Activate one in the settings window.",
}

function Render(light)
    if not (frame and frame:IsVisible()) then return end
    local ranked = Ranked()
    for _, b in ipairs(slotButtons) do PaintSlot(b, ranked) end

    -- toolbar
    frame.profileDD:Refresh()
    frame.priceDD:Refresh()
    for _, b in ipairs(frame.rankBtns) do
        b.primary = b.key == RankKey()
        b:Paint()
    end
    frame.age:SetText(AgeText(state.at))

    -- status
    local status
    if state.err then
        status = "|cffff6050" .. (ERRORS[state.err] or state.err) .. "|r"
    elseif state.running then
        local total = #state.queue
        if state.round > 0 then
            status = ("Loading item data ... %d items left (round %d)"):format(total, state.round)
        else
            status = ("Scoring items ... %d / %d"):format(math.min(state.qi, total), total)
        end
    else
        local n = 0
        for _, list in pairs(state.offers) do n = n + #list end
        status = ("%d upgrades from %d matching offers"):format(n, state.seen)
            .. ((state.stale or 0) > 0 and ("  ·  %d not on the AH now"):format(state.stale) or "")
        if state.phase2 then
            status = status .. "  ·  checking the next levels ..."
        elseif ns.AHSuffix.Reading() then
            status = status .. "  ·  reading random suffixes from the scan ..."
        elseif state.suffixAt then
            local h = math.floor((time() - state.suffixAt) / 3600)
            status = status .. ("  ·  %d random suffix variants (%s)"):format(state.suffixes, h < 1 and "fresh" or h .. " h old")
        elseif state.scanned then
            status = status .. "  ·  |cffffd200random suffixes: scan once at the AH|r"
        end
    end
    frame.status:SetText(status)
    AH.PaintScan()
    if light then return end

    -- ranking
    local p = frame.rank
    p.title:SetText(Budget() > 0 and "Best for your budget" or "Best " .. RANK_BY[RankKey()].text:lower() .. " per slot")
    local totalGain, totalPrice = 0, 0
    for _, o in ipairs(ranked) do totalGain = totalGain + o.gain; totalPrice = totalPrice + o.price end
    local rowW = p.list:GetWidth()
    for i = 1, RANK_ROWS do
        local r = RankRow(p.list, i)
        local o = ranked[i]
        r.offer = o
        if o then
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 0, -(i - 1) * RANK_H)
            r:SetPoint("RIGHT")
            r.n:SetText(i)
            r.slot:SetText(SLOT_NAME[o.slot] or o.slot)
            r.item:SetText(Quality(o.quality) .. o.name .. "|r")
            local col = (Tier(o.slot, ranked) == "hot") and "|cff40d080" or "|cfff0a030"
            r.val:SetText(col .. GainText(o.gain) .. "|r  " .. (o.eff == 0 and "|cff40d080free|r" or W.Money(o.eff)))
            local _, short = LastsText(o)
            r.till:SetText(short and ("until " .. short) or "")
            r.level:Set(o, math.max(20, rowW - 70 - 54))
            r:Show()
        else
            r:Hide()
        end
    end
    p.empty:SetText((#ranked == 0 and not state.running) and (next(state.offers) and "Nothing fits into this budget."
        or "No upgrades within your price limit.") or "")
    p.sum:SetText(#ranked > 0 and ("All %d: |cffffffff%s|r at the AH · |cff40d080%s|r score")
        :format(#ranked, W.Money(totalPrice), GainText(totalGain)) or "")
    p.shop:SetEnabled(#ranked > 0)
    p.shop:SetLabel(shopIndex > 0 and ("Search next (" .. shopIndex .. "/" .. #ranked .. ")") or "Shopping list at the AH")
    if not p.budget:HasFocus() then p.budget:SetText(Budget() > 0 and tostring(Budget() / 10000) or "") end
    AH.PaintModel()

    PaintSuffixes()

    -- offers of the selected slot
    -- (a slot you clicked stays selected, even without an offer)
    if not selected then selected = ranked[1] and ranked[1].slot end
    local list = SortOffers(selected and state.offers[selected])
    local byType = WEAPON_SLOT[selected] and WeaponSkillProfile()
    if byType then list = ByWeaponType(list) end
    if suffixFilter then
        local kept = {}
        local tail = " " .. suffixFilter
        for _, o in ipairs(list) do
            if o.name and o.name:sub(-#tail) == tail then kept[#kept + 1] = o end
        end
        list = kept
    end
    frame.offerTitle:SetText((SLOT_NAME[selected] or "Slot") .. " · Offers" ..
        (#list > 0 and ("  |cff9d9d9d(" .. #list .. ")|r") or "") ..
        (byType and ("  |cff8cd9ffbest per weapon type|r") or "") ..
        (suffixFilter and ("  |cffffd200" .. suffixFilter .. "|r |cff9d9d9d(click it again to show all)|r") or ""))
    local sc = frame.offers
    local marks = BestMarks(list)
    for i, o in ipairs(list) do
        local r = OfferRow(sc.child, i)
        r.offer = o
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", sc.child, "TOPLEFT", 0, -(i - 1) * 19)
        r:SetPoint("RIGHT", sc.child, "RIGHT", -6, 0)
        r.icon:SetTexture(o.tex)
        local typeTag = byType and o.typeFlag and TYPE_NAME[o.typeFlag]
        r.cells.name:SetText((typeTag and ("|cff8cd9ff" .. typeTag .. "|r  ") or "")
            .. Quality(o.quality) .. o.name .. "|r")
        PaintMarks(r, marks[o])
        r.cells.price:SetText(W.Money(o.price))
        local _, till = LastsText(o)
        r.cells.lasts:SetText(till or "|cff6b6b70-|r")
        r.cells.eff:SetText(o.eff == 0 and "|cff40d080free|r" or W.Money(o.eff))
        r.cells.gain:SetText("|cff40d080" .. GainText(o.gain) .. "|r")
        r.cells.value:SetText(o.eff == 0 and "|cff40d080∞|r" or ns.FormatNumber(math.floor(o.value * 10 + 0.5) / 10))
        r:Show()
    end
    local n = #list
    for i = n + 1, #offerRows do offerRows[i]:Hide() end
    sc:SetContentHeight(n * 19)
    local none = ""
    if n == 0 and selected and state.scanned and not state.running then
        local max, eff = PriceLimit()
        none = suffixFilter and ("No upgrade " .. suffixFilter .. " for this slot.")
            or max > 0 and ("Nothing better for this slot up to %s%s. A higher max. price may show more."):format(
                W.Money(max), eff and " effective" or "")
            or "Nothing better for this slot on the Auction House."
    end
    frame.offerNone:SetText(none)
end

-------------------------------------------------------------------------------
--  Your character in the middle
-------------------------------------------------------------------------------
-- slots you can see on the model; a ranged weapon would replace the main hand
local ON_MODEL = { "HEAD", "SHOULDER", "BACK", "CHEST", "WRIST", "HANDS", "WAIST", "LEGS", "FEET", "MAINHAND", "OFFHAND" }

local HAND = { MAINHAND = "MAINHANDSLOT", OFFHAND = "SECONDARYHANDSLOT" }

-- Puts the wanted items on. The model loads in its own time and drops what was
-- put on before it was ready, so this runs a few times after each change.
function AH.DressModel()
    local m = frame and frame.model
    if not m or not m.wants then return end
    m.results = {}
    if #m.wants > 0 and m.SetSheathed then pcall(m.SetSheathed, m, false) end   -- weapons in the hands
    for _, o in ipairs(m.wants) do
        local ok, res = pcall(m.TryOn, m, "item:" .. o.id, HAND[o.slot])
        if not ok or (res and res ~= 0) then
            local _, link = C_Item.GetItemInfo(o.itemString)
            if link then ok, res = pcall(m.TryOn, m, link) end
        end
        m.results[#m.results + 1] = (o.name or o.id) .. ": " .. (ok and "result " .. tostring(res) or "error " .. tostring(res))
    end
    m:SetFacing(m.facing)
end

-- /dsw model: what the game answered for each item on the model
function AH.ExplainModel()
    local m = frame and frame.model
    if not m then ns.Print("No character model (open AH Upgrades first).") return end
    ns.Print("Model: " .. #(m.wants or {}) .. " items wanted, ready: "
        .. tostring(m.IsGeoReady and select(2, pcall(m.IsGeoReady, m))))
    for _, t in ipairs(m.results or {}) do ns.Print("  " .. t) end
end

function AH.PaintModel()
    local m = frame and frame.model
    if not m then return end
    local new = ns.Settings().ahModelNew ~= false
    for _, b in ipairs(frame.modelBtns) do b.primary = b.new == new; b:Paint() end
    local wants, sig = {}, {}
    if new and not state.running then
        local all = Picks()
        for _, key in ipairs(ON_MODEL) do
            local o = all[key]
            -- a two-hander leaves no room for the off hand
            if o and not (key == "OFFHAND" and all.MAINHAND and all.MAINHAND.equipLoc == "INVTYPE_2HWEAPON") then
                wants[#wants + 1] = o
                sig[#sig + 1] = o.itemString
            end
        end
    end
    sig = table.concat(sig, ",")
    if sig == m.sig then return end
    m.sig, m.wants = sig, wants
    m:SetUnit("player")
    m.run = (m.run or 0) + 1
    local run = m.run
    if m.SetCamDistanceScale then pcall(m.SetCamDistanceScale, m, 0.8) end
    for _, t in ipairs({ 0.05, 0.3, 0.8, 2 }) do
        C_Timer.After(t, function() if m.run == run then AH.DressModel() end end)
    end
end

-- Built as a page inside the main window (Window.lua: tab "AH Upgrades").
local function Create(parent)
    frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints(parent)
    frame:Hide()
    AH.frame = frame
    local body = frame

    -- toolbar
    local lp = W.Text(body, 11, C.dim); lp:SetPoint("TOPLEFT", 12, -12); lp:SetText("Profile")
    frame.profileDD = W.Dropdown(body, 150, function()
        local id = AH.ProfileId()
        return id and (ns.ProfileHex(id) .. ns.GetProfile(id).name .. "|r") or "|cff9d9d9dnone active|r"
    end, function()
        local items = {}
        for _, id in ipairs(ns.ActiveProfiles()) do
            items[#items + 1] = { text = ns.ProfileHex(id) .. ns.GetProfile(id).name .. "|r",
                checked = AH.ProfileId() == id, func = function() ns.Settings().ahProfile = id; AH.MarkDirty() end }
        end
        if #items == 0 then items[1] = { text = "No active profile", disabled = true } end
        return items
    end)
    frame.profileDD:SetPoint("LEFT", lp, "RIGHT", 6, 0)
    -- "Max. [AH price | Effective] [amount]": what the limit applies to, then the limit
    local lm = W.Text(body, 11, C.dim); lm:SetPoint("LEFT", frame.profileDD, "RIGHT", 14, 0); lm:SetText("Max.")
    local MODES = { [false] = "AH price", [true] = "Effective" }
    frame.limitDD = W.Dropdown(body, 84, function() return MODES[ns.Settings().ahLimitEff and true or false] end, function()
        local s = ns.Settings()
        return {
            { text = "AH price", checked = not s.ahLimitEff, func = function() s.ahLimitEff = false; AH.MarkDirty() end },
            { text = "Effective (AH minus vendor)", checked = s.ahLimitEff and true or false,
                func = function() s.ahLimitEff = true; AH.MarkDirty() end },
        }
    end, "What the limit applies to: the AH price, or the effective cost (AH price minus what a vendor "
        .. "pays for the item later).")
    frame.limitDD:SetPoint("LEFT", lm, "RIGHT", 6, 0)
    frame.priceDD = W.Dropdown(body, 80, function()
        local m = ns.Settings().ahMaxPrice or 0
        return m > 0 and W.Money(m) or "no limit"
    end, function()
        local s = ns.Settings()
        local items = {}
        for _, m in ipairs(MAX_PRICES) do
            items[#items + 1] = { text = m > 0 and W.Money(m) or "no limit", checked = (s.ahMaxPrice or 0) == m,
                func = function() s.ahMaxPrice = m; AH.MarkDirty() end }
        end
        return items
    end, "Items above this limit are left out. It counts for each item on its own, not for all slots together.")
    frame.priceDD:SetPoint("LEFT", frame.limitDD, "RIGHT", 4, 0)
    local ls = W.Text(body, 11, C.dim); ls:SetPoint("LEFT", frame.priceDD, "RIGHT", 14, 0); ls:SetText("Rank by")
    frame.rankBtns = {}
    local before = ls
    for i, k in ipairs(RANKS) do
        local b = W.Button(body, k.text, i == 3 and 72 or 52, 22, function()
            ns.Settings().ahSort = k.key
            picks = nil
            shopIndex = 0
            Render()
        end)
        b.key = k.key
        b:SetPoint("LEFT", before, "RIGHT", i == 1 and 6 or 3, 0)
        W.Tooltip(b, k.text, k.tip .. "\nCounts for the slots, the list in the middle and the offers below.")
        frame.rankBtns[i] = b
        before = b
    end
    frame.refresh = W.Button(body, "Recalculate", 96, 22, function() AH.Start() end)
    frame.refresh:SetPoint("TOPRIGHT", -12, -10)
    frame.age = W.Text(body, 11, C.muted, "RIGHT")
    frame.age:SetPoint("BOTTOMRIGHT", -12, 10)

    -- slots
    local top = -42
    for i, def in ipairs(SLOT_DEFS.left) do
        local b = SlotButton(body, def, false)
        b:SetPoint("TOPLEFT", 12, top - (i - 1) * (SLOT_H + 4))
    end
    for i, def in ipairs(SLOT_DEFS.right) do
        local b = SlotButton(body, def, true)
        b:SetPoint("TOPRIGHT", -12, top - (i - 1) * (SLOT_H + 4))
    end
    local rowsH = 6 * (SLOT_H + 4)
    for i, def in ipairs(SLOT_DEFS.bottom) do
        local b = SlotButton(body, def, false)
        b:SetWidth(140)
        b:SetPoint("TOPLEFT", body, "TOP", -215 + (i - 1) * 150, top - rowsH - 4)
    end

    -- middle: what pays off most
    local p = CreateFrame("Frame", nil, body, "BackdropTemplate")
    W.Backdrop(p, C.panel, C.line)
    p:SetPoint("TOPLEFT", 12 + SLOT_W + 12, top)
    p:SetPoint("TOPRIGHT", -12 - SLOT_W - 12, top)
    p:SetHeight(rowsH - 4)
    frame.rank = p
    -- left: your character, wearing the upgrades or what you have on
    local MODEL_W = 150
    local mf = CreateFrame("Frame", nil, p)
    mf:SetPoint("TOPLEFT", 6, -6)
    mf:SetPoint("BOTTOMLEFT", 6, 6)
    mf:SetWidth(MODEL_W)
    local ok, m = pcall(CreateFrame, "DressUpModel", nil, mf)
    if ok and m and m.SetUnit then
        frame.model = m
        m:SetPoint("TOPLEFT")
        m:SetPoint("BOTTOMRIGHT", 0, 26)
        m:EnableMouse(false)
        m.facing = 0.3
        m:SetScript("OnHide", function(self) self.sig = nil end)
        frame.modelBtns = {}
        for i, d in ipairs({ { false, "Equipped", "Your character and the slots show what you wear now." },
            { true, "Upgrades", "Your character and the slots show the items to buy. Slots without an upgrade keep what you wear." } }) do
            local b = W.Button(mf, d[2], (MODEL_W - 3) / 2, 22, function()
                ns.Settings().ahModelNew = d[1]
                Render()
            end)
            b.new = d[1]
            b:SetPoint("BOTTOMLEFT", (i - 1) * ((MODEL_W - 3) / 2 + 3), 0)
            W.Tooltip(b, d[2], d[3])
            frame.modelBtns[i] = b
        end
    else
        mf:SetWidth(1)
    end
    -- right: what to buy first
    p.title = W.Text(p, 13)
    p.title:SetPoint("TOPLEFT", mf, "TOPRIGHT", 8, -2)
    p.empty = W.Text(p, 11, C.dim)
    p.empty:SetPoint("TOPLEFT", mf, "TOPRIGHT", 8, -26)
    p.list = CreateFrame("Frame", nil, p)
    p.list:SetPoint("TOPLEFT", mf, "TOPRIGHT", 6, -20)
    p.list:SetPoint("RIGHT", -8, 0)
    p.list:SetHeight(RANK_ROWS * RANK_H)
    p.sum = W.Text(p, 11, C.dim)
    p.sum:SetPoint("BOTTOMLEFT", mf, "BOTTOMRIGHT", 8, 30)
    local lb = W.Text(p, 11, C.dim)
    lb:SetPoint("BOTTOMLEFT", mf, "BOTTOMRIGHT", 8, 5)
    lb:SetText("Budget")
    p.budget = W.Edit(p, 48, function(text)
        local g = tonumber((text:gsub(",", ".")))
        ns.Settings().ahBudget = g and g > 0 and math.floor(g * 10000 + 0.5) or 0
        picks = nil
        shopIndex = 0
        Render()
    end, true)
    p.budget:SetPoint("LEFT", lb, "RIGHT", 5, 0)
    function p.budget:Revert() self:SetText(Budget() > 0 and tostring(Budget() / 10000) or "") end
    W.Tooltip(p.budget, "Budget in gold", "Finds the combination over all slots with the most score for this much gold "
        .. "(Long-term: score x levels). Enter to apply, empty = off.\nThe max. price above still counts for each item.")
    local lg = W.Text(p, 11, { 1, 0.82, 0 })
    lg:SetPoint("LEFT", p.budget, "RIGHT", 3, 0)
    lg:SetText("g")
    p.shop = W.Button(p, "Shopping list at the AH", 140, 22, function()
        local ranked = Ranked()
        if #ranked == 0 then return end
        if not AHOpen() then ns.Print("Open the Auction House: this button then searches the upgrades one by one.") return end
        shopIndex = (shopIndex % #ranked) + 1
        local o = ranked[shopIndex]
        selected = o.slot
        AH.Search(o.name)
        Render()
    end, true)
    p.shop:SetPoint("BOTTOMRIGHT", -8, 6)

    -- offers of one slot
    local offTop = top - rowsH - 4 - SLOT_H - 10
    local line = W.Line(body)
    line:SetPoint("TOPLEFT", 10, offTop)
    line:SetPoint("TOPRIGHT", -10, offTop)
    frame.offerTitle = W.Text(body, 13)
    frame.offerTitle:SetPoint("TOPLEFT", 12, offTop - 8)
    local heads = CreateFrame("Frame", nil, body)
    heads:SetPoint("TOPLEFT", 12, offTop - 28)
    heads:SetPoint("TOPRIGHT", -12, offTop - 28)
    heads:SetHeight(14)
    for _, col in ipairs(COLS) do
        local t = W.Text(heads, 10, C.muted, col.justify or "RIGHT")
        t:SetPoint("LEFT", col.x, 0)
        t:SetWidth(col.w)
        t:SetText(col.title)
    end
    -- best random suffixes, right of the offers
    local sb = CreateFrame("Frame", nil, body, "BackdropTemplate")
    W.Backdrop(sb, C.panel, C.line)
    sb:SetPoint("TOPRIGHT", body, "TOPRIGHT", -12, offTop - 8)
    sb:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", -12, 30)
    sb:SetWidth(230)
    frame.suffix = sb
    sb.title = W.Text(sb, 12)
    sb.title:SetPoint("TOPLEFT", 8, -7)
    sb.empty = W.Text(sb, 11, C.dim)
    sb.empty:SetPoint("TOPLEFT", 8, -30)
    sb.empty:SetText("No active profile.")
    sb.rows = {}
    for i = 1, SUFFIX_ROWS do
        local r = CreateFrame("Button", nil, sb)
        r:SetHeight(22)
        r:SetPoint("TOPLEFT", 4, -24 - (i - 1) * 23)
        r:SetPoint("RIGHT", -4, 0)
        local hl = r:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.05)
        r.sel = r:CreateTexture(nil, "BACKGROUND")
        r.sel:SetAllPoints()
        r.sel:SetColorTexture(1, 0.82, 0, 0.08)
        r.name = W.Text(r, 11)
        r.name:SetPoint("TOPLEFT", 4, -1)
        r.stats = W.Text(r, 10, C.muted, "RIGHT")
        r.stats:SetPoint("TOPRIGHT", -36, -1)
        r.pct = W.Text(r, 10, C.dim, "RIGHT")
        r.pct:SetPoint("TOPRIGHT", -4, -1)
        r.track = r:CreateTexture(nil, "ARTWORK")
        r.track:SetTexture(W.FLAT)
        r.track:SetVertexColor(1, 1, 1, 0.16)
        r.track:SetPoint("BOTTOMLEFT", 4, 2)
        r.track:SetPoint("BOTTOMRIGHT", -4, 2)
        r.track:SetHeight(3)
        r.fill = r:CreateTexture(nil, "OVERLAY")
        r.fill:SetTexture(W.FLAT)
        r.fill:SetVertexColor(0.25, 0.82, 0.5, 0.9)
        r.fill:SetPoint("TOPLEFT", r.track, "TOPLEFT")
        r.fill:SetPoint("BOTTOMLEFT", r.track, "BOTTOMLEFT")
        r.fill:SetWidth(1)
        r:SetScript("OnClick", function(self)
            if not self.entry then return end
            suffixFilter = (suffixFilter ~= self.entry.name) and self.entry.name or nil
            Render()
        end)
        r:SetScript("OnEnter", function(self)
            if not self.entry then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(self.entry.name, 1, 1, 1)
            GameTooltip:AddLine(self.entry.label, 0.8, 0.8, 0.8)
            GameTooltip:AddLine(state.suffixAt and "Real variants from the last Auction House scan, relative to the best suffix of each item."
                or "Estimate from your profile's weights. After a scan at the Auction House the real variants are used.",
                0.6, 0.8, 1, true)
            GameTooltip:AddLine("Click: show only this suffix in the offers (click again for all).", 0.6, 0.8, 1, true)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        r:Hide()
        sb.rows[i] = r
    end

    frame.offers = W.Scroll(body)
    frame.offers:SetPoint("TOPLEFT", 12, offTop - 44)
    frame.offers:SetPoint("BOTTOMRIGHT", sb, "BOTTOMLEFT", -8, 0)

    frame.offerNone = W.Text(body, 11, C.dim)
    frame.offerNone:SetPoint("TOPLEFT", 14, offTop - 50)

    frame.status = W.Text(body, 11, C.dim)
    frame.status:SetPoint("BOTTOMLEFT", 12, 10)
    frame.status:SetPoint("RIGHT", frame.age, "LEFT", -12, 0)
    local hover = CreateFrame("Frame", nil, body)
    hover:SetAllPoints(frame.status)
    hover:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Why items were left out")
        GameTooltip:AddLine(AH.WhyText(), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    hover:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Scan panel in the middle: a big Start button, then a progress bar.
    local sp = CreateFrame("Frame", nil, body, "BackdropTemplate")
    -- only over the character: the last results stay readable
    sp:SetWidth(162)
    sp:SetPoint("TOPLEFT", frame.rank, "TOPLEFT")
    sp:SetPoint("BOTTOMLEFT", frame.rank, "BOTTOMLEFT", 0, 33)
    sp:SetFrameLevel(body:GetFrameLevel() + 30)
    sp:EnableMouse(true)
    frame.scan = sp
    sp.title = W.Text(sp, 14)
    sp.title:SetPoint("TOP", 0, -22)
    sp.title:SetJustifyH("CENTER")
    sp.text = W.Text(sp, 11, C.dim, "CENTER")
    sp.text:SetPoint("TOPLEFT", 10, -48)
    sp.text:SetPoint("TOPRIGHT", -10, -48)
    sp.text:SetWordWrap(true)
    sp.go = W.Button(sp, "Start scan", 130, 30, function() AH.Start() end, true)
    sp.go:SetPoint("BOTTOM", 0, 20)
    sp.go.label:SetFont(sp.go.label:GetFont(), 13, "")
    sp.track = CreateFrame("Frame", nil, sp, "BackdropTemplate")
    W.Backdrop(sp.track, C.field, C.border)
    sp.track:SetPoint("BOTTOMLEFT", 14, 100)
    sp.track:SetPoint("BOTTOMRIGHT", -14, 100)
    sp.track:SetHeight(12)
    sp.fill = sp.track:CreateTexture(nil, "ARTWORK")
    sp.fill:SetTexture(W.FLAT)
    sp.fill:SetPoint("TOPLEFT", 1, -1)
    sp.fill:SetPoint("BOTTOMLEFT", 1, 1)
    sp.pct = W.Text(sp, 20, nil, "CENTER")
    sp.pct:SetPoint("BOTTOM", sp.track, "TOP", 0, 10)
    sp.detail = W.Text(sp, 11, C.dim, "CENTER")
    sp.detail:SetPoint("TOPLEFT", sp.track, "BOTTOMLEFT", -8, -10)
    sp.detail:SetPoint("TOPRIGHT", sp.track, "BOTTOMRIGHT", 8, -10)
    sp.detail:SetWordWrap(true)

    frame:SetScript("OnShow", function() Render() end)
    frame:SetScript("OnHide", function() W.CloseMenu() end)
end

-- The scan panel: Start button before the first scan / when out of date,
-- progress bar while it runs, hidden when the list is current.
function AH.PaintScan()
    local sp = frame and frame.scan
    if not sp then return end
    local r, g, b = ns.Accent()
    W.Backdrop(sp, C.bg, { r, g, b, 1 })
    if state.running then
        local total = math.max(1, state.total0 or #state.queue)
        local done
        if state.round == 0 then
            done = state.qi - 1
        else
            done = total - ((#state.queue - state.qi + 1) + #state.retry)
        end
        local frac = math.max(0, math.min(1, done / total))
        sp.title:SetText("Scanning prices")
        sp.text:SetText("")
        sp.go:Hide()
        sp.track:Show(); sp.pct:Show(); sp.detail:Show()
        sp.fill:SetVertexColor(r, g, b, 1)
        local w = sp.track:GetWidth() - 2
        sp.fill:SetWidth(math.max(0.01, w * frac))
        sp.pct:SetText(("%d%%"):format(math.floor(frac * 100)))
        if state.round > 0 then
            sp.detail:SetText(("Loading item data\n%d items left\nround %d")
                :format(total - math.max(0, done), state.round))
        else
            sp.detail:SetText(("%d / %d\nitems scored"):format(math.min(math.max(0, done), total), total))
        end
        sp:Show()
        return
    end
    sp.track:Hide(); sp.pct:Hide(); sp.detail:Hide()
    if state.err then
        sp.title:SetText("No scan possible")
        sp.text:SetText(ERRORS[state.err] or state.err)
        sp.go:SetLabel("Try again")
        sp.go:Show()
        sp:Show()
    elseif not state.scanned then
        sp.title:SetText("AH Upgrades")
        sp.text:SetText("Scores every item in Naowh's AH prices for your profile. Takes a moment and costs some FPS.")
        sp.go:SetLabel("Start scan")
        sp.go:Show()
        sp:Show()
    elseif state.dirty then
        sp.title:SetText("Out of date")
        sp.text:SetText("Your gear, level, profile, max. price or the AH prices changed.")
        sp.go:SetLabel("Scan again")
        sp.go:Show()
        sp:Show()
    else
        sp:Hide()
    end
end

-- called by Window.lua once, with the page frame
function AH.Build(parent)
    if not frame then Create(parent) end
    return frame
end

-- open the main window on the AH Upgrades page (or close it when already there)
function AH.Toggle()
    if ns.Window and ns.Window.TogglePage then ns.Window.TogglePage("ah") end
end

function AH.Open()
    if ns.Window and ns.Window.ShowPage then ns.Window.ShowPage("ah") end
end

-------------------------------------------------------------------------------
--  Events
-------------------------------------------------------------------------------
ns.OnChange(function(what)
    if what == "color" then if frame and frame:IsVisible() then Render() end return end
    AH.MarkDirty()
end)

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
ev:RegisterEvent("PLAYER_LEVEL_UP")
ev:RegisterEvent("AUCTION_HOUSE_SHOW")
ev:RegisterEvent("AUCTION_HOUSE_CLOSED")
ev:SetScript("OnEvent", function(_, event)
    if event == "AUCTION_HOUSE_SHOW" or event == "AUCTION_HOUSE_CLOSED" then
        ahIsOpen = (event == "AUCTION_HOUSE_SHOW")
        shopIndex = 0
        -- Naowh's own scan may have brought newer prices
        AH.MarkDirty()
        if frame and frame:IsVisible() then Render(true) end
        return
    end
    if event == "PLAYER_LEVEL_UP" then
        C_Timer.After(1, AH.MarkDirty)
        return
    end
    if frame and frame.model then frame.model.sig = nil end   -- new gear: load the model again
    AH.MarkDirty()
end)
