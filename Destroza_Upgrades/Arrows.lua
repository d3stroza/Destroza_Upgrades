-- Destroza_Upgrades Arrows.lua
-- Upgrade arrows wherever items are shown:
--   * EllesmereUI Bags: bags and bank (grid + list view), through EUI's public
--     overlay hook EUI_Bags.RegisterItemOverlayIcon;
--   * Blizzard's own bags, when EllesmereUI Bags is not loaded;
--   * quest rewards (quest log, quest giver, map quest details);
--   * merchants; loot window and Need/Greed rolls;
--   * the Auction House (browse results and the auctions of one item).
-- An arrow shows when ANY profile active on this character with "Upgrade
-- Arrows" on rates the item above what is equipped now.

local ADDON_NAME, ns = ...

local function Safe(fn, ...) local ok, err = pcall(fn, ...); if not ok then geterrorhandler()(err) end end

local ARROW_TEX = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\arrow"

-- host frame -> { texs = {...}, link (item string), loc, anchor, style, tries, sig }
local tracked = setmetatable({}, { __mode = "k" })

local LOC_SETTING = {
    bags = "arrowBags", bank = "arrowBank", quest = "arrowQuest",
    merchant = "arrowMerchant", loot = "arrowLoot", ah = "arrowAH",
    atlas = "arrowAtlas", journal = "arrowJournal", craft = "arrowCraft",
    enchant = "arrowEnchant",
}

local MAX_ARROWS = 3          -- "one arrow per profile": at most this many
local SMALL = 0.7             -- their size, relative to the single arrow

-- Color of the arrow for one upgrade profile, by the chosen color source.
local function ArrowColor(profileId)
    local s = ns.Settings() or {}
    local mode = s.arrowColorMode or "profile"
    if mode == "accent" then
        return ns.Accent()
    elseif mode == "profile" and profileId then
        return ns.ProfileColor(profileId)
    end
    return s.arrowR or 0.15, s.arrowG or 1, s.arrowB or 0.15
end

local function Tex(st, i)
    local t = st.texs[i]
    if not t then
        t = st.host:CreateTexture(nil, "OVERLAY", nil, 7)
        t:SetTexture(ARROW_TEX)
        t:Hide()
        st.texs[i] = t
    end
    return t
end

-- st.shown says whether any arrow texture is on screen. It is kept apart
-- from st.sig (the layout signature), because a refresh clears st.sig to force
-- a re-anchor: deciding "nothing shown" from st.sig left old arrows standing
-- after a refresh (1.18.3 fix: stale arrows on worse items and consumables).
local function HideAll(st)
    local was = st.inlineShown
    st.shownList = nil
    st.sig = nil
    st.inlineShown = nil
    if not st.shown then return end   -- nothing shown: nothing to do
    st.shown = nil
    for _, t in ipairs(st.texs) do t:Hide() end
    -- "inline": give the host's own layout its space back
    if was and st.onLayout then st.onLayout(nil) end
end

-- Shows the arrows for `list` (UpgradeProfiles result, best first).
local function Show(st, list)
    local s = ns.Settings() or {}
    local each = s.arrowMulti == "each"
    local n = each and math.min(#list, MAX_ARROWS) or 1
    local size = s.arrowSize or 16
    if st.style == "row" then size = math.min(size, 18) end
    if st.style == "small" or st.style == "inline" then size = math.min(size, 12) end
    if n > 1 then size = math.floor(size * SMALL + 0.5) end
    local pos = (st.style == "row") and "LEFT" or (s.arrowPos or "TOPLEFT")
    -- Re-anchor only when the layout changed (bags repaint a lot).
    local sig = n .. pos .. size .. tostring(st.anchor)
    if st.style == "inline" then
        -- In a row of markers: right-aligned to the left of `anchor`, one after
        -- another leftwards; the host's text then ends left of the last one.
        if st.sig ~= sig then
            st.sig = sig
            local prev = st.anchor or st.host
            for i = 1, n do
                local t = Tex(st, i)
                t:ClearAllPoints()
                t:SetPoint("RIGHT", prev, "LEFT", (i == 1) and -4 or -1, 0)
                t:SetSize(size, size)
                prev = t
            end
        end
        for i = 1, n do
            local t = Tex(st, i)
            t:SetVertexColor(ArrowColor(list[i] and list[i].id))
            t:Show()
        end
        for i = n + 1, #st.texs do st.texs[i]:Hide() end
        st.shown = true
        st.inlineShown = true
        if st.onLayout then st.onLayout(st.texs[n]) end
        return
    end
    if st.sig ~= sig then
        st.sig = sig
        local anchor = st.anchor or st.host
        local dir = pos:find("RIGHT") and -1 or 1
        local x0 = (st.style == "row") and 2 or dir
        local y0 = pos:find("TOP") and -1 or (pos:find("BOTTOM") and 1 or 0)
        for i = 1, n do
            local t = Tex(st, i)
            t:ClearAllPoints()
            t:SetPoint(pos, anchor, pos, x0 + dir * (i - 1) * (size - 2), y0)
            t:SetSize(size, size)
        end
    end
    for i = 1, n do
        local t = Tex(st, i)
        t:SetVertexColor(ArrowColor(list[i] and list[i].id))
        t:Show()
    end
    for i = n + 1, #st.texs do st.texs[i]:Hide() end
    st.shown = true
end

-- Items (or the equipment they are compared with) that are still loading
-- are asked again: every 0.5 s for the first 10 seconds, then every 3 s until
-- the answer is there. Before 1.20.3 the addon gave up after 10 seconds, and
-- an item whose data came late (long loading screen, equipment links after
-- login) never got its arrow, although its tooltip showed the upgrade.
local retryTimer
local function ScheduleRetry(slow)
    if retryTimer then return end
    retryTimer = C_Timer.NewTimer(slow and 3 or 0.5, function()
        retryTimer = nil
        for host, st in pairs(tracked) do
            if st.pending then ns.EvaluateArrow(host) end
        end
    end)
end

function ns.EvaluateArrow(host)
    local st = tracked[host]
    if not st then return end
    local s = ns.Settings()
    local on = s and s[LOC_SETTING[st.loc]]
    st.pending = nil
    if not on or not st.link then HideAll(st) return end
    local spell = st.link:match("^enchant:(%d+)$")
    local list
    if spell then
        list = ns.EnchantUpgradeProfiles and ns.EnchantUpgradeProfiles(tonumber(spell)) or {}
    else
        list = ns.UpgradeProfiles(st.link)
    end
    if list == nil then
        HideAll(st)
        st.tries = (st.tries or 0) + 1
        st.pending = true
        ScheduleRetry(st.tries >= 20)
        return
    end
    st.tries = 0
    if #list == 0 then HideAll(st) return end
    -- Same (cached) answer already on screen: bags repaint every slot on
    -- every bag update, and most slots did not change.
    if list == st.shownList and st.sig then return end
    Show(st, list)
    st.shownList = list
end

-- Puts (or clears, with link = nil) the arrow on a frame.
-- loc: "bags" | "bank" | "quest" | "merchant" | "loot" | "ah"
-- anchor: optional region the arrow is placed on (default: host)
-- style: nil (corner of an item icon), "row" (left edge of a list row),
--        "small" (small, in a corner) or "inline" (in a row of markers,
--        left of `anchor`; onLayout(lastArrowTexture | nil) lets the host
--        move its text next to the arrows, or back when they hide)
function ns.SetArrow(host, loc, link, anchor, style, onLayout)
    if not host then return end
    local st = tracked[host]
    if not st then
        if not link then return end
        st = { texs = {}, host = host }
        tracked[host] = st
    end
    -- "enchant:<spell>" (an Enchanting recipe) is kept as it is
    local s = (type(link) == "string" and link:match("^enchant:%d+$")) and link or ns.ItemString(link)
    if st.link ~= s then st.tries = 0 end
    if st.anchor ~= anchor or st.style ~= style then st.sig, st.shownList = nil, nil end
    st.link, st.loc, st.style, st.anchor = s, loc, style, anchor
    st.onLayout = onLayout
    -- the host redrew its own layout: an inline arrow has to claim it again
    if style == "inline" then st.inlineShown, st.shownList, st.sig = nil, nil, nil end
    ns.EvaluateArrow(host)
end

local function ClearLoc(loc)
    for _, st in pairs(tracked) do
        if st.loc == loc then st.link = nil; HideAll(st) end
    end
end

-- Re-evaluate the arrows on screen (profile, weights, colors, equipment).
-- Every host remembers its item, so nothing has to repaint the bags for this.
-- Hidden hosts are evaluated too: EUI Bags does not always repaint a slot when
-- the bag is opened again, and its arrow must not keep an outdated answer.
function ns.RefreshAllArrows()
    if ns.RequestBagScan then ns.RequestBagScan() end
    if ns.RefreshBaganator then ns.RefreshBaganator() end
    for host, st in pairs(tracked) do
        st.sig, st.shownList = nil, nil
        st.tries = 0
        ns.EvaluateArrow(host)
    end
end

local refreshTimer
function ns.RequestRefresh()
    if refreshTimer then return end
    refreshTimer = C_Timer.NewTimer(0.15, function()
        refreshTimer = nil
        ns.RefreshAllArrows()
    end)
end

-------------------------------------------------------------------------------
--  EllesmereUI Bags (bags + bank)
-------------------------------------------------------------------------------
local FIRST_BAG = (Enum and Enum.BagIndex and Enum.BagIndex.Backpack) or 0
local LAST_BAG = (Enum and Enum.BagIndex and (Enum.BagIndex.ReagentBag or Enum.BagIndex.Bag_4)) or NUM_BAG_SLOTS or 4

local euiBagsHooked = false
local function PaintEUIBagSlot(btn, data)
    local bag = data and data.bag
    local link = data and (data.itemLink or (data.info and data.info.hyperlink))
    local loc = (bag and bag >= FIRST_BAG and bag <= LAST_BAG) and "bags" or "bank"
    if not (data and data.info and data.info.itemID) then link = nil end
    ns.SetArrow(btn._textOverlay or btn, loc, link)
end

local function HookEUIBags()
    if euiBagsHooked then return true end
    local bags = _G.EUI_Bags
    if not (bags and type(bags.RegisterItemOverlayIcon) == "function") then return false end
    bags.RegisterItemOverlayIcon(ADDON_NAME, PaintEUIBagSlot)
    euiBagsHooked = true
    return true
end

-------------------------------------------------------------------------------
--  Blizzard bags (only when EllesmereUI Bags is not there)
-------------------------------------------------------------------------------
local blizzBagsHooked = false
local function UpdateBlizzContainer(frame)
    if euiBagsHooked or not frame.EnumerateValidItems then return end
    for _, button in frame:EnumerateValidItems() do
        local bag = button.GetBagID and button:GetBagID() or (button:GetParent() and button:GetParent():GetID())
        local slot = button:GetID()
        local link = bag and C_Container.GetContainerItemLink(bag, slot)
        local loc = (bag and bag >= FIRST_BAG and bag <= LAST_BAG) and "bags" or "bank"
        ns.SetArrow(button, loc, link)
    end
end

-- Older container frames: one button per slot, named ContainerFrameXItemY.
local function UpdateOldContainer(frame)
    if euiBagsHooked or not frame then return end
    local bag = frame:GetID()
    local name = frame:GetName()
    if not (bag and name) then return end
    for i = 1, (frame.size or 36) do
        local button = _G[name .. "Item" .. i]
        if button and button:IsShown() then
            local slot = button:GetID()
            local link = C_Container.GetContainerItemLink(bag, slot)
            local loc = (bag >= FIRST_BAG and bag <= LAST_BAG) and "bags" or "bank"
            ns.SetArrow(button, loc, link)
        end
    end
end

local function UpdateAnyContainer(frame)
    if frame and frame.EnumerateValidItems then UpdateBlizzContainer(frame) else UpdateOldContainer(frame) end
end

-- Hooked frames are remembered here, not as a field on Blizzard's frame
-- (writing into Blizzard's tables can taint the bags).
local hookedContainers = {}
local function HookContainer(f)
    if not f or hookedContainers[f] then return end
    hookedContainers[f] = true
    if f.UpdateItems then
        hooksecurefunc(f, "UpdateItems", function(self) Safe(UpdateAnyContainer, self) end)
    end
    -- a bag opened again repaints from its own cache: look once more on show
    f:HookScript("OnShow", function(self)
        C_Timer.After(0, function() Safe(UpdateAnyContainer, self) end)
    end)
end

-------------------------------------------------------------------------------
--  Blizzard bank (only when EllesmereUI Bags is not there)
--  Two layouts are covered, whichever this client has: the bank panel with
--  its item buttons (BankPanelItemButtonMixin) and the older bank frame
--  (BankFrameItemButton_Update). Bank bags open as container frames above.
-------------------------------------------------------------------------------
local function BankPanelPaint(button)
    if euiBagsHooked or not button then return end
    local bag = button.bankTabID or (button.GetBankTabID and button:GetBankTabID())
    local slot = button.containerSlotID or (button.GetContainerSlotID and button:GetContainerSlotID())
    local link = bag and slot and C_Container.GetContainerItemLink(bag, slot) or nil
    ns.SetArrow(button, "bank", link)
end

local function HookBlizzardBank()
    local mixin = _G.BankPanelItemButtonMixin
    if mixin and type(mixin.Refresh) == "function" then
        hooksecurefunc(mixin, "Refresh", function(button) Safe(BankPanelPaint, button) end)
    end
    if type(_G.BankFrameItemButton_Update) == "function" then
        hooksecurefunc("BankFrameItemButton_Update", function(button)
            if euiBagsHooked or not button or button.isBag then return end
            local parent = button:GetParent()
            local bag = parent and parent:GetID()
            if bag == 0 or bag == nil then bag = (Enum and Enum.BagIndex and Enum.BagIndex.Bank) or BANK_CONTAINER or -1 end
            local link = C_Container.GetContainerItemLink(bag, button:GetID())
            ns.SetArrow(button, "bank", link)
        end)
    end
end

-- Every bag frame Blizzard has, the combined bag first.
local function ContainerFrames()
    local out = {}
    if _G.ContainerFrameCombinedBags then out[#out + 1] = _G.ContainerFrameCombinedBags end
    for i = 1, (NUM_TOTAL_BAG_FRAMES or NUM_CONTAINER_FRAMES or 13) do
        local f = _G["ContainerFrame" .. i]
        if f then out[#out + 1] = f end
    end
    return out
end

-- Independent of how the client fills its bags: paint every open bag frame
-- after bag events and whenever a bag is opened. Works even when the
-- client's UpdateItems / ContainerFrame_Update differ from what the hooks
-- expect (1.20.4: no arrows at all in the standard bags).
local scanQueued = false
local function ScanBlizzardBags()
    scanQueued = false
    if euiBagsHooked then return end
    for _, f in ipairs(ContainerFrames()) do
        HookContainer(f)   -- frames created later (bag bought) get hooked too
        if f:IsShown() then Safe(UpdateAnyContainer, f) end
    end
end
local function RequestScan()
    if scanQueued or euiBagsHooked then return end
    scanQueued = true
    C_Timer.After(0.05, ScanBlizzardBags)
end
ns.RequestBagScan = RequestScan

local bagEvents = CreateFrame("Frame")
bagEvents:SetScript("OnEvent", function() RequestScan() end)

local function HookBlizzardBags()
    if blizzBagsHooked or euiBagsHooked then return end
    blizzBagsHooked = true
    for _, e in ipairs({ "BAG_UPDATE_DELAYED", "BAG_OPEN", "BAG_CONTAINER_UPDATE", "ITEM_LOCK_CHANGED",
                         "PLAYERBANKSLOTS_CHANGED", "BANKFRAME_OPENED", "PLAYER_EQUIPMENT_CHANGED" }) do
        pcall(bagEvents.RegisterEvent, bagEvents, e)
    end
    for _, name in ipairs({ "ToggleAllBags", "OpenAllBags", "ToggleBackpack", "OpenBackpack", "ToggleBag", "OpenBag" }) do
        if type(_G[name]) == "function" then hooksecurefunc(name, RequestScan) end
    end
    for _, f in ipairs(ContainerFrames()) do HookContainer(f) end
    -- old-style clients fill a container frame through this function
    if type(_G.ContainerFrame_Update) == "function" then
        hooksecurefunc("ContainerFrame_Update", function(frame) Safe(UpdateAnyContainer, frame) end)
    end
    Safe(HookBlizzardBank)
end

-------------------------------------------------------------------------------
--  Quest rewards
-------------------------------------------------------------------------------
local function PaintQuestRewards()
    ClearLoc("quest")
    local qif = _G.QuestInfoFrame
    local rf = qif and qif.rewardsFrame
    if not (rf and rf:IsVisible() and QuestInfo_GetRewardButton) then return end
    local isLog = qif.questLog
    local questID = C_QuestLog and C_QuestLog.GetSelectedQuest and C_QuestLog.GetSelectedQuest()
    local numChoices, numRewards
    if isLog then
        numChoices = GetNumQuestLogChoices(questID, false) or 0
        numRewards = GetNumQuestLogRewards(questID) or 0
    else
        numChoices = GetNumQuestChoices() or 0
        numRewards = GetNumQuestRewards() or 0
    end
    local function Link(kind, i)
        if isLog then return GetQuestLogItemLink(kind, i, questID) end
        return GetQuestItemLink(kind, i)
    end
    for i = 1, numChoices do
        local button = QuestInfo_GetRewardButton(rf, i)
        if button then ns.SetArrow(button, "quest", Link("choice", i), button.Icon) end
    end
    for i = 1, numRewards do
        local button = QuestInfo_GetRewardButton(rf, numChoices + i)
        if button then ns.SetArrow(button, "quest", Link("reward", i), button.Icon) end
    end
end

local function HookQuests()
    if type(QuestInfo_Display) ~= "function" then return end
    hooksecurefunc("QuestInfo_Display", function()
        C_Timer.After(0, function() pcall(PaintQuestRewards) end)
    end)
end

-------------------------------------------------------------------------------
--  Merchant
-------------------------------------------------------------------------------
local function PaintMerchant()
    local perPage = MERCHANT_ITEMS_PER_PAGE or 10
    local page = (MerchantFrame and MerchantFrame.page) or 1
    local num = GetMerchantNumItems and GetMerchantNumItems() or 0
    for i = 1, perPage do
        local button = _G["MerchantItem" .. i .. "ItemButton"]
        local index = (page - 1) * perPage + i
        local link = index <= num and GetMerchantItemLink(index) or nil
        if button then ns.SetArrow(button, "merchant", link) end
    end
end

local function HookMerchant()
    if type(MerchantFrame_UpdateMerchantInfo) == "function" then
        hooksecurefunc("MerchantFrame_UpdateMerchantInfo", function() pcall(PaintMerchant) end)
    end
    if type(MerchantFrame_UpdateBuybackInfo) == "function" then
        hooksecurefunc("MerchantFrame_UpdateBuybackInfo", function() ClearLoc("merchant") end)
    end
end

-- ScrollBox callbacks arrive as (owner, frame, elementData) from the event and
-- as (frame, elementData) from ForEachFrame: accept both.
local function FrameArgs(a, b, c)
    if type(a) == "table" and a.GetObjectType then return a, b end
    return b, c
end

-------------------------------------------------------------------------------
--  Loot window and rolls
-------------------------------------------------------------------------------
local function HookLoot()
    local lf = _G.LootFrame
    if lf and lf.ScrollBox and ScrollUtil and ScrollUtil.AddInitializedFrameCallback then
        ScrollUtil.AddInitializedFrameCallback(lf.ScrollBox, function(a, b, c)
            local frame, elementData = FrameArgs(a, b, c)
            if not frame then return end
            local slot = type(elementData) == "table" and elementData.slotIndex or nil
            local link = slot and GetLootSlotLink(slot) or nil
            local item = frame.Item or frame
            ns.SetArrow(item, "loot", link, item.icon or item.Icon)
        end, ns, true)
    elseif type(LootFrame_UpdateButton) == "function" then
        -- classic-style loot window
        hooksecurefunc("LootFrame_UpdateButton", function(index)
            local button = _G["LootButton" .. index]
            if not button then return end
            local slot = button.slot
            ns.SetArrow(button, "loot", slot and GetLootSlotLink(slot) or nil)
        end)
    end
    for i = 1, (NUM_GROUP_LOOT_FRAMES or 4) do
        local f = _G["GroupLootFrame" .. i]
        if f then
            f:HookScript("OnShow", function(self)
                local link = self.rollID and GetLootRollItemLink(self.rollID)
                ns.SetArrow(self.IconFrame or self, "loot", link)
            end)
        end
    end
    -- EllesmereUI's Loot Roll Frame (EllesmereUIQoL) shows one list in place of
    -- Blizzard's popups, so the GroupLootFrame hooks above never fire there.
    -- Its rows are local to it: after every roll event walk the list's rows
    -- (each has .data with the roll and .icon) and put the arrow on the icon;
    -- a row that went back to its pool loses its arrow.
    local function PaintEUIRolls()
        local list = _G.EllesmereUILootRolls
        if not list then return end
        for _, r in ipairs({ list:GetChildren() }) do
            if r.icon then
                local d = r.data
                local link = (r:IsShown() and type(d) == "table" and d.rollID and d.link) or nil
                ns.SetArrow(r.icon, "loot", link)
            end
        end
    end
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("START_LOOT_ROLL")
    ev:RegisterEvent("CANCEL_LOOT_ROLL")
    ev:SetScript("OnEvent", function()
        -- EllesmereUI builds its row on the same event: look right after it
        C_Timer.After(0.1, function() Safe(PaintEUIRolls) end)
        C_Timer.After(1.5, function() Safe(PaintEUIRolls) end)
    end)
end

-------------------------------------------------------------------------------
--  Auction House (Blizzard_AuctionHouseUI, load on demand)
-------------------------------------------------------------------------------
local function ItemKeyLink(itemKey)
    if type(itemKey) ~= "table" or not itemKey.itemID then return nil end
    if itemKey.battlePetSpeciesID and itemKey.battlePetSpeciesID > 0 then return nil end
    if itemKey.itemSuffix and itemKey.itemSuffix ~= 0 then
        return ("item:%d::::::%d"):format(itemKey.itemID, itemKey.itemSuffix)
    end
    return "item:" .. itemKey.itemID
end

local function HookItemList(list)
    if not (list and list.ScrollBox and ScrollUtil and ScrollUtil.AddInitializedFrameCallback) then return end
    -- Walking the existing rows needs the list's view; right after the AH
    -- addon loads it isn't set up yet (ScrollBox.lua:595 error).
    local box = list.ScrollBox
    local hasView = box.GetView and box:GetView() ~= nil
    ScrollUtil.AddInitializedFrameCallback(box, function(a, b, c)
        local row, elementData = FrameArgs(a, b, c)
        if not row then return end
        local rd = row.rowData
        if rd == nil and type(elementData) == "table" then rd = elementData end
        if rd == nil and type(elementData) == "number" and list.getEntry then
            local ok, e = pcall(list.getEntry, elementData)
            if ok then rd = e end
        end
        local link
        if type(rd) == "table" then link = rd.itemLink or ItemKeyLink(rd.itemKey) end
        ns.SetArrow(row, "ah", link, nil, "row")
    end, ns, hasView)
end

local ahHooked = false
local function HookAuctionHouse()
    if ahHooked then return end
    local f = _G.AuctionHouseFrame
    if not f then return end
    -- Hook once the window is open: its lists are set up by then.
    if not f:IsShown() then
        if not f.euiswWaiting then
            f.euiswWaiting = true
            f:HookScript("OnShow", function() Safe(HookAuctionHouse) end)
        end
        return
    end
    ahHooked = true
    HookItemList(f.BrowseResultsFrame and f.BrowseResultsFrame.ItemList)
    HookItemList(f.ItemBuyFrame and f.ItemBuyFrame.ItemList)
end

-------------------------------------------------------------------------------
--  Setup
-------------------------------------------------------------------------------
local setupDone = false
function ns.SetupArrows()
    if setupDone then return end
    setupDone = true
    if not HookEUIBags() then Safe(HookBlizzardBags) end
    Safe(HookQuests)
    Safe(HookMerchant)
    Safe(HookLoot)
    if C_AddOns and C_AddOns.IsAddOnLoaded("Blizzard_AuctionHouseUI") then Safe(HookAuctionHouse) end
end

local prevAddonLoaded = ns.OnAddonLoaded
function ns.OnAddonLoaded(name)
    if prevAddonLoaded then prevAddonLoaded(name) end
    if name == "Blizzard_AuctionHouseUI" then Safe(HookAuctionHouse) end
    if name == "EllesmereUIBags" then HookEUIBags() end
end

local prevLogin = ns.OnLogin
function ns.OnLogin()
    if prevLogin then prevLogin() end
    ns.SetupArrows()
end

-- EllesmereUI Bags loads before us (OptionalDeps): hook it right away, so the
-- very first bag paint already carries our arrows.
HookEUIBags()
