-- Destroza_Upgrades AHUpgrades.lua
-- "AH Upgrades": cheap upgrades from the Auction House for the items you can
-- wear right now, laid out like the character panel.
--   * Prices: Naowh Forever's price list (NaowhForever.AuctionPriceList: the
--     release's daily prices merged with your own scan, whichever is newer),
--     so the list works anywhere, not only at the Auction House.
--   * Each item is scored with one active profile and compared with what you
--     wear (same rules as the arrows). Effective cost = AH price minus what a
--     vendor pays for the item later; value = score gained per gold of that.
--   * Every slot shows its best offer; its border says how much it is worth
--     (green: among the best third of all slots, amber: an upgrade). The
--     middle lists the slots that pay off most.
--   * Random-suffix items ("... of the Bear") carry no stats on their own:
--     they are left out of the list and checked live at the Auction House
--     ("Check random bonus"), each variant with its real stats.
--   * Clicking a slot lists everything better than what you wear there, with
--     two marks: SCORE = biggest gain, VALUE = most score per gold.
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
local MAX_LIVE = 40          -- random-suffix items searched per live check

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
    random = {},       -- random-suffix candidates for the live check
    why = {},          -- reason -> count, for the status line tooltip
    seen = 0, priced = 0, at = nil, err = nil, pid = nil,
}
local live = { running = false, list = {}, i = 0, current = nil, found = 0 }   -- live check of random-bonus items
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
    if info.maybeRandom and not meta.live then meta.alsoRandom = info end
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
        typeFlag = info.typeFlag,
    }
end

local function AddOffer(o)
    if not o.slot then return end
    local list = state.offers[o.slot]
    if not list then list = {}; state.offers[o.slot] = list end
    -- one entry per item string (the live check can bring a variant twice)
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
    if minLevel and minLevel > (UnitLevel("player") or 1) then Why("level") return nil end
    if ns.NO_UPGRADE and ns.NO_UPGRADE[id] then return nil end   -- profession tools
    if entry.live and entry.itemString then
        -- the variant's own name: "Wicked Chain Waistband of the Monkey"
        local vname = C_Item.GetItemInfo(entry.itemString)
        if vname then name = vname end
    end
    local meta = { id = id, name = name, quality = quality, tex = tex, sell = sell, price = entry.price, live = entry.live }
    local res, info = Judge(state.pid, entry.itemString or ("item:" .. id), meta)
    local function AddRandom(i)
        state.random[#state.random + 1] = { id = id, name = name, price = entry.price, quality = quality,
            tex = tex, slot = EQUIPLOC_SLOT[i.equipLoc] }
    end
    if res == "random" then AddRandom(info) Why("randomBase") return nil end
    if res == "pending" then return "pending" end
    if meta.alsoRandom then AddRandom(meta.alsoRandom) end
    local prefix = entry.live and "live " or ""
    if res then AddOffer(res) Why(prefix .. "upgrade") else Why(type(info) == "string" and prefix .. info or "other") end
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
    out[#out + 1] = "random " .. #state.random
    return table.concat(out, ", ")
end

local function Finish()
    if state.retry and #state.retry > 0 then
        state.why.stillLoading = (state.why.stillLoading or 0) + #state.retry
        state.retry = {}
    end
    state.running = false
    engine:Hide()
    for _, list in pairs(state.offers) do
        table.sort(list, function(a, b)
            if a.value ~= b.value then return a.value > b.value end
            return a.price < b.price
        end)
    end
    table.sort(state.random, function(a, b) return a.price < b.price end)
    if not next(state.offers) and (state.seen or 0) > 0 and not state.whyPrinted then
        state.whyPrinted = true   -- once per session: why nothing came out
        ns.Print("AH Upgrades found nothing. Reasons: " .. AH.WhyText())
    end
    if Render then Render() end
end

engine:SetScript("OnUpdate", function(self)
    if InCombatLockdown() then return end
    if not state.running then self:Hide() return end
    if state.waitUntil and GetTime() < state.waitUntil then return end
    state.waitUntil = nil
    local start = debugprofilestop()
    local q = state.queue
    while state.qi <= #q do
        local entry = q[state.qi]
        state.qi = state.qi + 1
        local ok, res = pcall(Evaluate, entry)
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
    if #state.retry > 0 and state.round < RETRY_ROUNDS then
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
    state.offers, state.random, state.retry, state.why = {}, {}, {}, {}
    state.queue, state.qi, state.round = {}, 1, 0
    state.lastRetry, state.stall = nil, 0
    state.err, state.reported = nil, nil
    if live and not live.running then live.checked, live.msg = false, nil end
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
    for id, v in pairs(list) do
        priced = priced + 1
        local price = PriceOf(v)
        id = tonumber(id)
        if id and price and price > 0 and PreFilterOK(price) then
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
--  Live check of random-suffix items at the Auction House
-------------------------------------------------------------------------------

local function LiveStop(msg)
    live.running, live.current = false, nil
    if live.timer then live.timer:Cancel(); live.timer = nil end
    live.msg = msg
    Finish()
end

local LiveNext
local function LiveRead()
    local c = live.current
    if not c then return end
    if live.timer then live.timer:Cancel(); live.timer = nil end
    live.current = nil
    local ok, results = pcall(C_AuctionHouse.GetBrowseResults)
    if ok and type(results) == "table" then
        for _, r in ipairs(results) do
            local key = r.itemKey
            if key and key.itemID == c.id and r.minPrice and r.minPrice > 0 then
                if PreFilterOK(r.minPrice) then
                    local suffix = key.itemSuffix or 0
                    local s = (suffix ~= 0) and ("item:%d:0:0:0:0:0:%d"):format(c.id, suffix) or ("item:" .. c.id)
                    state.queue[#state.queue + 1] = { id = c.id, price = r.minPrice, itemString = s, live = true }
                    live.found = live.found + 1
                end
            end
        end
    end
    C_Timer.After(0.3, LiveNext)
end

function LiveNext()
    if not live.running then return end
    if not AHOpen() then LiveStop("Auction House closed") return end
    if C_AuctionHouse.IsThrottledMessageSystemReady and not C_AuctionHouse.IsThrottledMessageSystemReady() then
        C_Timer.After(0.5, LiveNext)
        return
    end
    live.i = live.i + 1
    local c = live.list[live.i]
    if not c then
        -- score what was found, with the normal engine
        state.running = true
        state.round = 0
        engine:Show()
        live.running = false
        live.checked = true
        live.msg = live.found .. " variants found"
        if Render then Render() end
        return
    end
    live.current = c
    local query = {
        searchString = c.name,
        sorts = { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } },
        filters = {},
        itemClassFilters = {},
    }
    local ok = pcall(C_AuctionHouse.SendBrowseQuery, query)
    if not ok then LiveStop("search not possible") return end
    live.timer = C_Timer.NewTimer(6, function() live.timer = nil; live.current = nil; LiveNext() end)
    if Render then Render(true) end
end

function AH.LiveCheck()
    if live.running then LiveStop("cancelled") return end
    if not AHOpen() then ns.Print("The live check only works with the Auction House open.") return end
    if state.running then ns.Print("The list is still being calculated, try again in a moment.") return end
    wipe(live.list)
    local names = {}
    for _, c in ipairs(state.random) do
        if not names[c.name] and #live.list < MAX_LIVE then
            names[c.name] = true
            live.list[#live.list + 1] = c
        end
    end
    if #live.list == 0 then ns.Print("No random-bonus items within your price limit.") return end
    live.i, live.found, live.running, live.msg = 0, 0, true, nil
    state.queue, state.qi, state.retry = {}, 1, {}
    LiveNext()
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

local function BestOf(key)
    local list = state.offers[key]
    return list and list[1]
end

-- Slots with an upgrade, best value first.
local function Ranked()
    local out = {}
    for key, list in pairs(state.offers) do
        if list[1] then out[#out + 1] = list[1] end
    end
    table.sort(out, function(a, b) return a.value > b.value end)
    return out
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
            if self.rank:IsShown() then
                GameTooltip:AddLine(("Rank %s of all slots by score per gold - the stronger the tint, the better the deal.")
                    :format(self.rank.text:GetText() or "?"), 0.7, 0.7, 0.7, true)
            end
        else
            GameTooltip:SetText(def.name, 1, 1, 1)
            GameTooltip:AddLine("No cheap upgrade within your price limit.", 0.7, 0.7, 0.7, true)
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
    b.tex:SetTexture(tex or empty)
    b.tex:SetDesaturated(not tex)
    local tier = Tier(def.key, ranked)
    local o = BestOf(def.key)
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
    local rank, top = nil, ranked[1] and ranked[1].value or 0
    if o then for i, x in ipairs(ranked) do if x == o then rank = i; break end end end
    if o and top > 0 then
        local t = math.max(0, math.min(1, o.value / top))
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
    else
        local rnd = 0
        if not live.checked then
            for _, c in ipairs(state.random) do if c.slot == def.key then rnd = rnd + 1 end end
        end
        b.line:SetText(rnd > 0 and ("|cff9d9d9d" .. rnd .. " random|r") or "|cff6b6b70none|r")
    end
end

local function RankRow(parent, i)
    local r = rankRows[i]
    if r then return r end
    r = CreateFrame("Button", nil, parent)
    r:SetHeight(18)
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.05)
    r.n = W.Text(r, 11, C.muted); r.n:SetPoint("LEFT", 2, 0); r.n:SetWidth(14)
    r.slot = W.Text(r, 11, C.dim); r.slot:SetPoint("LEFT", 18, 0); r.slot:SetWidth(76); r.slot:SetWordWrap(false)
    r.item = W.Text(r, 11); r.item:SetPoint("LEFT", 98, 0); r.item:SetWordWrap(false); r.item:SetPoint("RIGHT", -86, 0)
    r.val = W.Text(r, 11, C.text, "RIGHT"); r.val:SetPoint("RIGHT", -2, 0); r.val:SetWidth(84)
    r:SetScript("OnClick", function(self)
        if self.offer then selected = self.offer.slot; Render() end
    end)
    r:SetScript("OnEnter", function(self)
        if not self.offer then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink(self.offer.itemString)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    rankRows[i] = r
    return r
end

local COLS = {
    { key = "name",  title = "Item",      x = 22,  w = 196, justify = "LEFT" },
    { key = "price", title = "AH",        x = 222, w = 70 },
    { key = "sell",  title = "Vendor",    x = 296, w = 64 },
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
    local key = ns.Settings().ahSort or "gain"
    local out = {}
    for i, o in ipairs(list or {}) do out[i] = o end
    table.sort(out, function(a, b)
        if key == "gain" then if a.gain ~= b.gain then return a.gain > b.gain end
        elseif key == "price" then if a.eff ~= b.eff then return a.eff < b.eff end end
        return a.value > b.value
    end)
    return out
end

-------------------------------------------------------------------------------
--  Best random suffixes
--  Which "... of the X" bonuses are worth most for the profile. Estimate: the
--  suffix's stats at relative amounts (a one-stat suffix = 1 per stat, two
--  stats about 0.65 each, Attack Power / Healing / resistances about twice a
--  stat's points, school spell damage about 1.2) scored with the profile's
--  weights at your level. After "Check random bonus" the real variants from
--  the Auction House are used instead: per item, what each suffix adds over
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
        if live.checked then list = SuffixLive(pid); isLive = list ~= nil end
        list = list or SuffixEstimate(pid)
    end
    list = list or {}
    sb.title:SetText("Best random suffixes " .. (isLive and "|cff40d080(live)|r" or "|cff9d9d9d(estimate)|r"))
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
    elseif live.running then
        status = ("Live check: %d / %d  (%s)"):format(live.i, #live.list, live.current and live.current.name or "...")
    else
        local n = 0
        for _, list in pairs(state.offers) do n = n + #list end
        status = ("%d upgrades from %d matching offers  ·  %d random-bonus items"):format(n, state.seen, #state.random)
            .. ((state.stale or 0) > 0 and ("  ·  %d not on the AH now"):format(state.stale) or "")
        if live.msg then status = status .. "  ·  Live check: " .. live.msg end
    end
    frame.status:SetText(status)
    AH.PaintScan()
    frame.liveBtn:SetLabel(live.running and "Cancel"
        or ("Check random bonus (" .. math.min(#state.random, MAX_LIVE) .. ")"))
    frame.liveBtn:SetEnabled(live.running or (#state.random > 0 and not state.running))
    if light then return end

    -- ranking
    local p = frame.rank
    local totalGain, totalEff = 0, 0
    for _, o in ipairs(ranked) do totalGain = totalGain + o.gain; totalEff = totalEff + o.eff end
    for i = 1, 7 do
        local r = RankRow(p, i)
        local o = ranked[i]
        r.offer = o
        if o then
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", p, "TOPLEFT", 8, -28 - (i - 1) * 19)
            r:SetPoint("RIGHT", p, "RIGHT", -8, 0)
            r.n:SetText(i)
            r.slot:SetText(SLOT_NAME[o.slot] or o.slot)
            r.item:SetText(Quality(o.quality) .. o.name .. "|r" .. (o.live and " |cff9d9d9d*|r" or ""))
            local col = (Tier(o.slot, ranked) == "hot") and "|cff40d080" or "|cfff0a030"
            r.val:SetText(col .. GainText(o.gain) .. "|r  " .. (o.eff == 0 and "|cff40d080free|r" or W.Money(o.eff)))
            r:Show()
        else
            r:Hide()
        end
    end
    if #ranked == 0 then
        p.empty:SetText(state.running and "" or "No upgrades within your price limit.")
        p.empty:Show()
    else
        p.empty:Hide()
    end
    -- bar: each slot's share of the total gain
    local x = 0
    local barW = p.bar:GetWidth()
    for i = 1, 7 do
        local seg = p.segs[i]
        local o = ranked[i]
        if o and totalGain > 0 then
            local w = math.max(1, barW * o.gain / totalGain)
            seg:ClearAllPoints()
            seg:SetPoint("LEFT", p.bar, "LEFT", x, 0)
            seg:SetSize(w, 8)
            local hot = Tier(o.slot, ranked) == "hot"
            seg:SetVertexColor(hot and 0.12 or 0.94, hot and 0.62 or 0.62, hot and 0.46 or 0.15, 1 - (i - 1) * 0.08)
            seg:Show()
            x = x + w
        else
            seg:Hide()
        end
    end
    p.sum:SetText(#ranked > 0 and ("All best upgrades: |cffffffff%s|r effective · |cff40d080%s|r score")
        :format(W.Money(totalEff), GainText(totalGain)) or "")
    p.shop:SetEnabled(#ranked > 0)
    p.shop:SetLabel(shopIndex > 0 and ("Search next (" .. shopIndex .. "/" .. #ranked .. ")") or "Shopping list at the AH")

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
            .. Quality(o.quality) .. o.name .. "|r" .. (o.live and " |cff9d9d9d*|r" or ""))
        PaintMarks(r, marks[o])
        r.cells.price:SetText(W.Money(o.price))
        r.cells.sell:SetText(o.sell > 0 and W.Money(o.sell) or "|cff6b6b70-|r")
        r.cells.eff:SetText(o.eff == 0 and "|cff40d080free|r" or W.Money(o.eff))
        r.cells.gain:SetText("|cff40d080" .. GainText(o.gain) .. "|r")
        r.cells.value:SetText(o.eff == 0 and "|cff40d080∞|r" or ns.FormatNumber(math.floor(o.value * 10 + 0.5) / 10))
        r:Show()
    end
    -- random-bonus items of this slot: stats unknown until the live check
    local n = #list
    if not live.checked and not suffixFilter then
        local seenName = {}
        for _, c in ipairs(state.random) do
            if c.slot == selected and not seenName[c.name] then
                seenName[c.name] = true
                n = n + 1
                local r = OfferRow(sc.child, n)
                r.offer = { itemString = "item:" .. c.id, name = c.name }
                r:ClearAllPoints()
                r:SetPoint("TOPLEFT", sc.child, "TOPLEFT", 0, -(n - 1) * 19)
                r:SetPoint("RIGHT", sc.child, "RIGHT", -6, 0)
                r.icon:SetTexture(c.tex)
                r.cells.name:SetText("|cff9d9d9d" .. c.name .. " (random bonus)|r")
                PaintMarks(r, nil)
                r.cells.price:SetText(W.Money(c.price))
                r.cells.sell:SetText("|cff6b6b70-|r")
                r.cells.eff:SetText("|cff6b6b70-|r")
                r.cells.gain:SetText("|cff9d9d9d?|r")
                r.cells.value:SetText("|cff6b6b70live|r")
                r:Show()
            end
        end
    end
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
    local ls = W.Text(body, 11, C.dim); ls:SetPoint("LEFT", frame.priceDD, "RIGHT", 14, 0); ls:SetText("Sort")
    local SORTS = { value = "Score per gold", gain = "Biggest score", price = "Cheapest" }
    frame.sortDD = W.Dropdown(body, 110, function() return SORTS[ns.Settings().ahSort or "gain"] end, function()
        local items = {}
        for _, k in ipairs({ "value", "gain", "price" }) do
            items[#items + 1] = { text = SORTS[k], checked = (ns.Settings().ahSort or "gain") == k,
                func = function() ns.Settings().ahSort = k; Render() end }
        end
        return items
    end, "Order of the offers below. The slots above and \"Best value\" always compare score per gold.\n"
        .. "Marks in the list: SCORE = biggest score increase, VALUE = most score per gold.")
    frame.sortDD:SetPoint("LEFT", ls, "RIGHT", 6, 0)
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
    p.title = W.Text(p, 13)
    p.title:SetPoint("TOPLEFT", 10, -8)
    p.title:SetText("Best value")
    p.empty = W.Text(p, 11, C.dim)
    p.empty:SetPoint("TOPLEFT", 10, -32)
    p.bar = CreateFrame("Frame", nil, p)
    p.bar:SetPoint("BOTTOMLEFT", 10, 74)
    p.bar:SetPoint("BOTTOMRIGHT", -10, 74)
    p.bar:SetHeight(8)
    local track = p.bar:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    track:SetColorTexture(1, 1, 1, 0.16)
    p.segs = {}
    for i = 1, 7 do
        local t = p.bar:CreateTexture(nil, "ARTWORK")
        t:SetTexture(W.FLAT)
        p.segs[i] = t
    end
    p.sum = W.Text(p, 11, C.dim)
    p.sum:SetPoint("BOTTOMLEFT", 10, 56)
    p.shop = W.Button(p, "Shopping list at the AH", 160, 22, function()
        local ranked = Ranked()
        if #ranked == 0 then return end
        if not AHOpen() then ns.Print("Open the Auction House: this button then searches the upgrades one by one.") return end
        shopIndex = (shopIndex % #ranked) + 1
        local o = ranked[shopIndex]
        selected = o.slot
        AH.Search(o.name)
        Render()
    end, true)
    -- both buttons share the panel width, so they never stick out
    p.shop:SetPoint("BOTTOMLEFT", 10, 26)
    p.shop:SetPoint("BOTTOMRIGHT", p, "BOTTOM", -3, 26)
    frame.liveBtn = W.Button(p, "Check random bonus", 160, 22, function() AH.LiveCheck() end)
    frame.liveBtn:SetPoint("BOTTOMLEFT", p, "BOTTOM", 3, 26)
    frame.liveBtn:SetPoint("BOTTOMRIGHT", -10, 26)
    W.Tooltip(frame.liveBtn, "Check random bonus",
        "Items like \"... of the Bear\" only have stats with their bonus. With the Auction House open they are "
        .. "searched one by one and each variant is scored with its real stats (marked with *).")
    local hint = W.Text(p, 10, C.muted)
    hint:SetPoint("BOTTOMLEFT", 10, 8)
    hint:SetPoint("BOTTOMRIGHT", -10, 8)
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(false)
    hint:SetText("Effective = AH price minus vendor value · * = random bonus, checked live")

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
            GameTooltip:AddLine(live.checked and "Real variants from the Auction House, relative to the best suffix of each item."
                or "Estimate from your profile's weights. Check random bonus at the Auction House for real values.",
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
    sp:SetSize(460, 176)
    sp:SetPoint("CENTER", body, "CENTER", 0, 40)
    sp:SetFrameLevel(body:GetFrameLevel() + 30)
    sp:EnableMouse(true)
    frame.scan = sp
    sp.title = W.Text(sp, 16)
    sp.title:SetPoint("TOP", 0, -18)
    sp.title:SetJustifyH("CENTER")
    sp.text = W.Text(sp, 11, C.dim, "CENTER")
    sp.text:SetPoint("TOPLEFT", 24, -44)
    sp.text:SetPoint("TOPRIGHT", -24, -44)
    sp.text:SetWordWrap(true)
    sp.go = W.Button(sp, "Start scan", 240, 40, function() AH.Start() end, true)
    sp.go:SetPoint("BOTTOM", 0, 24)
    sp.go.label:SetFont(sp.go.label:GetFont(), 15, "")
    sp.track = CreateFrame("Frame", nil, sp, "BackdropTemplate")
    W.Backdrop(sp.track, C.field, C.border)
    sp.track:SetPoint("BOTTOMLEFT", 30, 52)
    sp.track:SetPoint("BOTTOMRIGHT", -30, 52)
    sp.track:SetHeight(16)
    sp.fill = sp.track:CreateTexture(nil, "ARTWORK")
    sp.fill:SetTexture(W.FLAT)
    sp.fill:SetPoint("TOPLEFT", 1, -1)
    sp.fill:SetPoint("BOTTOMLEFT", 1, 1)
    sp.pct = W.Text(sp, 20, nil, "CENTER")
    sp.pct:SetPoint("BOTTOM", sp.track, "TOP", 0, 10)
    sp.detail = W.Text(sp, 11, C.dim, "CENTER")
    sp.detail:SetPoint("TOP", sp.track, "BOTTOM", 0, -10)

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
        sp.title:SetText("Scanning the Auction House prices")
        sp.text:SetText("")
        sp.go:Hide()
        sp.track:Show(); sp.pct:Show(); sp.detail:Show()
        sp.fill:SetVertexColor(r, g, b, 1)
        local w = sp.track:GetWidth() - 2
        sp.fill:SetWidth(math.max(0.01, w * frac))
        sp.pct:SetText(("%d%%"):format(math.floor(frac * 100)))
        if state.round > 0 then
            sp.detail:SetText(("Loading item data from the server  ·  %d items left  ·  round %d")
                :format(total - math.max(0, done), state.round))
        else
            sp.detail:SetText(("%d / %d items scored"):format(math.min(math.max(0, done), total), total))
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
        sp.text:SetText("Scores every item in Naowh's Auction House prices for your profile and shows the best "
            .. "upgrades per gold. This takes a moment and costs some FPS while it runs.")
        sp.go:SetLabel("Start scan")
        sp.go:Show()
        sp:Show()
    elseif state.dirty then
        sp.title:SetText("The list is out of date")
        sp.text:SetText("Your gear, level, profile, max. price or the prices changed since the last scan.")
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
pcall(ev.RegisterEvent, ev, "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
ev:SetScript("OnEvent", function(_, event)
    if event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" then
        if live.current then LiveRead() end
        return
    end
    if event == "AUCTION_HOUSE_SHOW" or event == "AUCTION_HOUSE_CLOSED" then
        ahIsOpen = (event == "AUCTION_HOUSE_SHOW")
        shopIndex = 0
        if live.running and event == "AUCTION_HOUSE_CLOSED" then LiveStop("Auction House closed") end
        -- Naowh's own scan may have brought newer prices
        AH.MarkDirty()
        if frame and frame:IsVisible() then Render(true) end
        return
    end
    if event == "PLAYER_LEVEL_UP" then
        C_Timer.After(1, AH.MarkDirty)
        return
    end
    AH.MarkDirty()
end)
