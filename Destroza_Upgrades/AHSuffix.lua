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

-- "b12723" (bonus IDs, joined with ":"), "-" (the plain item) or a suffix ID
function SX.ItemString(id, suffix)
    if suffix == "-" then return "item:" .. id end
    local bonus = suffix:match("^b(.+)$")
    if bonus then
        local n = 1 + select(2, bonus:gsub(":", ""))
        return "item:" .. id .. ("::::::::::::%d:%s"):format(n, bonus)
    end
    return ("item:%d:0:0:0:0:0:%s"):format(id, suffix)
end

local function Keep(items, id, suffix, price)
    local t = items[id]
    if not t then t = {}; items[id] = t end
    if not t[suffix] or price < t[suffix] then t[suffix] = price end
end

-- bare: { [id] = price } of the plain items; read: what the scan held (for me
-- to look at when no variant was found)
local function Save(items, bare, read)
    for id, price in pairs(bare) do
        if items[id] then items[id]["-"] = price end
    end
    Store(true)[HouseKey()] = { time = time(), items = items, read = read }
    if ns.AH and ns.AH.MarkDirty then ns.AH.MarkDirty() end
end

-- WoW Forever keeps the suffix as a bonus ID behind the count in field 14:
--   item:15507::::::::23:1491::1:1:12723:...   Grunt's Bracers of the Gorilla
-- The older place is field 8: "item:id:enchant:gem:gem:gem:gem:suffix:unique". A negative suffix takes its
-- amounts from the unique ID, so that one stays with it.
local function SuffixOf(link)
    local str = link:match("item:[%-%d:]+")
    if not str then return nil end
    local f = { strsplit(":", str) }
    local suffix, unique = f[8], f[9] or ""
    if not suffix or suffix == "" or suffix == "0" then
        local n = tonumber(f[14]) or 0
        if n < 1 or n > 10 then return nil end
        local out = {}
        for i = 15, 14 + n do
            if f[i] and f[i] ~= "" then out[#out + 1] = f[i] end
        end
        return #out > 0 and "b" .. table.concat(out, ":") or nil
    end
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
    local price = math.floor(buyout / count)
    local read = job.read
    read.gear = read.gear + 1
    if suffix then
        read.suffix = read.suffix + 1
        Keep(job.items, id, suffix, price)
    else
        if not job.bare[id] or price < job.bare[id] then job.bare[id] = price end
        if #read < 3 then read[#read + 1] = link:match("item:[%-%d:]+") end
    end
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
    local items, bare, read = job.items, job.bare, job.read
    read.missing = #job.again
    job = nil
    self:Hide()
    Save(items, bare, read)
end)

local lastScan = -999
local function StartReading()
    local n = C_AuctionHouse.GetNumReplicateItems()
    if not n or n == 0 then return end
    lastScan = GetTime()
    job = { n = n, i = 0, round = 0, items = {}, bare = {}, again = {},
        read = { how = "fast", total = n, gear = 0, suffix = 0 } }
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
    local items, bare = {}, {}
    local read = { how = "pages", total = #rows, gear = 0, suffix = 0 }
    for _, r in ipairs(rows) do
        local key = r.itemKey
        local price = r.minPrice
        if key and price and price > 0 then
            if (key.itemSuffix or 0) == 0 then
                if whole and (not bare[key.itemID] or price < bare[key.itemID]) then bare[key.itemID] = price end
            else
                read.gear = read.gear + 1
                local link = C_AuctionHouse.GetItemKeySampleLink and C_AuctionHouse.GetItemKeySampleLink(key)
                local suffix = link and SuffixOf(link)
                if suffix then
                    read.suffix = read.suffix + 1
                    Keep(items, key.itemID, suffix, price)
                elseif #read < 3 then
                    read[#read + 1] = key.itemID .. "/" .. key.itemSuffix .. "/" .. (link and link:match("item:[%-%d:]+") or "no link")
                end
            end
        end
    end
    if whole then Save(items, bare, read) return end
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
