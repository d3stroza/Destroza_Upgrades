-- Destroza_Upgrades AHSuffix.lua
-- Random-suffix items ("... of the Bear") and their prices, taken from the
-- Auction House scan that Naowh (or any other addon) runs anyway:
--   * fast scan (C_AuctionHouse.ReplicateItems): the game hands over every
--     auction with its full link. Right after it the same list is read once
--     more here, a few milliseconds per frame, for the suffix of each item.
--   * page by page scan: the browse list has the suffix in its item keys.
-- Nothing is ever searched or asked for by this file. Kept per Auction House
-- in DestrozaStatWeightsDB.ahSuffix: { time, items = { [id] = { [suffix] = price } } }.

local ADDON_NAME, ns = ...

local SX = {}
ns.AHSuffix = SX

local BUDGET_MS = 5
local MAX_AGE = 2 * 86400     -- older variants are likely sold
local LINK_ROUNDS = 5         -- links still loading: asked again this often

local GEAR = {}
for _, loc in ipairs({ "HEAD", "NECK", "SHOULDER", "CLOAK", "CHEST", "ROBE", "WRIST", "HAND", "WAIST", "LEGS", "FEET",
    "FINGER", "TRINKET", "WEAPON", "2HWEAPON", "WEAPONMAINHAND", "WEAPONOFFHAND", "SHIELD", "HOLDABLE", "RANGED",
    "RANGEDRIGHT", "THROWN", "RELIC" }) do GEAR["INVTYPE_" .. loc] = true end

local function HouseKey()
    local nf = _G.NaowhForever
    if nf and type(nf.AuctionHouseKey) == "function" then
        local ok, key = pcall(nf.AuctionHouseKey)
        if ok and type(key) == "string" then return key end
    end
    return (GetRealmName and GetRealmName() or "") .. "-" .. (UnitFactionGroup and UnitFactionGroup("player") or "")
end

local function Store(create)
    local db = DestrozaStatWeightsDB
    if type(db) ~= "table" then return nil end
    if create then db.ahSuffix = db.ahSuffix or {} end
    return db.ahSuffix
end

-- { [id] = { [suffix] = price } } and the time it was read; nil without a scan
-- of the last two days.
function SX.Data()
    local s = Store()
    local h = s and s[HouseKey()]
    if not (h and h.items and h.time) or time() - h.time > MAX_AGE then return nil end
    return h.items, h.time
end

function SX.ItemString(id, suffix)
    return ("item:%d:0:0:0:0:0:%s"):format(id, suffix)
end

local function Keep(items, id, suffix, price)
    local t = items[id]
    if not t then t = {}; items[id] = t end
    if not t[suffix] or price < t[suffix] then t[suffix] = price end
end

local function Save(items)
    Store(true)[HouseKey()] = { time = time(), items = items }
    if ns.AH and ns.AH.MarkDirty then ns.AH.MarkDirty() end
end

-- "item:id:enchant:gem:gem:gem:gem:suffix:unique". A negative suffix takes its
-- amounts from the unique ID, so that one stays with it.
local function SuffixOf(link)
    local suffix, unique = link:match("item:%-?%d+:%-?%d*:%-?%d*:%-?%d*:%-?%d*:%-?%d*:(%-?%d*):?(%-?%d*)")
    if not suffix or suffix == "" or suffix == "0" then return nil end
    if suffix:sub(1, 1) == "-" and unique ~= "" then return suffix .. ":" .. unique end
    return suffix
end
SX._SuffixOf = SuffixOf

-------------------------------------------------------------------------------
--  Fast scan
-------------------------------------------------------------------------------
local reader = CreateFrame("Frame")
reader:Hide()
local job

local function ReadOne(i)
    local _, _, count, _, _, _, _, _, _, buyout, _, _, _, _, _, _, id = C_AuctionHouse.GetReplicateItemInfo(i)
    if not (id and buyout and buyout > 0 and count and count > 0) then return end
    local _, _, _, loc = C_Item.GetItemInfoInstant(id)
    if not (loc and GEAR[loc]) then return end
    local link = C_AuctionHouse.GetReplicateItemLink(i)
    if not link then return "pending" end
    local suffix = SuffixOf(link)
    if suffix then Keep(job.items, id, suffix, math.floor(buyout / count)) end
end

reader:SetScript("OnUpdate", function(self)
    if not job then self:Hide() return end
    if job.wait and GetTime() < job.wait then return end
    job.wait = nil
    local start = debugprofilestop()
    while job.i < job.n do
        local i = job.list and job.list[job.i + 1] or job.i
        job.i = job.i + 1
        if ReadOne(i) == "pending" then job.again[#job.again + 1] = i end
        if debugprofilestop() - start > BUDGET_MS then return end
    end
    if #job.again > 0 and job.round < LINK_ROUNDS then
        job.round = job.round + 1
        job.list, job.n, job.i, job.again = job.again, #job.again, 0, {}
        job.wait = GetTime() + 1
        return
    end
    local items = job.items
    job = nil
    self:Hide()
    Save(items)
end)

local lastScan = -999
local function StartReading()
    local n = C_AuctionHouse.GetNumReplicateItems()
    if not n or n == 0 then return end
    lastScan = GetTime()
    job = { n = n, i = 0, round = 0, items = {}, again = {} }
    reader:Show()
end

-------------------------------------------------------------------------------
--  Page by page scan, and your own searches
-------------------------------------------------------------------------------
local function ReadBrowse()
    if job or not C_AuctionHouse.HasFullBrowseResults() then return end
    local rows = C_AuctionHouse.GetBrowseResults()
    if type(rows) ~= "table" then return end
    local nf = _G.NaowhForever
    local whole = nf and type(nf.AuctionScanBrowsed) == "function" and nf.AuctionScanBrowsed() or false
    local items = {}
    for _, r in ipairs(rows) do
        local key = r.itemKey
        if key and (key.itemSuffix or 0) ~= 0 and r.minPrice and r.minPrice > 0 then
            Keep(items, key.itemID, tostring(key.itemSuffix), r.minPrice)
        end
    end
    if whole then Save(items) return end
    -- a search of yours: only newer prices for what it showed, the date stays
    local have = SX.Data()
    if not have then return end
    for id, t in pairs(items) do
        have[id] = have[id] or {}
        for suffix, price in pairs(t) do have[id][suffix] = price end
    end
end

-------------------------------------------------------------------------------
--  Events: listens only while the Auction House is open
-------------------------------------------------------------------------------
local AH_EVENTS = { "REPLICATE_ITEM_LIST_UPDATE", "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" }
local ev = CreateFrame("Frame")
ev:RegisterEvent("AUCTION_HOUSE_SHOW")
ev:RegisterEvent("AUCTION_HOUSE_CLOSED")
ev:SetScript("OnEvent", function(self, event)
    if event == "AUCTION_HOUSE_SHOW" then
        for _, e in ipairs(AH_EVENTS) do pcall(self.RegisterEvent, self, e) end
    elseif event == "AUCTION_HOUSE_CLOSED" then
        for _, e in ipairs(AH_EVENTS) do pcall(self.UnregisterEvent, self, e) end
        -- half a house would drop what was not reached: keep the last full one
        job = nil
        reader:Hide()
    elseif event == "REPLICATE_ITEM_LIST_UPDATE" then
        -- the event repeats while item data loads; one scan is read once
        if job or GetTime() - lastScan < 60 then return end
        C_Timer.After(0.5, function() if not job then StartReading() end end)
    else
        ReadBrowse()
    end
end)

function SX.Reading() return job ~= nil end
