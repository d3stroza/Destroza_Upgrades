-- Destroza_Upgrades Tooltip.lua
-- One line per active profile on every item tooltip: the item's score and,
-- for items not worn right now, the difference to what it would replace.

local _, ns = ...

local TIPS = {}  -- tooltips we write into (resolved lazily: some load late)
local function IsOurTooltip(tt)
    if tt == GameTooltip or tt == ItemRefTooltip then return true end
    if tt == _G.ShoppingTooltip1 or tt == _G.ShoppingTooltip2 then return true end
    return TIPS[tt] == true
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

local function AddScores(tt)
    local s = ns.Settings()
    if not (s and s.tooltipScores) then return end
    local ok, _, link = pcall(tt.GetItem, tt)
    if not ok then return end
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
    if #lines == 0 then return end
    for i = 1, #lines, 2 do tt:AddDoubleLine(lines[i], lines[i + 1]) end
    tt:Show()
end

local function Hook()
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt)
            if IsOurTooltip(tt) then
                local ok, err = pcall(AddScores, tt)
                if not ok then geterrorhandler()(err) end
            end
        end)
    else
        GameTooltip:HookScript("OnTooltipSetItem", AddScores)
        ItemRefTooltip:HookScript("OnTooltipSetItem", AddScores)
    end
end

local prevLogin = ns.OnLogin
function ns.OnLogin()
    if prevLogin then prevLogin() end
    Hook()
end
