-- Destroza_Upgrades Integrations.lua
-- Upgrade arrows in other addons' loot browsers:
--   * AtlasLoot Forever: its item buttons (both columns), through the button
--     type's own Refresh / OnClear functions (AtlasLoot.Button:GetType("Item"));
--   * Naowh Forever Dungeon Journal: boss loot and faction reward rows, by
--     wrapping the "item" row kind's Set (the journal looks it up per row);
--   * Naowh Forever Professions: the recipe list (after Professions.List.Render),
--     judged by the item the recipe makes.
-- Nothing of theirs is replaced: their code runs first, the arrow is added on
-- top. Every hook is guarded, so an update of theirs can at worst cost the
-- arrows, never break their window.

local _, ns = ...

local function Safe(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then geterrorhandler()(err) end
end

-------------------------------------------------------------------------------
--  AtlasLoot
-------------------------------------------------------------------------------
local atlasHooked = false

local function AtlasLink(button)
    local id = button.ItemID
    if not id then return nil end
    local s = button.ItemString
    if type(s) == "string" and ns.ItemString(s) then return s end
    return "item:" .. id
end

local function AtlasPaint(button)
    if not button then return end
    local anchor = (button.type == "secButton") and button or button.icon
    ns.SetArrow(button, "atlas", AtlasLink(button), anchor)
end

local function HookAtlasLoot()
    if atlasHooked then return end
    local AL = _G.AtlasLoot
    local B = AL and AL.Button
    if not (B and B.GetType) then return end
    local ok, Item = pcall(B.GetType, B, "Item")   -- asserts when the type is missing
    if not (ok and type(Item) == "table" and type(Item.Refresh) == "function") then return end
    atlasHooked = true
    hooksecurefunc(Item, "Refresh", function(button) Safe(AtlasPaint, button) end)
    if type(Item.OnClear) == "function" then
        hooksecurefunc(Item, "OnClear", function(button)
            ns.SetArrow(button, "atlas", nil)
            if button and button.secButton then ns.SetArrow(button.secButton, "atlas", nil) end
        end)
    end
end

-------------------------------------------------------------------------------
--  Naowh Forever Dungeon Journal
-------------------------------------------------------------------------------
local naowhHooked = false

local function NaowhPaint(row, itemID)
    local J = _G.NaowhForever and _G.NaowhForever.Journal
    local link = itemID and not (J and J.NotYet and J.NotYet[itemID]) and ("item:" .. itemID) or nil
    ns.SetArrow(row.iconFrame or row, "journal", link)
end

local function HookNaowh()
    if naowhHooked then return end
    local J = _G.NaowhForever and _G.NaowhForever.Journal
    local Kinds = J and J.View and J.View.Kinds
    local kind = Kinds and rawget(Kinds, "item")
    if not (kind and type(kind.Set) == "function") then return end
    naowhHooked = true
    local Set = kind.Set
    kind.Set = function(row, itemID, ...)
        local height, waiting = Set(row, itemID, ...)
        Safe(NaowhPaint, row, itemID)
        return height, waiting
    end
end

-------------------------------------------------------------------------------
--  Naowh Forever Professions: the crafting window's recipe list
--  A small arrow beside the favorite star / bag markers when what the recipe
--  makes is an upgrade.
-------------------------------------------------------------------------------
local craftHooked = false

local function CraftOutput(entry)
    local P = _G.NaowhForever and _G.NaowhForever.Professions
    local R = P and P.Recipes
    if not (entry and R and R.OutputItem) then return nil end
    local spell = (entry.recipe and entry.recipe.recipeID) or (entry.unlearned and entry.unlearned.spell)
    if not spell then return nil end
    local ok, item = pcall(R.OutputItem, spell)
    return ok and item or nil
end

-- Naowh lines its markers up right to left from the profit text: favorite
-- star, queue, shopping list, bags, auctions -- and ends the recipe name left
-- of the last one shown. The arrow joins that row on the left.
local MARKERS = { "auction", "bag", "shopping", "queue", "fav" }
local TEXT_GAP, MARK_GAP = 6, 4

local function LeftmostMarker(row)
    for _, key in ipairs(MARKERS) do
        local m = row[key]
        if m and m:IsShown() then return m, true end
    end
    return row.profit, false
end

-- Naowh creates its rows once and reuses them: collect them only when their
-- number changes, not on every scroll step.
local craftRows, craftRowCount = {}, -1

local function CraftPaint()
    local win = _G.NaowhForeverProfessions
    local list = win and win.list
    if not list then return end
    local n = list:GetNumChildren()
    if n ~= craftRowCount then
        craftRowCount = n
        craftRows = { list:GetChildren() }
    end
    for _, row in ipairs(craftRows) do
        if row.icon and row.entry ~= nil and row.text and row.profit then
            local link, loc = nil, "craft"
            if row:IsShown() and not row.entry.cat then
                local spell = ns.EnchantRecipe and ns.EnchantRecipe(row.entry)
                if spell ~= nil then
                    -- an Enchanting recipe: compared with the enchant on your gear
                    loc = "enchant"
                    link = spell and ("enchant:" .. spell) or nil
                else
                    local item = CraftOutput(row.entry)
                    link = item and ("item:" .. item) or nil
                end
            end
            local anchor, marked = LeftmostMarker(row)
            ns.SetArrow(row, loc, link, anchor, "inline", function(last)
                row.text:SetPoint("RIGHT", last or anchor, "LEFT", (last or marked) and -MARK_GAP or -TEXT_GAP, 0)
            end)
        end
    end
end

local function HookCraft()
    if craftHooked then return end
    local P = _G.NaowhForever and _G.NaowhForever.Professions
    local List = P and P.List
    if not (List and type(List.Render) == "function") then return end
    craftHooked = true
    hooksecurefunc(List, "Render", function() Safe(CraftPaint) end)
    if ns.HookEnchantDetail then ns.HookEnchantDetail() end
end

-------------------------------------------------------------------------------
--  Baganator (bag replacement): two registrations through its public API
--    * a corner widget "Stat Weights" -- our own arrow in the profile color
--      (one arrow, or up to three small ones), chosen in Baganator's
--      settings under Icons -> corners;
--    * an upgrade plugin, so Baganator's own "Upgrade" icon can use our
--      scores as its source instead of Pawn.
--  Both answer nil while item data is still loading: Baganator asks again.
-------------------------------------------------------------------------------
local bagaHooked = false
local ARROW_TEX = "Interface\\AddOns\\" .. (ns.ID or "Destroza_Upgrades") .. "\\Media\\arrow"

local function BagaColor(id)
    local s = ns.Settings() or {}
    local mode = s.arrowColorMode or "profile"
    if mode == "accent" then
        return ns.Accent()
    elseif mode == "profile" and id then
        return ns.ProfileColor(id)
    end
    return s.arrowR or 0.15, s.arrowG or 1, s.arrowB or 0.15
end

local function BagaList(itemLink)
    local s = ns.Settings()
    if not (s and (s.arrowBags or s.arrowBank)) then return false end
    local str = ns.ItemString(itemLink)
    if not str then return false end
    return ns.UpgradeProfiles(str)
end

local function HookBaganator()
    if bagaHooked then return end
    local API = _G.Baganator and _G.Baganator.API
    if not API then return end
    bagaHooked = true

    if type(API.RegisterCornerWidget) == "function" then
        local ok, err = pcall(API.RegisterCornerWidget, "Stat Weights", "destrozastatweights_arrow",
            -- onUpdate(cornerFrame, details): true = show, false = hide, nil = not loaded yet
            function(frame, details)
                local list = BagaList(details and details.itemLink)
                if list == nil then return nil end
                if not list or #list == 0 then return false end
                local s = ns.Settings() or {}
                local n = (s.arrowMulti == "each") and math.min(#list, 3) or 1
                for i = 1, 3 do
                    local t = frame.texs[i]
                    if i <= n then
                        t:SetVertexColor(BagaColor(list[i].id))
                        t:Show()
                    else
                        t:Hide()
                    end
                end
                frame:SetWidth(n == 1 and 15 or (n * 10 + 2))
                for i = 1, 3 do frame.texs[i]:SetSize(n == 1 and 15 or 11, n == 1 and 15 or 11) end
                return true
            end,
            -- onInit(itemButton): the region Baganator places in the corner
            function(itemButton)
                local frame = CreateFrame("Frame", nil, itemButton)
                frame:SetSize(15, 15)
                frame.texs = {}
                for i = 1, 3 do
                    local t = frame:CreateTexture(nil, "OVERLAY", nil, 7)
                    t:SetTexture(ARROW_TEX)
                    t:SetSize(15, 15)
                    t:SetPoint("LEFT", frame, "LEFT", (i - 1) * 10, 0)
                    t:Hide()
                    frame.texs[i] = t
                end
                return frame
            end,
            { corner = "top_left", priority = 1 })
        if not ok then geterrorhandler()(err) end
    end

    if type(API.RegisterUpgradePlugin) == "function" then
        pcall(API.RegisterUpgradePlugin, "Destroza Upgrades", "destrozastatweights", function(itemLink)
            local list = BagaList(itemLink)
            if list == nil then return nil end
            return list ~= false and #list > 0
        end)
    end
end

-- Weights, profiles, equipment or settings changed: let Baganator repaint.
function ns.RefreshBaganator()
    local API = bagaHooked and _G.Baganator and _G.Baganator.API
    if API and type(API.RequestItemButtonsRefresh) == "function" then
        pcall(API.RequestItemButtonsRefresh)
    end
end

-------------------------------------------------------------------------------
--  Setup
-------------------------------------------------------------------------------
local function TryAll()
    HookAtlasLoot()
    HookNaowh()
    HookCraft()
    HookBaganator()
end

local prevAddonLoaded = ns.OnAddonLoaded
function ns.OnAddonLoaded(name)
    if prevAddonLoaded then prevAddonLoaded(name) end
    if name == "AtlasLootClassic" or name == "NaowhForever_DungeonJournal"
        or name == "NaowhForever_Professions" or name == "Baganator" then TryAll() end
end

local prevLogin = ns.OnLogin
function ns.OnLogin()
    if prevLogin then prevLogin() end
    TryAll()
end

-- Both load before us (OptionalDeps).
TryAll()

-------------------------------------------------------------------------------
-- /dupgrades trace: 10 seconds of what makes Naowh's profession window draw
-- itself again, and who asks the game for item data. Prints the top callers
-- and keeps them in DestrozaStatWeightsDB.renderTrace.
-------------------------------------------------------------------------------
local function Caller(stack)
    -- first line of the stack that is not this file and not Blizzard's
    for line in (stack or ""):gmatch("[^\n]+") do
        if not line:find("Destroza_Upgrades[/\\]Integrations") and not line:find("hooksecurefunc") and not line:find("%[C%]")
            and line:find("AddOns") then
            local file, num = line:match("AddOns[/\\]([^:]+):(%d+)")
            if file then return file .. ":" .. num end
        end
    end
    return "?"
end

local tracing, hooked = false, false
local renders, requests, events, items = {}, {}, {}, {}

local function Count(t, k) t[k] = (t[k] or 0) + 1 end

local function Top(t, n)
    local list = {}
    for k, v in pairs(t) do list[#list + 1] = { k, v } end
    table.sort(list, function(a, b) return a[2] > b[2] end)
    local out = {}
    for i = 1, math.min(n, #list) do out[i] = ("%dx %s"):format(list[i][2], list[i][1]) end
    return out
end

local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(_, event, id, ok)
    if not tracing then return end
    Count(events, event)
    if ok == false then Count(items, tostring(id) .. " (failed)") end
end)

local function Hook()
    if hooked then return end
    hooked = true
    local P = _G.NaowhForever and _G.NaowhForever.Professions
    for _, part in ipairs({ "Window", "List", "Detail" }) do
        local t = P and P[part]
        if t and type(t.Render) == "function" then
            hooksecurefunc(t, "Render", function()
                if tracing then Count(renders, part .. " <- " .. Caller(debugstack(3, 12, 0))) end
            end)
        end
    end
    hooksecurefunc(C_Item, "RequestLoadItemDataByID", function(id)
        if tracing then Count(requests, Caller(debugstack(3, 12, 0))); Count(items, tostring(id)) end
    end)
end

function ns.RenderTrace()
    if tracing then return end
    Hook()
    wipe(renders); wipe(requests); wipe(events); wipe(items)
    tracing = true
    ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    ev:RegisterEvent("ITEM_DATA_LOAD_RESULT")
    ns.Print("Trace runs 10 seconds - keep the profession window open.")
    C_Timer.After(10, function()
        tracing = false
        ev:UnregisterAllEvents()
        local out = { "Redraws:" }
        for _, l in ipairs(Top(renders, 6)) do out[#out + 1] = "  " .. l end
        out[#out + 1] = "Item requests by:"
        for _, l in ipairs(Top(requests, 6)) do out[#out + 1] = "  " .. l end
        out[#out + 1] = "Items:"
        for _, l in ipairs(Top(items, 6)) do out[#out + 1] = "  " .. l end
        out[#out + 1] = "Events:"
        for _, l in ipairs(Top(events, 3)) do out[#out + 1] = "  " .. l end
        for _, l in ipairs(out) do ns.Print(l) end
        if type(DestrozaStatWeightsDB) == "table" then DestrozaStatWeightsDB.renderTrace = out end
    end)
end
