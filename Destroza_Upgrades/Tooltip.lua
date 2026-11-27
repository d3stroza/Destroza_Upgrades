-- Destroza_Upgrades Tooltip.lua
-- One line per active profile on every item tooltip: the item's score and,
-- for items not worn right now, the difference to what it would replace.

local _, ns = ...

-- Tooltips the player reads, by name (some are created late). Comparison
-- tooltips ("Equipped") are ShoppingTooltip1/2 and ItemRefShoppingTooltip1/2.
local TIP_NAMES = {
    GameTooltip = true,
    ItemRefTooltip = true,
    ShoppingTooltip1 = true,
    ShoppingTooltip2 = true,
    ItemRefShoppingTooltip1 = true,
    ItemRefShoppingTooltip2 = true,
}
local function IsOurTooltip(tt)
    if not (tt and tt.GetName) then return false end
    local name = tt:GetName()
    return name ~= nil and TIP_NAMES[name] == true
end

local function Fmt(v)
    return string.format("%.1f", v)
end

-- The lines for one item, cached: an item tooltip is refreshed several times
-- a second while you hover. The cache is emptied with the upgrade cache
-- (weights, priorities, equipment, level, settings).
local lineCache, lineCount = {}, 0
local EMPTY = {}

local function BuildLines(itemString)
    local s = ns.Settings()
    local info = ns.Parse(itemString)
    if info == nil then return nil end       -- still loading: try again next refresh
    if not info then return EMPTY end
    local equipped = ns.IsEquipped(itemString)
    local wearable = ns.CanWear(info)
    local out
    for _, id in ipairs(ns.ActiveProfiles()) do
        local p = ns.GetProfile(id)
        if p.tooltip then
            local score = ns.Score(id, itemString)
            if score == nil then return nil end
            if score then
                local right = "|cffffffff" .. Fmt(score) .. "|r"
                if s.tooltipDelta and not equipped and wearable then
                    local base = ns.Baseline(id, info)
                    if base == nil then return nil end
                    if type(base) == "number" then
                        local d = score - base
                        local col = (d > 1e-6 and "|cff20ff20+") or (d < -1e-6 and "|cffff4040") or "|cff9d9d9d"
                        right = right .. "  " .. col .. Fmt(d) .. "|r"
                    end
                end
                out = out or {}
                out[#out + 1] = ns.ProfileHex(id) .. p.name .. "|r"
                out[#out + 1] = right
            end
        end
    end
    return out or EMPTY
end

function ns.WipeTooltipLines() wipe(lineCache); lineCount = 0 end

-- The item on a tooltip. Comparison tooltips are filled by item GUID, and
-- GetItem can come back empty there, so fall back to the tooltip data.
local function LinkFromGUID(guid)
    if not guid or not (C_Item and C_Item.GetItemLinkByGUID) then return nil end
    local ok, link = pcall(C_Item.GetItemLinkByGUID, guid)
    return ok and link or nil
end

local function TooltipLink(tt)
    local ok, _, link = pcall(tt.GetItem, tt)
    if ok and link and link ~= "" then return link end
    if tt.GetTooltipData then
        local okData, data = pcall(tt.GetTooltipData, tt)
        if okData and type(data) == "table" then
            if data.hyperlink then return data.hyperlink end
            local fromGuid = LinkFromGUID(data.guid)
            if fromGuid then return fromGuid end
        end
    end
    local info = tt.processingInfo
    local args = info and info.getterArgs
    if info and info.getterName == "GetItemByGUID" and args then
        return LinkFromGUID(args[1])
    end
    return nil
end

-- True when our first line is already on the tooltip: the comparison
-- tooltips get a second pass (see Hook), and refreshes must not double up.
local function HasLines(tt, label)
    local name = tt:GetName()
    if not name then return false end
    for i = 2, tt:NumLines() do
        local fs = _G[name .. "TextLeft" .. i]
        if fs and fs:GetText() == label then return true end
    end
    return false
end

local function AddScores(tt, link)
    local s = ns.Settings()
    if not (s and s.tooltipScores) then return end
    link = link or TooltipLink(tt)
    local itemString = ns.ItemString(link)
    if not itemString then return end
    local lines = lineCache[itemString]
    if not lines then
        lines = BuildLines(itemString)
        if not lines then return end
        lineCount = lineCount + 1
        if lineCount > 500 then wipe(lineCache); lineCount = 0 end
        lineCache[itemString] = lines
    end
    if #lines == 0 or HasLines(tt, lines[1]) then return end
    for i = 1, #lines, 2 do tt:AddDoubleLine(lines[i], lines[i + 1]) end
    tt:Show()
end

local function SafeAdd(tt, link)
    local ok, err = pcall(AddScores, tt, link)
    if not ok then geterrorhandler()(err) end
end

-- The item a comparison tooltip shows, straight from the comparison manager.
local function ComparedLink(mgr, isPrimary)
    local ci = mgr.compareInfo
    if not ci then return nil end
    local item = isPrimary and ci.item or (ci.additionalItems and ci.additionalItems[1])
    if type(item) ~= "table" then return nil end
    return item.hyperlink or item.link or LinkFromGUID(item.guid)
end

local function Hook()
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt)
            if IsOurTooltip(tt) then SafeAdd(tt) end
        end)
    else
        GameTooltip:HookScript("OnTooltipSetItem", function(tt) SafeAdd(tt) end)
        ItemRefTooltip:HookScript("OnTooltipSetItem", function(tt) SafeAdd(tt) end)
    end
    -- Comparison ("Equipped") tooltips: the game fills them through the
    -- comparison manager, where the item post-call can miss them or find no
    -- item. Add the scores once the manager is done with each one.
    if TooltipComparisonManager and TooltipComparisonManager.SetItemTooltip then
        hooksecurefunc(TooltipComparisonManager, "SetItemTooltip", function(mgr, isPrimary)
            local tips = mgr.tooltip and mgr.tooltip.shoppingTooltips
            local tip = tips and tips[isPrimary and 1 or 2]
            if tip then
                SafeAdd(tip, ComparedLink(mgr, isPrimary) or TooltipLink(tip))
            end
        end)
    end
end

local prevLogin = ns.OnLogin
function ns.OnLogin()
    if prevLogin then prevLogin() end
    Hook()
end
