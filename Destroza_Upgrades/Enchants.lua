-- Destroza_Upgrades Enchants.lua
-- Upgrade arrows for Enchanting recipes in Naowh Forever's profession window.
-- An enchant is an upgrade for a profile when it is worth more than the
-- enchant that sits on that slot right now (no enchant counts as 0).
--   * which slot: Naowh's own table P.EnchantSlots (item class, inventory
--     types, subclasses per recipe);
--   * what the new enchant gives: read from the recipe's spell description;
--   * what the current one gives: your equipped item scored with its enchant
--     minus the same item without it.
-- Nothing here runs until the profession window draws an Enchanting recipe.

local _, ns = ...

local NONE = {}
local band = bit and bit.band

-- inventory type number of an equip location (bit index in Naowh's masks)
local INVTYPE = {
    INVTYPE_HEAD = 1, INVTYPE_NECK = 2, INVTYPE_SHOULDER = 3, INVTYPE_BODY = 4, INVTYPE_CHEST = 5,
    INVTYPE_WAIST = 6, INVTYPE_LEGS = 7, INVTYPE_FEET = 8, INVTYPE_WRIST = 9, INVTYPE_HAND = 10,
    INVTYPE_FINGER = 11, INVTYPE_TRINKET = 12, INVTYPE_WEAPON = 13, INVTYPE_SHIELD = 14,
    INVTYPE_RANGED = 15, INVTYPE_CLOAK = 16, INVTYPE_2HWEAPON = 17, INVTYPE_TABARD = 19,
    INVTYPE_ROBE = 20, INVTYPE_WEAPONMAINHAND = 21, INVTYPE_WEAPONOFFHAND = 22, INVTYPE_HOLDABLE = 23,
    INVTYPE_RANGEDRIGHT = 26,
}
-- equipment slots that can carry an armor / weapon enchant
local ARMOR_SLOTS = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 15, 17 }
local WEAPON_SLOTS = { 16, 17 }
local SLOT_NAME = {
    [1] = "Head", [2] = "Neck", [3] = "Shoulder", [5] = "Chest", [6] = "Waist", [7] = "Legs", [8] = "Feet",
    [9] = "Wrist", [10] = "Hands", [15] = "Back", [16] = "Main Hand", [17] = "Off Hand",
}

local function Bit(mask, n)
    if not mask or mask == 0 then return true end   -- 0: no restriction
    if not n or n < 0 or not band then return false end
    return band(mask, 2 ^ n) ~= 0
end

local function SlotData(spell)
    local nf = _G.NaowhForever
    local t = nf and nf.Professions and nf.Professions.EnchantSlots
    return t and t[spell]
end

-------------------------------------------------------------------------------
--  Which recipes get an arrow: your own, and the unlearned ones you can learn
--  right now ("Learnable now").
-------------------------------------------------------------------------------
-- spell number, false (an enchant, but not shown), or nil (not an enchant)
-- Whether an unlearned recipe can be learned now, asked of Naowh once per
-- recipe and kept until skills or recipes change (or 60 s pass): asking on
-- every redraw of Naowh's list made it request missing reagent items again
-- and again, and every answer redrew the list (the window kept flickering).
local readyCache, readyAt = {}, 0
local READY_KEEP = 60
local readyEv = CreateFrame("Frame")
for _, e in ipairs({ "NEW_RECIPE_LEARNED", "SKILL_LINES_CHANGED", "TRADE_SKILL_SHOW", "TRAINER_CLOSED" }) do
    pcall(readyEv.RegisterEvent, readyEv, e)
end
readyEv:SetScript("OnEvent", function() wipe(readyCache) end)

function ns.EnchantRecipe(entry)
    if not entry then return nil end
    local spell = (entry.recipe and entry.recipe.recipeID) or (entry.unlearned and entry.unlearned.spell)
    if not spell or not SlotData(spell) then return nil end
    if entry.recipe then return spell end
    if GetTime() - readyAt > READY_KEEP then wipe(readyCache); readyAt = GetTime() end
    local ready = readyCache[spell]
    if ready == nil then
        local nf = _G.NaowhForever
        local rf = nf and nf.RecipeFinder
        local ok, status = pcall(function() return rf and rf.Status(entry.unlearned) end)
        ready = (ok and status == "ready") and true or false
        readyCache[spell] = ready
    end
    return ready and spell or false
end

-------------------------------------------------------------------------------
--  What an enchant gives, from its description
-------------------------------------------------------------------------------
local PRIMARY = {
    strength = "Strength", agility = "Agility", stamina = "Stamina", intellect = "Intellect",
    spirit = "Spirit", armor = "Armor", defense = "Defense", ["attack power"] = "Attack Power",
}
local SCHOOLS = { "fire", "frost", "nature", "shadow", "arcane" }
local function Cap(s) return (s:gsub("^%l", string.upper)) end

-- English description -> item-tooltip style lines the normal parser knows.
local function DescLines(desc)
    local d = desc:lower()
    local out, seen, got = {}, {}, {}
    local function Add(line)
        if seen[line] then return end
        seen[line] = true
        out[#out + 1] = line
    end
    -- chance-on-hit and temporary effects (Crusader, Fiery, ...) have no
    -- stat value: not rated
    if d:find("often") or d:find("occasionally") or d:find("for %d+ sec") or d:find("chance on")
        or d:find("when struck") or d:find("on hit") then return out end

    local n = d:match("all stats by (%d+)") or d:match("(%d+) to all stats")
    if n then Add("+" .. n .. " All Stats") end
    n = d:match("all resistances by (%d+)") or d:match("(%d+) to all resistances")
        or d:match("(%d+) additional points? of resistance to all")
    if n then Add("+" .. n .. " All Resistances") end
    for _, sc in ipairs(SCHOOLS) do
        n = d:match(sc .. " resistance by (%d+)") or d:match("(%d+) " .. sc .. " resistance")
        if n then Add("+" .. n .. " " .. Cap(sc) .. " Resistance") end
    end
    n = d:match("(%d+) additional armor") or d:match("armor value by (%d+)")
    if n then Add("+" .. n .. " Armor"); got.armor = true end

    local mp5 = d:match("(%d+) mana every 5") or d:match("(%d+) mana per 5")
    local hp5 = d:match("(%d+) health every 5") or d:match("(%d+) health per 5")
    if mp5 then Add("+" .. mp5 .. " Mana every 5 sec") end
    if hp5 then Add("+" .. hp5 .. " Health per 5 sec") end
    if not mp5 then
        n = d:match("%+(%d+) mana") or d:match("(%d+) additional mana") or d:match("mana by (%d+)")
        if n then Add("+" .. n .. " Mana") end
    end
    if not hp5 then
        n = d:match("%+(%d+) health") or d:match("(%d+) additional health") or d:match("health by (%d+)")
        if n then Add("+" .. n .. " Health") end
    end

    n = d:match("(%d+) additional points? of damage") or d:match("(%d+) additional damage")
        or d:match("weapon damage by (%d+)")
    -- "... to Beasts", "... against Elementals": only against one kind - not rated
    if n and (d:find("against", 1, true) or d:find("damage to %a+s%.")) then n = nil end
    if n then Add("+" .. n .. " Weapon Damage") end

    -- "healing by up to 11 and spell damage by up to 4", "add up to 55 points of
    -- healing to healing spells and up to 19 points of damage"
    local h2, s2 = d:match("healing[%a ]- by up to (%d+) and[%a ]- damage[%a ]- by up to (%d+)")
    if not h2 then h2, s2 = d:match("up to (%d+) points of healing[%a ]- and up to (%d+) points of damage") end
    if h2 then
        Add("+" .. h2 .. " Healing Spells and +" .. s2 .. " Damage Spells")
        return out
    end
    local healing = d:match("healing[%a ]- by up to (%d+)")
    local spell = d:match("spell damage[%a ]- by up to (%d+)") or d:match("damage and healing[%a ]- by up to (%d+)")
    if spell then Add("+" .. spell .. " Spell Damage")
    elseif healing then Add("+" .. healing .. " Healing") end

    n = d:match("chance to hit[%a ]- by (%d+)%%")
    if n then Add("Equip: Improves your chance to hit by " .. n .. "%.") end
    n = d:match("critical strike[%a ]- by (%d+)%%")
    if n then Add("Equip: Improves your chance to get a critical strike by " .. n .. "%.") end
    n = d:match("attack speed by (%d+)%%")
    if n then Add("Equip: Increases your attack speed by " .. n .. "%.") end
    n = d:match("chance to block[%a ]- by (%d+)%%")
    if n then Add("Equip: Increases your chance to block attacks with a shield by " .. n .. "%.") end
    n = d:match("chance to dodge[%a ]- by (%d+)%%")
    if n then Add("Equip: Increases your chance to dodge an attack by " .. n .. "%.") end
    n = d:match("block value[%a ]- by (%d+)")
    if n then Add("Equip: Increases the block value of your shield by " .. n .. ".") end

    -- "increase Strength by 7", "increase ranged attack power by 24", ...
    for name, num in d:gmatch("increases? ([%a ]-) by (%d+)") do
        name = name:gsub("^your ", ""):gsub("^the ", ""):gsub("^its wearer's ", "")
        if name == "ranged attack power" then
            Add("Equip: +" .. num .. " Ranged Attack Power.")
            got["ranged attack power"] = true
        elseif PRIMARY[name] then
            Add("+" .. num .. " " .. PRIMARY[name])
            got[name] = true
        end
    end
    n = not got["ranged attack power"] and d:match("%+(%d+) ranged attack power")
    if n then Add("Equip: +" .. n .. " Ranged Attack Power."); got["ranged attack power"] = true end
    -- older wordings: "increases the wearer's Agility by 3", "the Stamina of the
    -- wearer by 2", "add 5 to Intellect", "add 9 to intellect and 5 to spirit",
    -- "defense skill of the wearer is increased by 3", "add 65 Spell Power"
    for key, stat in pairs(PRIMARY) do
        if not got[key] then
            n = d:match("wearer's " .. key .. " by (%d+)") or d:match("bearer's " .. key .. " by (%d+)")
                or d:match(key .. " of the wearer by (%d+)") or d:match(key .. " of the bearer by (%d+)")
                or d:match("add (%d+) to " .. key .. "%f[%A]") or d:match("and (%d+) to " .. key .. "%f[%A]")
                or d:match(key .. " skill[%a ]- by (%d+)") or d:match(key .. " skill of the wearer is increased by (%d+)")
            if n then Add("+" .. n .. " " .. stat); got[key] = true end
        end
    end
    if not got.armor then
        n = d:match("its armor by (%d+)") or d:match("increase armor by (%d+)")
        if n then Add("+" .. n .. " Armor"); got.armor = true end
    end
    n = d:match("resistance to all schools of magic by (%d+)")
    if n then Add("+" .. n .. " All Resistances") end
    for _, sc in ipairs(SCHOOLS) do
        n = d:match("resistance to " .. sc .. " by (%d+)")
        if n then Add("+" .. n .. " " .. Cap(sc) .. " Resistance") end
        n = d:match(sc .. " damage by up to (%d+)")
        if n then Add("Equip: Increases damage done by " .. Cap(sc) .. " spells and effects by up to " .. n .. ".") end
    end
    n = d:match("holy damage by up to (%d+)")
    if n then Add("Equip: Increases damage done by Holy spells and effects by up to " .. n .. ".") end
    n = d:match("frost damage when casting frost spells")
        and d:match("up to (%d+) additional frost damage")
    if n then Add("Equip: Increases damage done by Frost spells and effects by up to " .. n .. ".") end
    n = d:match("add (%d+) to spell power") or d:match("add (%d+) spell power") or d:match("add up to (%d+) damage to spells")
    if n then Add("+" .. n .. " Spell Damage") end
    n = d:match("do %+(%d+) damage")
    if n and not d:find("against", 1, true) and not d:find(" to %a+s%.") then Add("+" .. n .. " Weapon Damage") end
    n = d:match("(%d+)%% chance to dodge")
    if n then Add("Equip: Increases your chance to dodge an attack by " .. n .. "%.") end
    n = d:match("(%d+)%% critical strike chance")
    if n then Add("Equip: Improves your chance to get a critical strike by " .. n .. "%.") end
    n = d:match("%+(%d+)%% attack and casting speed")
    if n then Add("Equip: Increases your attack speed by " .. n .. "%.") end
    -- "give +3 Stamina", "+30 Armor", "+5 Defense" (shield, bracer, cloak ...)
    for key, stat in pairs(PRIMARY) do
        if not got[key] then
            n = d:match("%+(%d+) " .. key .. "%f[%A]") or d:match("give (%d+) " .. key .. "%f[%A]")
            if n and not (key == "attack power" and d:find("ranged attack power", 1, true)) then
                Add("+" .. n .. " " .. stat)
            end
        end
    end
    -- "+2% block", "+1% critical strike", "+1% dodge", "+1% hit"
    for num, what in d:gmatch("%+(%d+)%% ([%a ]+)") do
        if what:find("^block") or what:find("^chance to block") then
            Add("Equip: Increases your chance to block attacks with a shield by " .. num .. "%.")
        elseif what:find("^dodge") then
            Add("Equip: Increases your chance to dodge an attack by " .. num .. "%.")
        elseif what:find("^parry") then
            Add("Equip: Increases your chance to parry an attack by " .. num .. "%.")
        elseif what:find("^critical") or what:find("^crit") then
            Add("Equip: Improves your chance to get a critical strike by " .. num .. "%.")
        elseif what:find("^hit") or what:find("^to hit") then
            Add("Equip: Improves your chance to hit by " .. num .. "%.")
        end
    end
    return out
end

-- /dupgrades enchantdump: every enchant's name, text and what we read from it,
-- into the SavedVariables (DestrozaStatWeightsDB.enchantDump) - written on
-- /reload or logout. Used to check which wordings are not rated yet.
function ns.DumpEnchants()
    local nf = _G.NaowhForever
    local slots = nf and nf.Professions and nf.Professions.EnchantSlots
    if not slots then ns.Print("Naowh's enchant list is not loaded.") return end
    DestrozaStatWeightsDB.enchantDump = {}
    local out, total, waiting = DestrozaStatWeightsDB.enchantDump, 0, 0
    local function Store(spell)
        local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spell) or (GetSpellInfo and GetSpellInfo(spell))
        local desc = C_Spell and C_Spell.GetSpellDescription and C_Spell.GetSpellDescription(spell)
        if (not desc or desc == "") and GetSpellDescription then desc = GetSpellDescription(spell) end
        if not desc or desc == "" then return false end
        out[spell] = { name = name, desc = desc, read = table.concat(DescLines(desc), " | ") }
        return true
    end
    for spell in pairs(slots) do
        total = total + 1
        if not Store(spell) then
            waiting = waiting + 1
            pcall(function()
                Spell:CreateFromSpellID(spell):ContinueOnSpellLoad(function() Store(spell) end)
            end)
        end
    end
    ns.Print(("Enchant dump: %d enchants, %d still loading. Wait a few seconds, then /reload."):format(total, waiting))
end

-- The proc entry of a recipe (Scoring.lua), nil for plain enchants.
function ns.EnchantProc(spell)
    local eff = ns.ENCHANT_EFFECT and ns.ENCHANT_EFFECT[spell]
    return eff and ns.ENCHANT_PROCS[eff]
end

local descStats = {}      -- spell -> stats table (may be empty: not rated)
local loadAsked = {}

-- stats table, or nil while the spell text is still loading
local function EnchantStats(spell)
    local c = descStats[spell]
    if c then return c end
    local proc = ns.EnchantProc(spell)
    if proc then
        ns.UpdateProcHealth()
        descStats[spell] = (proc.mana and not ns.HasMana()) and {} or proc.stats
        return descStats[spell]
    end
    local desc = C_Spell and C_Spell.GetSpellDescription and C_Spell.GetSpellDescription(spell)
    if (not desc or desc == "") and GetSpellDescription then desc = GetSpellDescription(spell) end
    if not desc or desc == "" then
        if not loadAsked[spell] and Spell and Spell.CreateFromSpellID then
            loadAsked[spell] = true
            pcall(function()
                Spell:CreateFromSpellID(spell):ContinueOnSpellLoad(function()
                    if ns.RequestRefresh then ns.RequestRefresh() end
                end)
            end)
        end
        return nil
    end
    local stats = {}
    for _, line in ipairs(DescLines(desc)) do ns._ParseLine(line, stats) end
    -- same leftovers as on items: Health as Stamina, Mana as Intellect
    ns.HealthManaToStats(stats)
    descStats[spell] = stats
    return stats
end

-------------------------------------------------------------------------------
--  Comparison with the gear you wear
-------------------------------------------------------------------------------
-- Equipped slots this enchant can go on: { { slot, with, bare, info } }, or
-- nil while equipment data is still loading.
local function Targets(spell)
    local data = SlotData(spell)
    if not data then return NONE end
    local cls, invMask, subMask = data[1], data[2], data[3]
    local slots = (cls == 2) and WEAPON_SLOTS or ARMOR_SLOTS
    local out = {}
    for _, slot in ipairs(slots) do
        local link = GetInventoryItemLink("player", slot)
        if not link and GetInventoryItemID("player", slot) then return nil end
        if link then
            local _, _, _, equipLoc, _, classID, subclassID = C_Item.GetItemInfoInstant(link)
            if classID == cls and Bit(invMask, INVTYPE[equipLoc]) and Bit(subMask, subclassID) then
                local bare = ns.ItemString(link)
                local with = ns.BuildItemString(link, true)
                if bare and with then out[#out + 1] = { slot = slot, bare = bare, with = with } end
            end
        end
    end
    return out
end

-- The enchant's stats for one target item: flat weapon damage becomes DPS on
-- the same stats that item's own DPS counts for.
local function StatsFor(stats, target)
    if not stats._wdmg and not stats._dpsAdd then return stats end
    local info = ns.Parse(target.bare)
    local out = {}
    for k, v in pairs(stats) do if k ~= "_wdmg" and k ~= "_dpsAdd" then out[k] = v end end
    local speed = info and info.stats and info.stats.Speed
    if speed and speed > 0 then
        local dps = (stats._wdmg or 0) / speed + (stats._dpsAdd or 0)
        for k in pairs(info.stats) do
            if k:find("Dps$") then out[k] = (out[k] or 0) + dps end
        end
    end
    return out
end

local compareCache = {}   -- spell -> rows | false

-- { { id, new, cur, slot, up, gain }, ... } for every active profile, or
-- nil while data is loading. rows.unrated: the enchant has no stat value;
-- rows.noTarget: nothing equipped that takes it.
local function Compare(spell)
    local c = compareCache[spell]
    if c ~= nil then return c or nil end
    local stats = EnchantStats(spell)
    if not stats then return nil end
    local targets = Targets(spell)
    if not targets then return nil end
    local rows = {}
    if not next(stats) then rows.unrated = true end
    if #targets == 0 then rows.noTarget = true end
    local pending = false
    for _, id in ipairs(ns.ActiveProfiles()) do
        local best
        for _, t in ipairs(targets) do
            local with, bare = ns.Score(id, t.with), ns.Score(id, t.bare)
            if with == nil or bare == nil then
                pending = true
            elseif with and bare then
                local cur = with - bare
                local new = ns.ScoreStats(id, StatsFor(stats, t))
                if new then
                    local gain = new - cur
                    if not best or gain > best.gain then
                        best = { id = id, new = new, cur = cur, slot = t.slot, gain = gain }
                    end
                end
            end
        end
        if best then
            best.up = best.new > 0 and best.gain > 1e-6
            best.rel = best.cur > 0 and (best.gain / best.cur) or math.huge
            rows[#rows + 1] = best
        end
    end
    if pending then return nil end
    compareCache[spell] = rows
    return rows
end

local upCache = {}
-- Arrow profiles, same shape as ns.UpgradeProfiles: best first.
function ns.EnchantUpgradeProfiles(spell)
    local c = upCache[spell]
    if c then return c end
    local rows = Compare(spell)
    if not rows then return nil end
    local out = {}
    for i, r in ipairs(rows) do
        local p = ns.GetProfile(r.id)
        if r.up and p and p.arrow then
            out[#out + 1] = { id = r.id, gain = r.rel, prio = ns.Priority(r.id), order = i }
        end
    end
    table.sort(out, function(a, b)
        if a.prio ~= b.prio then return a.prio > b.prio end
        if a.gain ~= b.gain then return a.gain > b.gain end
        return a.order < b.order
    end)
    if #out == 0 then out = NONE end
    upCache[spell] = out
    return out
end

-- Everything that wipes item upgrades (weights, profiles, equipment, level)
-- also wipes these.
local prevWipe = ns.WipeUpgrades
function ns.WipeUpgrades(...)
    wipe(compareCache); wipe(upCache)
    if prevWipe then return prevWipe(...) end
end

-------------------------------------------------------------------------------
--  Naowh's detail pane: one line per profile above the price lines
-------------------------------------------------------------------------------
-- A new enchant on an item you wear does not count as a change of equipment
-- for the game, and the item's link follows a moment later: compare the links
-- themselves. True = something changed, everything worked out before is gone.
local wornLinks
local function WornChanged()
    local out = {}
    for slot = 1, 18 do out[slot] = GetInventoryItemLink("player", slot) or "" end
    local now = table.concat(out, " ")
    if now == wornLinks then return false end
    local first = wornLinks == nil
    wornLinks = now
    if first then return false end
    ns.WipeEquipped()
    return true
end

local detailHooked = false
local detailText

local function Fmt(v) return ns.FormatNumber and ns.FormatNumber(v) or ("%.1f"):format(v) end

local function PaintDetail()
    local nf = _G.NaowhForever
    local P = nf and nf.Professions
    local win = _G.NaowhForeverProfessions
    local d = win and win.detail
    if not (P and d and d.profit) then return end
    if not detailText then
        -- a small panel of its own under Naowh's window: inside the detail pane
        -- it covered the reagents of recipes with many of them
        local panel = CreateFrame("Frame", nil, win, "BackdropTemplate")
        panel:SetPoint("TOPLEFT", win, "BOTTOMLEFT", 0, -2)
        panel:SetPoint("TOPRIGHT", win, "BOTTOMRIGHT", 0, -2)
        panel:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
        panel:SetBackdropColor(0.06, 0.06, 0.07, 0.92)
        panel:SetBackdropBorderColor(0, 0, 0, 1)
        detailText = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        detailText:SetJustifyH("LEFT")
        detailText:SetPoint("TOPLEFT", 10, -7)
        detailText:SetPoint("RIGHT", panel, "RIGHT", -10, 0)
        detailText:SetSpacing(2)
        detailText.panel = panel
        hooksecurefunc(detailText, "Show", function(self) self.panel:Show() end)
        hooksecurefunc(detailText, "Hide", function(self) self.panel:Hide() end)
        hooksecurefunc(detailText, "SetText", function(self)
            self.panel:SetHeight(math.ceil(self:GetStringHeight()) + 14)
        end)
    end
    local s = ns.Settings()
    local ok, info = pcall(P.Recipes.SelectedInfo)
    local spell = ok and info and info.recipeID
    if not (s and s.arrowEnchant and d:IsShown() and spell and SlotData(spell)) then
        detailText:Hide()
        return
    end
    if WornChanged() and ns.RequestRefresh then ns.RequestRefresh() end
    local rows = Compare(spell)
    local lines = { "|cff9a9a9eStat Weights vs. current enchant|r" }
    if not rows then
        lines[2] = "|cff6b6b70Loading ...|r"
        C_Timer.After(1, function() if detailText:IsShown() then PaintDetail() end end)
    elseif rows.noTarget then
        lines[2] = "|cff6b6b70None of your equipped items takes this enchant.|r"
    elseif rows.unrated then
        lines[2] = "|cff6b6b70Not rated: this enchant gives nothing your profiles weight.|r"
    else
        for _, r in ipairs(rows) do
            local p = ns.GetProfile(r.id)
            local verdict
            if r.up then
                verdict = r.rel == math.huge and "|cff40ff40upgrade|r"
                    or ("|cff40ff40+%d%%|r"):format(math.floor(r.rel * 100 + 0.5))
            else
                verdict = "|cff6b6b70no upgrade|r"
            end
            lines[#lines + 1] = ("%s%s|r  %s: %s  vs. current %s   %s"):format(ns.ProfileHex(r.id), p.name,
                SLOT_NAME[r.slot] or "", Fmt(r.new), Fmt(r.cur), verdict)
        end
        if #rows == 0 then lines[2] = "|cff6b6b70No active profile.|r" end
    end
    detailText:SetText(table.concat(lines, "\n"))
    detailText:Show()
end

local worn = CreateFrame("Frame")
worn:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
worn:RegisterEvent("PLAYER_ENTERING_WORLD")
if worn.RegisterUnitEvent then worn:RegisterUnitEvent("UNIT_INVENTORY_CHANGED", "player") end
local wornQueued
local function CheckWorn()
    if not WornChanged() then return end
    if ns.RequestRefresh then ns.RequestRefresh() end
    if detailText and detailText:IsShown() then PaintDetail() end
end
worn:SetScript("OnEvent", function()
    if wornQueued then return end
    wornQueued = true
    C_Timer.After(0.1, CheckWorn)
    C_Timer.After(0.7, function() wornQueued = nil; CheckWorn() end)
end)

function ns.HookEnchantDetail()
    if detailHooked then return end
    local nf = _G.NaowhForever
    local Detail = nf and nf.Professions and nf.Professions.Detail
    if not (Detail and type(Detail.Render) == "function") then return end
    detailHooked = true
    hooksecurefunc(Detail, "Render", function()
        local ok, err = pcall(PaintDetail)
        if not ok then geterrorhandler()(err) end
    end)
    ns.OnChange(function() if detailText and detailText:IsShown() then pcall(PaintDetail) end end)
end

-------------------------------------------------------------------------------
--  For the Enchants tab (EnchantPage.lua)
-------------------------------------------------------------------------------
ns.EnchantStats = EnchantStats          -- spell -> stats (nil while loading)

-- Practical enchants with nothing to rate: run or mount speed, gathering and
-- fishing skill, stealth, Lotus Claw. The Enchants tab shows "Utility" for
-- them instead of "?".
function ns.EnchantIsUtility(spell)
    local desc = C_Spell and C_Spell.GetSpellDescription and C_Spell.GetSpellDescription(spell)
    if (not desc or desc == "") and GetSpellDescription then desc = GetSpellDescription(spell) end
    if not desc or desc == "" then return false end
    local d = desc:lower()
    return d:find("movement speed", 1, true) or d:find("while mounted", 1, true)
        or d:find("herbalism skill", 1, true) or d:find("mining skill", 1, true)
        or d:find("skinning skill", 1, true) or d:find("fishing skill", 1, true)
        or d:find("stealth", 1, true) or d:find("to acquire", 1, true) or false
end
ns.EnchantStatsFor = function(stats, bare) return StatsFor(stats, { bare = bare }) end
ns.ENCHANT_SLOT_NAME = SLOT_NAME

-- Does this enchanting recipe go on that item (a link)?
function ns.EnchantFits(spell, link)
    local data = SlotData(spell)
    if not (data and link) then return false end
    local _, _, _, equipLoc, _, classID, subclassID = C_Item.GetItemInfoInstant(link)
    return classID == data[1] and Bit(data[2], INVTYPE[equipLoc]) and Bit(data[3], subclassID)
end

-------------------------------------------------------------------------------
--  BiS lists shared with Raid Breakdown (EnchantBiS.lua, generated)
-------------------------------------------------------------------------------
ns.BIS_BEST, ns.BIS_OK, ns.BIS_BAD = 2, 1, 0

local bisParsed = {}   -- "SPEC:slot" -> { [effect] = tier }, false = no list
local function BisList(spec, key)
    local k = spec .. ":" .. key
    local c = bisParsed[k]
    if c == nil then
        c = false
        local text = ns.ENCHANT_BIS[spec] and ns.ENCHANT_BIS[spec][key]
        if text then
            c = {}
            local best, ok = text:match("^([^|]*)|(.*)$")
            for e in ok:gmatch("%d+") do c[tonumber(e)] = ns.BIS_OK end
            for e in best:gmatch("%d+") do c[tonumber(e)] = ns.BIS_BEST end
        end
        bisParsed[k] = c
    end
    return c or nil
end

-- The spec whose list a profile uses: chosen by hand (p.bisSpec, "none" = no
-- list), else read from its name ("Warrior Protection"). PvP, weapon skill
-- and leveling profiles want something else and get none.
function ns.AutoBisSpec(id)
    local p = ns.GetProfile(id)
    if not p or not p.name then return nil end
    local name = p.name:lower()
    for _, no in ipairs({ "pvp", "skill", "level", "sustain", "puller" }) do
        if name:find(no, 1, true) then return nil end
    end
    local found
    for spec in pairs(ns.ENCHANT_BIS) do
        local cls, tree = spec:match("^(%S+) (.+)$")
        if (p.class == cls or (not p.class and name:find(cls:lower(), 1, true)))
            and name:find(tree:lower(), 1, true)
            and (not found or #spec > #found) then found = spec end   -- "Holy Shock" before "Holy"
    end
    return found
end
function ns.BisSpec(id)
    local p = ns.GetProfile(id)
    if not p then return nil end
    if p.bisSpec == "none" then return nil end
    if p.bisSpec and ns.ENCHANT_BIS[p.bisSpec] then return p.bisSpec end
    return ns.AutoBisSpec(id)
end

-- The list for a profile and an equipped item: { [effect] = tier }, or nil.
-- The lists are made for raids: level 60 only.
function ns.BisFor(id, slot, link)
    if not link or (UnitLevel("player") or 1) < ns.MAX_LEVEL then return nil end
    local spec = ns.BisSpec(id)
    if not spec then return nil end
    if slot == 16 and select(4, C_Item.GetItemInfoInstant(link)) == "INVTYPE_2HWEAPON" then
        return BisList(spec, "2H") or BisList(spec, 16)
    end
    return BisList(spec, slot)
end

-- Every enchanting recipe Naowh knows the gear of.
function ns.EnchantSpells()
    local nf = _G.NaowhForever
    return nf and nf.Professions and nf.Professions.EnchantSlots or NONE
end
