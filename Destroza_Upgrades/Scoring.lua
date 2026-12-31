-- Destroza_Upgrades Scoring.lua
-- Reads an item's stats (tooltip text first, C_Item.GetItemStats as a
-- fallback), scores it per profile, and decides whether it is an upgrade over
-- what the character is wearing right now.
--
-- Rules (agreed with the user):
--   * every equippable item gets a score per profile, whatever is equipped;
--   * an upgrade is always measured against the CURRENT equipment;
--   * items the character cannot wear (wrong armor / weapon type, class, skill)
--     never get an arrow -- a level requirement that is still too high does
--     not block it.

local _, ns = ...

-- Flat Health / Mana count as Stamina / Intellect. 1 Stamina = 15 Health and
-- 1 Intellect = 15 Mana, and Blessing of Kings adds 10 % to every attribute
-- (flat Health and Mana it does not touch) - so one attribute point is worth
-- 15 x 1.1 = 16.5 of them. Kings is counted always.
ns.HP_PER_STA = 15 * 1.1
ns.MANA_PER_INT = 15 * 1.1
function ns.HealthManaToStats(stats)
    if stats._health then stats.Stamina = (stats.Stamina or 0) + stats._health / ns.HP_PER_STA end
    if stats._mana then stats.Intellect = (stats.Intellect or 0) + stats._mana / ns.MANA_PER_INT end
    stats._health, stats._mana = nil, nil
end

local NUM = "([%d,]*%.?%d+)"
local function P(s) return (s:gsub("#", function() return NUM end)) end

-------------------------------------------------------------------------------
--  Tooltip patterns (English client). { pattern, stat1, idx1, stat2, idx2 ... }
--  idx = capture index (default 1). Taken from Pawn's Classic / Forever set.
-------------------------------------------------------------------------------
local ALL5 = { "Strength", "Agility", "Stamina", "Intellect", "Spirit" }
local RES5 = { "FireResist", "NatureResist", "FrostResist", "ShadowResist", "ArcaneResist" }

local PATTERNS = {
    { P"^%+?# Strength$", "Strength" },
    { P"^%+?# Agility$", "Agility" },
    { P"^%+?# Stamina$", "Stamina" },
    { P"^%+?# Intellect$", "Intellect" },
    { P"^%+?# Spirit$", "Spirit" },
    { P"^%+?# [Aa]ll [Ss]tats$", multi = ALL5 },
    { P"^%+?# Armor$", "Armor" },

    { P"^%+?# Attack Power$", "Ap" },
    { P"^Equip: %+# Attack Power%.$", "Ap" },
    { P"^Equip: Increases attack power by #%.$", "Ap" },
    { P"^Equip: %+# [Rr]anged Attack Power%.$", "Rap" },
    { P"^Equip: Increases ranged attack power by #%.$", "Rap" },
    { P"^Equip: %+# Attack Power in Cat, Bear, and Dire Bear forms only%.$", "FeralAp" },
    { P"^Equip: Increases attack power by # in Cat, Bear, Dire Bear, and Moonkin forms only%.$", "FeralAp" },

    { P"^Equip: Improves your chance to hit with all spells and attacks by #%%%.$", "HitRating", 1, "SpellHitRating", 1 },
    { P"^Equip: Improves your chance to hit with spells by #%%%.$", "SpellHitRating" },
    { P"^Equip: Improves your chance to hit by #%%%.$", "HitRating" },
    { P"^Equip: Improves your chance to get a critical strike with all spells and attacks by #%%%.$", "CritRating", 1, "SpellCritRating", 1 },
    { P"^Equip: Improves your chance to get a critical strike with spells by #%%%.$", "SpellCritRating" },
    { P"^Equip: Improves your chance to get a critical strike by #%%%.$", "CritRating" },
    { P"^Equip: Increases your attack speed by #%%%.$", "HasteRating" },
    { P"^Equip: Reduces the chance for your attacks to be dodged or parried by #%%%.$", "ExpertiseRating" },
    { P"^Equip: Increases your casting speed by #%%%.$", "SpellHasteRating" },
    { P"^Equip: Decreases the magical resistances of your spell targets by #%.$", "SpellPenetration" },
    { P"^%+?# Spell Penetration$", "SpellPenetration" },

    { P"^Equip: Increases healing done by up to # and damage done by up to # for all magical spells and effects%.$", "Healing", 1, "SpellDamage", 2 },
    { P"^Equip: Increases damage and healing done by magical spells and effects by up to #%.$", "SpellDamage", 1, "Healing", 1 },
    { P"^Equip: Increases damage done by magical spells and effects by up to #%.$", "SpellDamage" },
    { P"^%+# Damage and Healing Spells$", "SpellDamage", 1, "Healing", 1 },
    { P"^%+# Healing and Spell Damage$", "SpellDamage", 1, "Healing", 1 },
    { P"^%+# Spell Damage$", "SpellDamage", 1, "Healing", 1 },
    { P"^%+# Healing Spells and %+# Damage Spells$", "Healing", 1, "SpellDamage", 2 },
    { P"^%+# Healing and %+# Spell Damage$", "Healing", 1, "SpellDamage", 2 },
    { P"^Equip: Increases healing done by spells and effects by up to #%.$", "Healing" },
    { P"^%+# Healing Spells$", "Healing" },
    { P"^%+# Healing$", "Healing" },

    { P"^Equip: Increases damage done by Fire spells and effects by up to #%.$", "FireSpellDamage" },
    { P"^Equip: Increases damage done by Frost spells and effects by up to #%.$", "FrostSpellDamage" },
    { P"^Equip: Increases damage done by Shadow spells and effects by up to #%.$", "ShadowSpellDamage" },
    { P"^Equip: Increases damage done by Nature spells and effects by up to #%.$", "NatureSpellDamage" },
    { P"^Equip: Increases damage done by Arcane spells and effects by up to #%.$", "ArcaneSpellDamage" },
    { P"^Equip: Increases damage done by Holy spells and effects by up to #%.$", "HolySpellDamage" },
    { P"^Equip: Increases the damage done by Holy spells and effects by up to #%.$", "HolySpellDamage" },
    { P"^%+# Fire Spell Damage$", "FireSpellDamage" },
    { P"^%+# Frost Spell Damage$", "FrostSpellDamage" },
    { P"^%+# Shadow Spell Damage$", "ShadowSpellDamage" },
    { P"^%+# Nature Spell Damage$", "NatureSpellDamage" },
    { P"^%+# Arcane Spell Damage$", "ArcaneSpellDamage" },
    { P"^%+# Holy Spell Damage$", "HolySpellDamage" },
    { P"^%+# Fire Damage$", "FireSpellDamage" },
    { P"^%+# Frost Damage$", "FrostSpellDamage" },
    { P"^%+# Shadow Damage$", "ShadowSpellDamage" },
    { P"^%+# Nature Damage$", "NatureSpellDamage" },
    { P"^%+# Arcane Damage$", "ArcaneSpellDamage" },

    { P"^Equip: Restores # [Mm]ana per 5 sec%.$", "Mp5" },
    { P"^%+?# [Mm]ana every 5 sec%.?$", "Mp5" },
    { P"^%+?# [Mm]ana [Pp]er 5 sec%.?$", "Mp5" },
    { P"^%+?# Mana every 5 seconds$", "Mp5" },
    { P"^Equip: Restores # health every 5 sec%.$", "Hp5" },
    { P"^Equip: Restores # [Hh]ealth per 5 sec%.$", "Hp5" },
    { P"^Restores %+?# [hH]ealth [pP]er 5 [sS]ec%.?$", "Hp5" },
    { P"^%+?# Health per 5 sec%.?$", "Hp5" },

    { P"^Equip: Increased Defense %+#%.$", "DefenseRating" },
    { P"^%+?# Defense$", "DefenseRating" },
    { P"^Equip: Increases your chance to [Dd]odge an attack by #%%%.$", "DodgeRating" },
    { P"^%+?#%%? Dodge$", "DodgeRating" },
    { P"^Equip: Increases your chance to [Pp]arry an attack by #%%%.$", "ParryRating" },
    { P"^%+?# Parry$", "ParryRating" },
    { P"^Equip: Increases your chance to [Bb]lock attacks with a shield by #%%%.$", "BlockRating" },
    { P"^%+?# Block$", "BlockValue" },
    { P"^Equip: Increases the block value of your shield by #%.$", "BlockValue" },
    -- "Deals 4 to 7 Physical damage every time you block." -> the average (5.5)
    { P"^Equip: Deals # to # %a+ damage every time you block%.$", avg = "BlockDamage" },
    { P"^Equip: Deals # to # damage every time you block%.$", avg = "BlockDamage" },
    { P"^Equip: Deals # %a+ damage every time you block%.$", "BlockDamage" },
    { P"^Equip: Deals # damage every time you block%.$", "BlockDamage" },
    -- "When struck in combat, inflicts 1 Nature damage to the attacker." (thorns)
    { P"^Equip: When struck in combat,? inflicts # to # %a+ damage to the attacker%.$", avg = "StruckDamage" },
    { P"^Equip: When struck in combat,? inflicts # %a+ damage to the attacker%.$", "StruckDamage" },
    { P"^Equip: When struck in combat,? inflicts # damage to the attacker%.$", "StruckDamage" },

    { P"^%+?# Fire Resistance$", "FireResist" },
    { P"^%+?# Nature Resistance$", "NatureResist" },
    { P"^%+?# Frost Resistance$", "FrostResist" },
    { P"^%+?# Shadow Resistance$", "ShadowResist" },
    { P"^%+?# Arcane Resistance$", "ArcaneResist" },
    { P"^%+?# [Aa]ll [Rr]esistances$", multi = RES5 },

    -- enchants (only read on equipped items with "Count Enchants" on)
    { P"^%+?# Health$", "_health" },
    { P"^%+?# Mana$", "_mana" },
    { P"^%+?# Weapon Damage$", "_wdmg" },
    { P"^%+?# Damage$", "_wdmg" },

    { P"^%(# damage per second%)$", "_dps" },
    { P"^Adds # damage per second$", "_dpsAdd" },
}

-- C_Item.GetItemStats keys (the ones EUI's Forever character sheet reads),
-- used for a stat only when the tooltip gave nothing for it.
local STAT_KEYS = {
    ITEM_MOD_STRENGTH_SHORT = "Strength",
    ITEM_MOD_AGILITY_SHORT = "Agility",
    ITEM_MOD_STAMINA_SHORT = "Stamina",
    ITEM_MOD_INTELLECT_SHORT = "Intellect",
    ITEM_MOD_SPIRIT_SHORT = "Spirit",
    RESISTANCE0_NAME = "Armor",
    ITEM_MOD_ATTACK_POWER_SHORT = "Ap",
    ITEM_MOD_RANGED_ATTACK_POWER_SHORT = "Rap",
    ITEM_MOD_FERAL_ATTACK_POWER_SHORT = "FeralAp",
    ITEM_MOD_CRIT_RATING_SHORT = "CritRating",
    ITEM_MOD_CRIT_MELEE_RATING_SHORT = "CritRating",
    ITEM_MOD_CRIT_RANGED_RATING_SHORT = "CritRating",
    ITEM_MOD_CRIT_SPELL_RATING_SHORT = "SpellCritRating",
    ITEM_MOD_HIT_RATING_SHORT = "HitRating",
    ITEM_MOD_HIT_MELEE_RATING_SHORT = "HitRating",
    ITEM_MOD_HIT_RANGED_RATING_SHORT = "HitRating",
    ITEM_MOD_HIT_SPELL_RATING_SHORT = "SpellHitRating",
    ITEM_MOD_HASTE_RATING_SHORT = "HasteRating",
    ITEM_MOD_HASTE_SPELL_RATING_SHORT = "SpellHasteRating",
    ITEM_MOD_EXPERTISE_RATING_SHORT = "ExpertiseRating",
    ITEM_MOD_MANA_REGENERATION_SHORT = "Mp5",
    ITEM_MOD_POWER_REGEN0_SHORT = "Mp5",
    ITEM_MOD_HEALTH_REGEN_SHORT = "Hp5",
    ITEM_MOD_HEALTH_REGENERATION_SHORT = "Hp5",
    ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = "DefenseRating",
    ITEM_MOD_DODGE_RATING_SHORT = "DodgeRating",
    ITEM_MOD_PARRY_RATING_SHORT = "ParryRating",
    ITEM_MOD_BLOCK_RATING_SHORT = "BlockRating",
    ITEM_MOD_BLOCK_VALUE_SHORT = "BlockValue",
    ITEM_MOD_SPELL_PENETRATION_SHORT = "SpellPenetration",
    ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "SpellDamage",
    ITEM_MOD_SPELL_HEALING_DONE_SHORT = "Healing",
    RESISTANCE2_NAME = "FireResist",
    RESISTANCE3_NAME = "NatureResist",
    RESISTANCE4_NAME = "FrostResist",
    RESISTANCE5_NAME = "ShadowResist",
    RESISTANCE6_NAME = "ArcaneResist",
    ITEM_MOD_DAMAGE_PER_SECOND_SHORT = "_dps",
}

-- GetItemStats gives Forever's ratings as rating points, our weights are per
-- 1%: points per 1% at 60, as Naowh's StatWeights reads them (10 hit rating
-- is "1.0%" on the tooltip). Parry as in the classic rating table at 60.
local PER_PERCENT = {
    ITEM_MOD_HIT_RATING_SHORT = 10, ITEM_MOD_HIT_MELEE_RATING_SHORT = 10, ITEM_MOD_HIT_RANGED_RATING_SHORT = 10,
    ITEM_MOD_HIT_SPELL_RATING_SHORT = 10,
    ITEM_MOD_CRIT_RATING_SHORT = 14, ITEM_MOD_CRIT_MELEE_RATING_SHORT = 14, ITEM_MOD_CRIT_RANGED_RATING_SHORT = 14,
    ITEM_MOD_CRIT_SPELL_RATING_SHORT = 14,
    ITEM_MOD_HASTE_RATING_SHORT = 10, ITEM_MOD_HASTE_SPELL_RATING_SHORT = 10,
    ITEM_MOD_EXPERTISE_RATING_SHORT = 10,
    ITEM_MOD_DODGE_RATING_SHORT = 12, ITEM_MOD_PARRY_RATING_SHORT = 15, ITEM_MOD_BLOCK_RATING_SHORT = 5,
}
ns.PER_PERCENT = PER_PERCENT

-------------------------------------------------------------------------------
--  Item types and slots
-------------------------------------------------------------------------------
local CLASS_WEAPON, CLASS_ARMOR = 2, 4
if Enum and Enum.ItemClass then
    CLASS_WEAPON = Enum.ItemClass.Weapon or CLASS_WEAPON
    CLASS_ARMOR = Enum.ItemClass.Armor or CLASS_ARMOR
end

local WEAPON_TYPE = {
    [0] = "IsAxe", [1] = "Is2HAxe", [2] = "IsBow", [3] = "IsGun", [4] = "IsMace",
    [5] = "Is2HMace", [6] = "IsPolearm", [7] = "IsSword", [8] = "Is2HSword",
    [10] = "IsStaff", [13] = "IsFist", [15] = "IsDagger", [16] = "IsThrown",
    [18] = "IsCrossbow", [19] = "IsWand",
}
local RANGED_WEAPON = { IsBow = true, IsGun = true, IsCrossbow = true, IsThrown = true, IsWand = true }
local ARMOR_TYPE = { [1] = "IsCloth", [2] = "IsLeather", [3] = "IsMail", [4] = "IsPlate", [6] = "IsShield",
    [7] = "IsRelic", [8] = "IsRelic", [9] = "IsRelic", [10] = "IsRelic", [11] = "IsRelic" }
local ARMOR_RANK = { IsCloth = 1, IsLeather = 2, IsMail = 3, IsPlate = 4 }
-- Armor proficiency spells: Cloth, Leather, Mail, Plate.
local ARMOR_SPELL = { { 9078, 1 }, { 9077, 2 }, { 8737, 3 }, { 750, 4 } }
local DUAL_WIELD_SPELL = 674

-- What each class can learn from its trainer / weapon master (classic rules).
-- An item whose type is only red because it has not been trained yet ("Plate",
-- "Sword" in red) still counts for these: you can just go and learn it.
-- [class] = { armor = { [armor subclass] = true }, weapon = { [weapon subclass] = true }, dualWield = bool }
-- Armor: 1 Cloth, 2 Leather, 3 Mail, 4 Plate, 6 Shield.
-- Weapons: 0 1H Axe, 1 2H Axe, 2 Bow, 3 Gun, 4 1H Mace, 5 2H Mace, 6 Polearm,
-- 7 1H Sword, 8 2H Sword, 10 Staff, 13 Fist, 15 Dagger, 16 Thrown, 18 Crossbow, 19 Wand.
local function Set(...) local t = {} for _, v in ipairs({ ... }) do t[v] = true end return t end
local TRAINABLE = {
    WARRIOR = { armor = Set(1, 2, 3, 4, 6), weapon = Set(0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18), dualWield = true },
    PALADIN = { armor = Set(1, 2, 3, 4, 6), weapon = Set(0, 1, 4, 5, 6, 7, 8) },
    HUNTER  = { armor = Set(1, 2, 3), weapon = Set(0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18), dualWield = true },
    ROGUE   = { armor = Set(1, 2), weapon = Set(2, 3, 4, 7, 13, 15, 16, 18), dualWield = true },
    PRIEST  = { armor = Set(1), weapon = Set(4, 10, 15, 19) },
    SHAMAN  = { armor = Set(1, 2, 3, 6), weapon = Set(0, 1, 4, 5, 10, 13, 15) },
    MAGE    = { armor = Set(1), weapon = Set(7, 10, 15, 19) },
    WARLOCK = { armor = Set(1), weapon = Set(7, 10, 15, 19) },
    DRUID   = { armor = Set(1, 2), weapon = Set(4, 5, 10, 13, 15) },
}

-- Level at which the trainer teaches it (classic rules). Until you are within
-- TRAIN_WINDOW levels of it, an untrained type does not count as an upgrade:
-- a level 12 Shaman should not get arrows on Mail he can only learn at 40.
-- [class] = { armor = { [armor subclass] = level }, dualWield = level }
local TRAIN_WINDOW = 5
local TRAIN_LEVEL = {
    WARRIOR = { armor = { [4] = 40 }, dualWield = 20 },
    PALADIN = { armor = { [4] = 40 } },
    HUNTER  = { armor = { [3] = 40 }, dualWield = 20 },
    SHAMAN  = { armor = { [3] = 40 } },
    ROGUE   = { dualWield = 10 },
}

local function CloseEnough(trainLevel)
    if not trainLevel then return true end
    local lvl = UnitLevel and UnitLevel("player") or 1
    return lvl + TRAIN_WINDOW >= trainLevel
end

local function Trainable(classID, subclassID)
    local _, cls = UnitClass("player")
    local t = cls and TRAINABLE[cls]
    if not t then return false end
    local lv = TRAIN_LEVEL[cls]
    if classID == 4 then
        return (t.armor[subclassID] and CloseEnough(lv and lv.armor and lv.armor[subclassID])) or false
    end
    if classID == 2 then return t.weapon[subclassID] or false end
    return false
end

local function CanLearnDualWield()
    local _, cls = UnitClass("player")
    local t = cls and TRAINABLE[cls]
    if not (t and t.dualWield) then return false end
    local lv = TRAIN_LEVEL[cls]
    return CloseEnough(lv and lv.dualWield)
end

-- True when reaching `level` brings a trainable type into the window.
function ns.TrainWindowOpensAt(level)
    local _, cls = UnitClass("player")
    local lv = cls and TRAIN_LEVEL[cls]
    if not (lv and level) then return false end
    if lv.dualWield and level + TRAIN_WINDOW == lv.dualWield then return true end
    for _, l in pairs(lv.armor or {}) do
        if level + TRAIN_WINDOW == l then return true end
    end
    return false
end

-- equipLoc -> slot list, or a weapon rule
local SLOTS = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 },
    INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 },
    INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 },
    INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 },
    INVTYPE_CLOAK = { 15 },
    INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
    INVTYPE_WEAPON = "1H", INVTYPE_2HWEAPON = "2H", INVTYPE_WEAPONMAINHAND = "MH",
    INVTYPE_WEAPONOFFHAND = "OH", INVTYPE_SHIELD = "OH", INVTYPE_HOLDABLE = "OH",
}
ns.SLOTS = SLOTS

local EQUIP_SLOT_IDS = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }

-------------------------------------------------------------------------------
--  Links
-------------------------------------------------------------------------------
-- Item string without the enchant (upgrades compare the bare items, like
-- Pawn) and without the per-character link level / spec fields, so the same
-- item shares one cache entry wherever it shows up.
local linkMemo, linkMemoCount = {}, 0
local BuildItemString
function ns.ItemString(link)
    if type(link) ~= "string" then return nil end
    local s = linkMemo[link]
    if s == nil then
        s = BuildItemString(link) or false
        linkMemoCount = linkMemoCount + 1
        if linkMemoCount > 2000 then wipe(linkMemo); linkMemoCount = 0 end
        linkMemo[link] = s
    end
    return s or nil
end

function BuildItemString(link, keepEnchant)
    local s = link:match("|H(item:[^|]+)|h") or (link:match("^item:[%-%d:]+$") and link)
    if not s then return nil end
    local parts = { strsplit(":", s) }
    if not tonumber(parts[2]) then return nil end
    if not keepEnchant then parts[3] = "" end   -- enchant
    if parts[10] then parts[10] = "" end -- link level
    if parts[11] then parts[11] = "" end -- spec
    -- trim trailing empty fields
    local n = #parts
    while n > 2 and (parts[n] == "" or parts[n] == "0") do parts[n] = nil; n = n - 1 end
    return table.concat(parts, ":")
end

ns.BuildItemString = BuildItemString

local function AsHyperlink(itemString)
    return "|cffffffff|H" .. itemString .. "|h[item]|h|r"
end

-------------------------------------------------------------------------------
--  Parsing (cached per item string)
-------------------------------------------------------------------------------
local parsed = {}          -- itemString -> info | false (not gear)
local parsedCount = 0
local pendingIds = {}      -- itemID -> true while waiting for server data
ns.pendingIds = pendingIds
-- itemID -> GetTime() when the server answered "no such item": not asked
-- again for a while (asking again in a loop made Naowh's window redraw itself)
local failedIds = {}
local FAILED_WAIT = 300

local minLevelPattern, durabilityPattern
local function IgnoredRedLine(text)
    if not minLevelPattern then
        local f = ITEM_MIN_LEVEL or "Requires Level %d"
        minLevelPattern = "^" .. f:gsub("%%d", "%%d+")
        local d = DURABILITY_TEMPLATE or "Durability %d / %d"
        durabilityPattern = "^" .. d:gsub("%%d", "%%d+")
    end
    return text:find(minLevelPattern) or text:find(durabilityPattern)
end

local function IsRed(c)
    return c and c.r and c.r > 0.95 and c.g < 0.2 and c.b < 0.2
end

local function Num(s)
    return tonumber((s:gsub(",", "")))
end

local ParseLine
function ParseLine(text, stats)
    -- Every stat line carries a number: names, flavor text, "Soulbound",
    -- "Binds when equipped" ... are skipped without trying a single pattern.
    if not text:find("%d") then return false end
    for i = 1, #PATTERNS do
        local pat = PATTERNS[i]
        local c1, c2 = text:match(pat[1])
        if c1 then
            if pat.multi then
                local v = Num(c1)
                if v then for _, st in ipairs(pat.multi) do stats[st] = (stats[st] or 0) + v end end
            elseif pat.avg then
                local a, b = Num(c1), c2 and Num(c2)
                if a then stats[pat.avg] = (stats[pat.avg] or 0) + (b and (a + b) / 2 or a) end
            else
                local j = 2
                while pat[j] do
                    local idx = pat[j + 1] or 1
                    local cap = (idx == 2) and c2 or c1
                    local v = cap and Num(cap)
                    if v then stats[pat[j]] = (stats[pat[j]] or 0) + v end
                    j = j + 2
                end
            end
            return true
        end
    end
    -- Zone bonus behind an effect: "Deals 6 to 38 Nature damage every time you
    -- block. Damage is doubled in swamps." The effect counts on its own; in the
    -- right zone the tooltip already shows the higher number.
    local effect = text:match("^(Equip: .-%.) [^%.]-[Dd]oubled [^%.]+%.$") or text:match("^(Equip: .-%.) [^%.]-[Tt]ripled [^%.]+%.$")
    if effect and ParseLine(effect, stats) then
        if ns.WatchZone then ns.WatchZone() end
        return true
    end
    return false
end
ns._ParseLine = ParseLine  -- for /dsw dump and tests

-- The "Enchanted: ..." line of an item has wordings of its own: the name often
-- comes first ("Stamina +9", "HP +150"), one enchant can give several stats
-- ("Defense +4 and Stamina +10"), shield spikes only say "Thorium Spike (20-30)".
-- name (lower case) -> stats it counts for
local ENCH_NAMES = {
    ["hp"] = { "_health" }, ["health"] = { "_health" }, ["mana"] = { "_mana" },
    ["strength"] = { "Strength" }, ["agility"] = { "Agility" }, ["stamina"] = { "Stamina" },
    ["intellect"] = { "Intellect" }, ["spirit"] = { "Spirit" },
    ["all stats"] = ALL5, ["stats"] = ALL5,
    ["armor"] = { "Armor" }, ["reinforced armor"] = { "Armor" },
    ["defense"] = { "DefenseRating" }, ["defense skill"] = { "DefenseRating" },
    ["block value"] = { "BlockValue" }, ["shield block value"] = { "BlockValue" }, ["block"] = { "BlockValue" },
    ["attack power"] = { "Ap" }, ["ranged attack power"] = { "Rap" },
    ["spell power"] = { "SpellDamage", "Healing" }, ["spell damage"] = { "SpellDamage", "Healing" },
    ["spell damage and healing"] = { "SpellDamage", "Healing" }, ["healing and spell damage"] = { "SpellDamage", "Healing" },
    ["damage and healing spells"] = { "SpellDamage", "Healing" },
    ["healing"] = { "Healing" }, ["healing spells"] = { "Healing" }, ["healing power"] = { "Healing" },
    ["damage"] = { "_wdmg" }, ["weapon damage"] = { "_wdmg" },
    ["mana regen"] = { "Mp5" }, ["mana every 5 sec"] = { "Mp5" }, ["mana per 5 sec"] = { "Mp5" },
    ["health every 5 sec"] = { "Hp5" }, ["health per 5 sec"] = { "Hp5" },
    ["all resistances"] = RES5, ["all resistance"] = RES5, ["resist all"] = RES5,
}
for _, sc in ipairs({ "Fire", "Nature", "Frost", "Shadow", "Arcane" }) do
    local low = sc:lower()
    ENCH_NAMES[low .. " resistance"] = { sc .. "Resist" }
    ENCH_NAMES[low .. " resist"] = { sc .. "Resist" }
    ENCH_NAMES[low .. " damage"] = { sc .. "SpellDamage" }
    ENCH_NAMES[low .. " spell damage"] = { sc .. "SpellDamage" }
end
-- the same with a percent ("Dodge +1%")
local ENCH_PERCENT = {
    ["dodge"] = { "DodgeRating" }, ["parry"] = { "ParryRating" }, ["block"] = { "BlockRating" },
    ["hit"] = { "HitRating" }, ["crit"] = { "CritRating" }, ["critical strike"] = { "CritRating" },
    ["haste"] = { "HasteRating" }, ["attack speed"] = { "HasteRating" },
}

-- One "name +number" or "+number name"; true when it was a stat we know.
local function ParseEnchantPart(text, stats)
    if ParseLine(text, stats) then return true end
    local name, num, pct = text:match("^(%a[%a%d ]-) %+?([%d,]*%.?%d+)(%%?)$")
    if not name then num, pct, name = text:match("^%+?([%d,]*%.?%d+)(%%?) (%a[%a%d ]*)%.?$") end
    if not name then return false end
    local list = (pct == "%" and ENCH_PERCENT or ENCH_NAMES)[name:lower()]
    local v = Num(num)
    if not list or not v then return false end
    for _, st in ipairs(list) do stats[st] = (stats[st] or 0) + v end
    return true
end

local function ParseEnchant(text, stats)
    local a, b = text:match("Spike %((%d+) ?%- ?(%d+)%)$")
    if a then
        stats.BlockDamage = (stats.BlockDamage or 0) + (Num(a) + Num(b)) / 2
        return
    end
    if ParseEnchantPart(text, stats) then return end
    -- "Healing +11 and Spell Damage +4": the damage part does not heal as well
    local h, d = text:match("^Healing[%a ]- %+(%d+) and [%a ]-Damage[%a ]- %+(%d+)$")
    if h then
        stats.Healing = (stats.Healing or 0) + Num(h)
        stats.SpellDamage = (stats.SpellDamage or 0) + Num(d)
        return
    end
    local mp5 = text:match("^Mana Regen %+?(%d+) per 5 sec%.?$")
    if mp5 then stats.Mp5 = (stats.Mp5 or 0) + Num(mp5) return end
    -- several stats in one line
    local parts = text:gsub(" and ", "\n"):gsub(" & ", "\n"):gsub("/", "\n"):gsub(", ", "\n")
    if not parts:find("\n", 1, true) then return end
    for part in parts:gmatch("[^\n]+") do ParseEnchantPart(strtrim(part), stats) end
end
ns._ParseEnchant = ParseEnchant

local function TypeFlag(classID, subclassID, equipLoc)
    if classID == CLASS_WEAPON then return WEAPON_TYPE[subclassID] end
    if classID == CLASS_ARMOR then
        if equipLoc == "INVTYPE_CLOAK" then return nil end -- cloaks are cloth, but never "armor type"
        if equipLoc == "INVTYPE_HOLDABLE" then return "IsFrill" end
        return ARMOR_TYPE[subclassID]
    end
end

-- Proc enchants as their average over a fight, by enchant effect. The rates are
-- WoWSims Forever's (Crusader 1 PPM, Fiery Weapon 6, Lifestealing 4, Grand
-- Sorcerer 7 %, Revelation 8 %, Insight 35 % with 45 s lockout). Swings and
-- specials both proc, so Crusader, Fiery Weapon, Grand Sorcerer and Revelation
-- use what the sim makes of them against a plain stat enchant, middle of all
-- specs it covers. Slowing or cursing the target and slaying one kind of
-- creature (Icy Chill, Unholy Weapon, Demonslaying) stay unrated.
-- "note" is what the tooltip says.
ns.ENCHANT_PROCS = {
    [1900] = { stats = { Strength = 48 }, note = "+48 Strength (100 Strength, up about half of the time)" },
    [803]  = { stats = { _dpsAdd = 3.2 }, note = "3.2 weapon DPS" },
    [1898] = { stats = { _dpsAdd = 1.6 }, note = "1.6 weapon DPS (half of Fiery Weapon's damage)" },
    [7942] = { stats = { SpellDamage = 30, Healing = 30 }, note = "+30 Spell Power" },
    [8217] = { stats = { SpellDamage = 28, Healing = 28 }, note = "+28 Spell Power" },
    -- 10 s of every ~50 s: a fifth of 200 Spirit. mana = nothing for a class without
    [8216] = { mana = true, stats = { Spirit = 40 }, note = "+40 Spirit (a fifth of 200 Spirit)" },
    -- 5 % of the character's health per proc (UpdateProcHealth)
    [8721] = { stats = { Hp5 = 0 }, note = "" },
    -- one hit taken every 2 s, 5 s lockout
    [8220] = { stats = { Hp5 = 19 }, note = "19 health per 5 sec (absorbed, for a tank)" },
    [63]   = { stats = { Hp5 = 3 }, note = "3 health per 5 sec (absorbed, for a tank)" },
    [44]   = { stats = { Hp5 = 0.5 }, note = "0.5 health per 5 sec (absorbed, for a tank)" },
}

local function PlayerMax(fn, ...)
    local v = fn and fn("player", ...)
    if v == nil or (issecretvalue and issecretvalue(v)) then return nil end
    return tonumber(v)
end
-- Warriors and rogues have no mana at all.
function ns.HasMana()
    local c = ns.PlayerClass()
    return c ~= "WARRIOR" and c ~= "ROGUE"
end
-- Recovery heals a share of the health this character has now. Buffs move the
-- health a little all the time: only a change of 5 % counts. True = changed.
-- Procs a minute, 10 s lockout: against a raid boss from the front about every
-- fifth swing is dodged or parried, ~15 s between procs. While leveling there is
-- always something hitting back; seen in play it procs almost on cooldown, ~12 s.
local procHealth, procRate
function ns.UpdateProcHealth()
    local hp = PlayerMax(UnitHealthMax)
    local rate = (UnitLevel("player") or 1) >= ns.MAX_LEVEL and 4 or 5
    if not hp or hp <= 0 or (procHealth and rate == procRate and math.abs(hp - procHealth) < procHealth * 0.05) then return false end
    procHealth, procRate = hp, rate
    local p = ns.ENCHANT_PROCS[8721]
    p.stats.Hp5 = hp * 0.05 * rate / 60 * 5
    p.note = ("%.0f health per 5 sec (5 %% of your %d health, %d times a minute)"):format(p.stats.Hp5, hp, rate)
    return true
end

local RETRIEVING = RETRIEVING_ITEM_INFO or "Retrieving item information"
-- The base item of a random-suffix item ("... of the Bear") says this instead of its stats.
local RANDOM_ENCHANT = ITEM_RANDOM_ENCHANT or "<Random enchantment>"

-- Returns info (table), false (not gear), or nil (data not loaded yet).
function ns.Parse(itemString)
    if not itemString then return false end
    local cached = parsed[itemString]
    if cached ~= nil then return cached end

    local itemID = tonumber(itemString:match("^item:(%-?%d+)"))
    if not itemID then return false end
    local _, _, _, equipLoc, _, classID, subclassID = C_Item.GetItemInfoInstant(itemID)
    if not equipLoc or not SLOTS[equipLoc] then
        if equipLoc ~= nil then parsed[itemString] = false end
        return false
    end
    if C_Item.IsItemDataCachedByID and not C_Item.IsItemDataCachedByID(itemID) then
        local failedAt = failedIds[itemID]
        if failedAt and GetTime() - failedAt < FAILED_WAIT then return false end
        failedIds[itemID] = nil
        pendingIds[itemID] = true
        C_Item.RequestLoadItemDataByID(itemID)
        return nil
    end

    local data = C_TooltipInfo and C_TooltipInfo.GetHyperlink(AsHyperlink(itemString))
    if not data or not data.lines or #data.lines == 0 then
        pendingIds[itemID] = true
        return nil
    end

    local stats, unusable, unique, randomEnchant = {}, false, false, false
    local ench                    -- stats of the "Enchanted: ..." lines, added last
    local needsTraining = false   -- only the item's type is red: not trained yet
    local UNIQUE = ITEM_UNIQUE or "Unique"
    local UNIQUE_EQ = ITEM_UNIQUE_EQUIPPABLE or "Unique-Equipped"
    for i, line in ipairs(data.lines) do
        local left = line.leftText
        if left and left:find(RETRIEVING, 1, true) then
            pendingIds[itemID] = true
            return nil
        end
        if i > 1 and left and left ~= "" then
            left = left:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
            left = strtrim(left)
            if left == UNIQUE or left:sub(1, #UNIQUE_EQ) == UNIQUE_EQ or left:find("^" .. UNIQUE .. " %(") then
                unique = true
            end
            if left == RANDOM_ENCHANT then randomEnchant = true end
            local low = left:lower()
            if low:find("random enchant", 1, true) or low:find("random bonus", 1, true)
                or low:find("random stat", 1, true) then randomEnchant = true end
            local enchText = left:match("^Enchanted: (.+)$")
            if enchText then
                ench = ench or {}
                ParseEnchant(enchText, ench)
            else
                ParseLine(left, stats)
            end
            if IsRed(line.leftColor) and not IgnoredRedLine(left) then unusable = true end
        end
        if line.rightText and line.rightText ~= "" then
            if IsRed(line.rightColor) then
                needsTraining = true   -- "Plate", "Sword", ... in red: no skill for it (yet)
            end
            local sp = line.rightText:match("^Speed ([%d%.]+)$")
            if sp and not stats._speed then stats._speed = tonumber(sp) end
        end
        -- Set bonuses and everything after them do not belong to the item itself.
        if left and left:find(" %(%d+/%d+%)$") then break end
    end

    -- A proc enchant ("Enchanted: Crusader"): its average.
    local proc = ns.ENCHANT_PROCS[tonumber(itemString:match("^item:%-?%d+:(%d+)") or "")]
    if proc and not (proc.mana and not ns.HasMana()) then
        if not procHealth then ns.UpdateProcHealth() end
        ench = {}
        for st, v in pairs(proc.stats) do ench[st] = v end
    end

    -- Fallback: GetItemStats for stats the tooltip did not name. Asked for the
    -- item without its enchant, whose stats are added below.
    local ok, api = pcall(C_Item.GetItemStats, AsHyperlink(ench and BuildItemString(itemString) or itemString))
    if ok and type(api) == "table" then
        local fromApi = {}
        for key, v in pairs(api) do
            local st = STAT_KEYS[key]
            if st and type(v) == "number" then
                -- a rating in points -> its percent (the weights are per 1%)
                if PER_PERCENT[key] then v = v / PER_PERCENT[key] end
                fromApi[st] = math.max(fromApi[st] or 0, v)
            end
        end
        local sp = api.ITEM_MOD_SPELL_POWER_SHORT
        if type(sp) == "number" and sp > 0 then
            fromApi.SpellDamage = math.max(fromApi.SpellDamage or 0, sp)
            fromApi.Healing = math.max(fromApi.Healing or 0, sp)
        end
        for st, v in pairs(fromApi) do
            if (stats[st] or 0) == 0 and v ~= 0 then stats[st] = v end
        end
    end

    if ench then
        for st, v in pairs(ench) do stats[st] = (stats[st] or 0) + v end
    end

    -- Weapon DPS stats
    local typeFlag = TypeFlag(classID, subclassID, equipLoc)
    local dps = (stats._dps or 0) + (stats._dpsAdd or 0)
    local speed = stats._speed
    -- enchant leftovers: Health as Stamina, Mana as Intellect (see
    -- ns.HP_PER_STA), flat weapon damage as DPS (damage / speed)
    ns.HealthManaToStats(stats)
    if stats._wdmg and speed and speed > 0 then dps = dps + stats._wdmg / speed end
    stats._dps, stats._dpsAdd, stats._speed = nil, nil, nil
    stats._health, stats._mana, stats._wdmg = nil, nil, nil
    -- Weapon speed in seconds (Pawn's Speed stats): weight x seconds, so a
    -- positive weight favors slow weapons and a negative one fast weapons.
    if classID == CLASS_WEAPON and speed and speed > 0 then
        stats.Speed = speed
        if typeFlag and RANGED_WEAPON[typeFlag] then
            stats.RangedSpeed = speed
        else
            stats.MeleeSpeed = speed
            if equipLoc == "INVTYPE_WEAPONMAINHAND" then stats.MainHandSpeed = speed
            elseif equipLoc == "INVTYPE_WEAPONOFFHAND" then stats.OffHandSpeed = speed
            elseif equipLoc == "INVTYPE_WEAPON" then stats.OneHandSpeed = speed
            elseif equipLoc == "INVTYPE_2HWEAPON" then stats.TwoHandSpeed = speed end
        end
    end
    if classID == CLASS_WEAPON and dps > 0 then
        stats.Dps = dps
        if typeFlag and RANGED_WEAPON[typeFlag] then
            stats.RangedDps = dps
        else
            stats.MeleeDps = dps
            if equipLoc == "INVTYPE_WEAPONMAINHAND" then stats.MainHandDps = dps
            elseif equipLoc == "INVTYPE_WEAPONOFFHAND" then stats.OffHandDps = dps
            elseif equipLoc == "INVTYPE_WEAPON" then stats.OneHandDps = dps
            elseif equipLoc == "INVTYPE_2HWEAPON" then stats.TwoHandDps = dps end
        end
    end

    -- Fallback: a green-or-better base item ("item:ID", no suffix) whose only
    -- stats are armor / damage / speed / block is a random-suffix item whose
    -- tooltip did not say so. A wrong guess only costs one extra AH search.
    local maybeRandom = false
    if not randomEnchant and itemString:match("^item:%-?%d+$") then
        local quality = select(3, C_Item.GetItemInfo(itemID))
        if quality and quality >= 2 then
            local onlyBase = true
            for st, v in pairs(stats) do
                if v ~= 0 and st ~= "Armor" and not st:find("Dps$") and not st:find("Speed$")
                    and st ~= "BlockValue" then
                    onlyBase = false
                    break
                end
            end
            if onlyBase then maybeRandom = true end
        end
    end

    local flags = {}
    if typeFlag then flags[typeFlag] = true end
    if equipLoc == "INVTYPE_WEAPONOFFHAND" then flags.IsOffHand = true end
    if equipLoc == "INVTYPE_2HWEAPON" then flags.IsTwoHand = true end
    if equipLoc == "INVTYPE_WEAPON" then flags.IsOneHand = true end

    local info = {
        id = itemID,
        equipLoc = equipLoc,
        classID = classID,
        subclassID = subclassID,
        armorRank = typeFlag and ARMOR_RANK[typeFlag] or nil,
        typeFlag = typeFlag,
        stats = stats,
        flags = flags,
        unusable = unusable,
        needsTraining = needsTraining,
        unique = unique,
        randomEnchant = randomEnchant,
        maybeRandom = maybeRandom,   -- guess: scored as it is AND checked live
    }
    parsed[itemString] = info
    parsedCount = parsedCount + 1
    if parsedCount > 3000 then wipe(parsed); parsedCount = 0 end
    return info
end

-------------------------------------------------------------------------------
--  Scoring
-------------------------------------------------------------------------------
local scoreCache = {}  -- profileId -> itemString -> score | false

-- Score of an item for one profile: number, false (profile ignores it / not
-- gear), or nil (data not loaded yet).
function ns.Score(profileId, itemString)
    local p = ns.GetProfile(profileId)
    if not p or not itemString then return false end
    local cache = scoreCache[profileId]
    if not cache then cache = {}; scoreCache[profileId] = cache end
    local c = cache[itemString]
    if c ~= nil then return c end
    local info = ns.Parse(itemString)
    if info == nil then return nil end
    if not info then cache[itemString] = false; return false end
    local ignore, w = p.ignore or {}, p.weights
    for st in pairs(ignore) do
        if (info.stats[st] and info.stats[st] ~= 0) or info.flags[st] then
            cache[itemString] = false
            return false
        end
    end
    local score = 0
    local scaled = p.levelScale
    for st, v in pairs(info.stats) do
        local wt = (scaled and scaled[st]) and ns.EffectiveWeight(p, st) or w[st]
        if wt then score = score + (wt + ns.RaceBonus(st)) * v end
    end
    for flag in pairs(info.flags) do
        local wt = w[flag]
        if wt then score = score + wt end
    end
    cache[itemString] = score
    return score
end

-- Score of a parsed item with the weights of another level, a one-hander as it
-- counts in the main hand. false = the profile ignores it.
function ns.ScoreAt(profileId, info, level)
    local p = ns.GetProfile(profileId)
    if not p or not info then return false end
    for st in pairs(p.ignore or {}) do
        if (info.stats[st] and info.stats[st] ~= 0) or info.flags[st] then return false end
    end
    local score = 0
    for st, v in pairs(info.stats) do
        local wt = ns.EffectiveWeight(p, st, level)
        if wt then score = score + (wt + ns.RaceBonus(st)) * v end
    end
    for flag in pairs(info.flags) do score = score + (p.weights[flag] or 0) end
    if info.equipLoc == "INVTYPE_WEAPON" then
        score = score + (ns.EffectiveWeight(p, "MainHandDps", level) or 0) * (info.stats.OneHandDps or 0)
            + (ns.EffectiveWeight(p, "MainHandSpeed", level) or 0) * (info.stats.OneHandSpeed or 0)
    end
    return score
end

-- Score of a loose set of stats (an enchant) for one profile: number, or
-- false when the profile ignores one of these stats.
function ns.ScoreStats(profileId, stats)
    local p = ns.GetProfile(profileId)
    if not p or not stats then return false end
    local ignore, w = p.ignore or {}, p.weights
    for st in pairs(ignore) do
        if stats[st] and stats[st] ~= 0 then return false end
    end
    local score, scaled = 0, p.levelScale
    for st, v in pairs(stats) do
        local wt = (scaled and scaled[st]) and ns.EffectiveWeight(p, st) or w[st]
        if wt then score = score + (wt + ns.RaceBonus(st)) * v end
    end
    return score
end

-------------------------------------------------------------------------------
--  Character state
-------------------------------------------------------------------------------
local bestArmorRank
local function BestArmorRank()
    if bestArmorRank then return bestArmorRank end
    bestArmorRank = 1
    if IsPlayerSpell then
        for _, e in ipairs(ARMOR_SPELL) do
            if IsPlayerSpell(e[1]) then bestArmorRank = math.max(bestArmorRank, e[2]) end
        end
    end
    return bestArmorRank
end

local dualWield   -- cached; reset when skills / spells change (WearSignature)
local function CanDualWield()
    if dualWield == nil then
        dualWield = IsPlayerSpell and IsPlayerSpell(DUAL_WIELD_SPELL) or false
    end
    return dualWield
end

-- Until PLAYER_ENTERING_WORLD the inventory is not reliable: every slot can
-- still read as empty, and an empty slot makes everything an upgrade. Until
-- then no baseline is given ("still loading"), and nothing gets cached.
local worldReady = false

-- A slot that holds an item whose link is not there yet (right after login).
local function SlotPending(slot)
    if not worldReady then return true end
    if GetInventoryItemLink("player", slot) then return false end
    return GetInventoryItemID and GetInventoryItemID("player", slot) and true or false
end

local equippedStrings = {}
local function EquippedString(slot)
    local s = equippedStrings[slot]
    if s == nil then
        s = ns.ItemString(GetInventoryItemLink("player", slot)) or false
        -- never remember "empty" for a slot that is only still loading
        if s or not SlotPending(slot) then equippedStrings[slot] = s end
    end
    return s or nil
end
ns.EquippedString = EquippedString

-- What an equipped slot is scored as: the bare item, or with "Count Enchants
-- on Equipped Items" the item with its enchant.
local equippedScoreStrings = {}
local function EquippedScoreString(slot)
    if not ns.Settings().countEnchants then return EquippedString(slot) end
    local s = equippedScoreStrings[slot]
    if s == nil then
        local link = GetInventoryItemLink("player", slot)
        s = link and BuildItemString(link, true) or false
        if s or not SlotPending(slot) then equippedScoreStrings[slot] = s end
    end
    return s or nil
end

-- Enchanting a worn item changes its link without PLAYER_EQUIPMENT_CHANGED.
function ns.WipeEquipped()
    wipe(equippedStrings); wipe(equippedScoreStrings)
    ns.WipeUpgrades()
end

function ns.IsEquipped(itemString)
    if not itemString then return false end
    for _, slot in ipairs(EQUIP_SLOT_IDS) do
        if EquippedString(slot) == itemString then return true end
    end
    return false
end

-- A one-hander sits in one of the two hands, so the profile's Main Hand /
-- Off Hand weights apply to it there too (a Pawn-style "MainHandDps" only
-- counts on Main Hand items otherwise). The extra a one-hander gets in that
-- hand: weight x its DPS and speed.
local function HandExtra(profileId, info, hand)
    if not (info and info.equipLoc == "INVTYPE_WEAPON" and info.stats) then return 0 end
    local p = ns.GetProfile(profileId)
    if not p then return 0 end
    local scaled = p.levelScale
    local function Wt(st)
        if scaled and scaled[st] then return ns.EffectiveWeight(p, st) end
        return p.weights[st]
    end
    local dKey = hand == "MH" and "MainHandDps" or "OffHandDps"
    local sKey = hand == "MH" and "MainHandSpeed" or "OffHandSpeed"
    local extra = 0
    local dps, speed = info.stats.OneHandDps, info.stats.OneHandSpeed
    if dps and Wt(dKey) then extra = extra + Wt(dKey) * dps end
    if speed and Wt(sKey) then extra = extra + Wt(sKey) * speed end
    return extra
end
ns.HandExtra = HandExtra

local function EquippedScore(profileId, slot)
    local s = EquippedScoreString(slot)
    if not s then
        if SlotPending(slot) then return nil end   -- not empty, just not loaded
        return 0
    end
    local v = ns.Score(profileId, s)
    if v == nil then return nil end
    if v and (slot == 16 or slot == 17) then
        local info = ns.Parse(s)
        if info then v = v + HandExtra(profileId, info, slot == 16 and "MH" or "OH") end
    end
    return v or 0
end

local function MainHandIs2H()
    local s = EquippedString(16)
    if not s then return false end
    local info = ns.Parse(s)
    return info and info.equipLoc == "INVTYPE_2HWEAPON" or false
end

local function OffHandHoldsWeaponOrEmpty()
    local s = EquippedString(17)
    if not s then return true end
    local info = ns.Parse(s)
    return info and (info.equipLoc == "INVTYPE_WEAPON" or info.equipLoc == "INVTYPE_WEAPONOFFHAND") or false
end

-- What the item has to beat for this profile: a number, false (it can never
-- be an upgrade with the current equipment), or nil (equipment data pending).
function ns.Baseline(profileId, info)
    if not worldReady then return nil end
    local rule = SLOTS[info.equipLoc]
    local function Empty(slot) return EquippedString(slot) == nil end
    if type(rule) == "table" then
        if #rule == 1 then return EquippedScore(profileId, rule[1]), Empty(rule[1]) end
        local a, b = EquippedScore(profileId, rule[1]), EquippedScore(profileId, rule[2])
        if a == nil or b == nil then return nil end
        return math.min(a, b), Empty(rule[1]) or Empty(rule[2])
    end
    local mh = EquippedScore(profileId, 16)
    if mh == nil then return nil end
    if rule == "2H" then
        local oh = EquippedScore(profileId, 17)
        if oh == nil then return nil end
        return mh + oh, Empty(16) and Empty(17)
    elseif rule == "MH" then
        return mh, Empty(16)
    elseif rule == "1H" then
        -- The item's own score has no hand weights; what it would gain in a
        -- hand comes off that hand's baseline instead, so score - baseline is
        -- the real difference there (and every caller keeps working as is).
        local bMH = mh - HandExtra(profileId, info, "MH")
        -- a profile that excludes off-hand weapons wants a shield there
        local p = ns.GetProfile(profileId)
        local noOffHand = p and p.ignore and p.ignore.IsOffHand
        if not noOffHand and CanDualWield() and not MainHandIs2H() and OffHandHoldsWeaponOrEmpty() then
            local oh = EquippedScore(profileId, 17)
            if oh == nil then return nil end
            local bOH = oh - HandExtra(profileId, info, "OH")
            return math.min(bMH, bOH), Empty(16) or Empty(17)
        end
        return bMH, Empty(16)
    elseif rule == "OH" then
        if MainHandIs2H() then return false end   -- needs a one-hander first
        return EquippedScore(profileId, 17), Empty(17)
    end
    return false
end

-- Can this character wear the item at all (level requirement ignored)?
-- An armor or weapon type you haven't trained yet counts if your class can
-- learn it at a trainer (Plate at 40, a new weapon skill at a weapon master);
-- the same goes for Dual Wield. Types with a level requirement at the trainer
-- (Mail/Plate at 40, Dual Wield) only count from 5 levels before that.
function ns.CanWear(info)
    if info.unusable then return false end
    if info.needsTraining and not Trainable(info.classID, info.subclassID) then return false end
    if info.equipLoc == "INVTYPE_WEAPONOFFHAND" and not (CanDualWield() or CanLearnDualWield()) then return false end
    if info.armorRank and ns.Settings().bestArmorOnly and info.armorRank < BestArmorRank() then
        return false
    end
    return true
end

local NONE = {}
-- itemString -> UpgradeProfiles result. Bags repaint the same items over and
-- over; the answer only changes when weights, profiles, priorities, settings,
-- equipment, level or what you can wear change -- all of which wipe this.
local upgradeCache = {}
local upgradeCount = 0
function ns.WipeUpgrades()
    wipe(upgradeCache); upgradeCount = 0
    if ns.WipeTooltipLines then ns.WipeTooltipLines() end
end

-- The arrow profiles this item is an upgrade for, highest priority first,
-- then biggest relative gain: { { id = profileId, gain = 0.12 }, ... } (gain 0.12 = 12 % better;
-- math.huge when the slot is empty). Empty table: no upgrade. nil: item data
-- still loading.
local Compute
function ns.UpgradeProfiles(itemString)
    if not itemString then return NONE end
    local c = upgradeCache[itemString]
    if c then return c end
    c = Compute(itemString)
    if c then   -- nil (still loading) is never cached
        upgradeCount = upgradeCount + 1
        if upgradeCount > 2000 then wipe(upgradeCache); upgradeCount = 0 end
        upgradeCache[itemString] = c
    end
    return c
end

-- Profession tools that count as weapons or armor: never an upgrade.
local NO_UPGRADE = {
    [2901] = true,   -- Mining Pick
    [6219] = true,   -- Arclight Spanner
    [10498] = true,  -- Gyromatic Micro-Adjustor
    [5956] = true,   -- Blacksmith Hammer
    [7005] = true,   -- Skinning Knife
    [15938] = true,  -- Finkle's Skinner
    [6256] = true,   -- Fishing Pole
    [6365] = true,   -- Strong Fishing Pole
    [6366] = true,   -- Darkwood Fishing Pole
    [6367] = true,   -- Big Iron Fishing Pole
    [12225] = true,  -- Blump Family Fishing Pole
    [19022] = true,  -- Nat Pagle's Extreme Angler FC-5000
    [19970] = true,  -- Arcanite Fishing Pole
    [19972] = true,  -- Lucky Fishing Hat
    [19969] = true,  -- Nat Pagle's Extreme Anglin' Boots
}
ns.NO_UPGRADE = NO_UPGRADE

function Compute(itemString)
    local itemID = tonumber(itemString:match("item:(%d+)") or itemString:match("^(%d+)"))
    if itemID and NO_UPGRADE[itemID] then return NONE end
    local info = ns.Parse(itemString)
    if info == nil then return nil end
    if not info or not ns.CanWear(info) then return NONE end
    -- A second copy of a Unique item you already wear can never go on.
    if info.unique and ns.IsEquipped(itemString) then return NONE end
    local pending, out = false, nil
    for _, id in ipairs(ns.ActiveProfiles()) do
        local p = ns.GetProfile(id)
        if p.arrow then
            local score = ns.Score(id, itemString)
            if score == nil then
                pending = true
            elseif score then
                -- Anything wearable beats an empty slot, even at score 0.
                local base, empty = ns.Baseline(id, info)
                if base == nil then
                    pending = true
                elseif base and (score > base + 1e-6 or (empty and score >= 0)) then
                    out = out or {}
                    out[#out + 1] = { id = id, gain = (base > 0) and ((score - base) / base) or math.huge }
                end
            end
        end
    end
    if out then
        -- stable: equal gains keep the profile list order
        for i = 1, #out do out[i].order = i end
        -- priority first (1-10, set per profile), then the bigger gain
        for i = 1, #out do out[i].prio = ns.Priority(out[i].id) end
        table.sort(out, function(a, b)
            if a.prio ~= b.prio then return a.prio > b.prio end
            if a.gain ~= b.gain then return a.gain > b.gain end
            return a.order < b.order
        end)
        return out
    end
    if pending then return nil end
    return NONE
end

-- true / false, or nil while item data is still loading.
function ns.IsUpgrade(itemString)
    local list = ns.UpgradeProfiles(itemString)
    if list == nil then return nil end
    return #list > 0
end

-------------------------------------------------------------------------------
--  Invalidation
-------------------------------------------------------------------------------
function ns.WipeScores() wipe(scoreCache); ns.WipeUpgrades() end
function ns.WipeParsed() wipe(parsed); parsedCount = 0; wipe(scoreCache); ns.WipeUpgrades() end

ns.OnChange(function(what)
    if what == "weights" or what == "profiles" then wipe(scoreCache) end
    ns.WipeUpgrades()   -- priority, settings and colors can change the answer too
    -- "color" / "settings" only change how arrows look
    if ns.RequestRefresh then ns.RequestRefresh(what) end
end)

-- What can make an item wearable or not: armor proficiency, Dual Wield, and
-- the number of skill lines (a newly learned weapon type). Weapon skill-ups
-- (which fire SKILL_LINES_CHANGED all the time while leveling) and ordinary
-- spellbook updates do not change it, so they cost nothing.
local wearSignature
local function WearSignature()
    bestArmorRank, dualWield = nil, nil
    local n = GetNumSkillLines and GetNumSkillLines() or 0
    return BestArmorRank() .. ":" .. tostring(CanDualWield()) .. ":" .. n
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
ev:RegisterEvent("SKILL_LINES_CHANGED")
ev:RegisterEvent("PLAYER_LEVEL_UP")
ev:RegisterEvent("SPELLS_CHANGED")
ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
pcall(ev.RegisterEvent, ev, "ITEM_DATA_LOAD_RESULT")
-- An item with a zone bonus was read: its numbers change with the zone. Only
-- from then on the zone is watched.
local zoneWatched
function ns.WatchZone()
    if zoneWatched then return end
    zoneWatched = true
    ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
end
ev:SetScript("OnEvent", function(_, event, a, success)
    if event == "PLAYER_EQUIPMENT_CHANGED" then
        wipe(equippedStrings); wipe(equippedScoreStrings)
        ns.WipeUpgrades()
    elseif event == "PLAYER_ENTERING_WORLD" then
        worldReady = true
        wipe(equippedStrings); wipe(equippedScoreStrings)
        ns.WipeUpgrades()
        wearSignature = WearSignature()
        -- equipment links and skills can arrive a moment later: look again
        C_Timer.After(3, function()
            wipe(equippedStrings); wipe(equippedScoreStrings)
            wearSignature = WearSignature()
            ns.WipeUpgrades()
            if ns.RequestRefresh then ns.RequestRefresh() end
        end)
    elseif event == "ZONE_CHANGED_NEW_AREA" then
        -- the tooltip needs a moment to follow the new zone
        C_Timer.After(1, function() ns.WipeParsed(); if ns.RequestRefresh then ns.RequestRefresh() end end)
        return
    elseif event == "PLAYER_LEVEL_UP" then
        -- Mail / Plate / Dual Wield come within 5 levels of the trainer:
        -- what counts as wearable changes, so redo the upgrades.
        if ns.TrainWindowOpensAt(a) then
            C_Timer.After(0.5, function() ns.WipeParsed(); if ns.RequestRefresh then ns.RequestRefresh() end end)
            return
        end
        -- Only level-scaled weights (Spirit) change with the level: nothing
        -- to redo when no active profile uses them. UnitLevel lags the event
        -- by a moment, so recompute a little later.
        local scaled = false
        for _, id in ipairs(ns.ActiveProfiles()) do
            local p = ns.GetProfile(id)
            if p and p.levelScale and next(p.levelScale) then scaled = true; break end
        end
        if not scaled then return end
        C_Timer.After(0.5, function() ns.WipeScores(); if ns.RequestRefresh then ns.RequestRefresh() end end)
        return
    elseif event == "GET_ITEM_INFO_RECEIVED" or event == "ITEM_DATA_LOAD_RESULT" then
        if not (a and pendingIds[a]) then return end
        pendingIds[a] = nil
        if success == false then
            -- the server has no data for it: no arrow, and no new request
            -- (and no refresh) for FAILED_WAIT seconds
            failedIds[a] = GetTime()
            return
        end
    else
        -- skills / spells: only a real change of what you can wear rescans
        local sig = WearSignature()
        if sig == wearSignature then return end
        wearSignature = sig
        ns.WipeParsed()
    end
    if ns.RequestRefresh then ns.RequestRefresh() end
end)

-------------------------------------------------------------------------------
--  /dsw dump -- what the addon reads from the item under the mouse
-------------------------------------------------------------------------------
function ns.DumpHoveredItem()
    local ok, _, link = pcall(GameTooltip.GetItem, GameTooltip)
    local s = ok and ns.ItemString(link)
    if not s then ns.Print("hover an item first, then type /dsw dump") return end
    parsed[s] = nil
    local info = ns.Parse(s)
    if info == nil then ns.Print("item data is still loading, try again") return end
    if not info then ns.Print(link .. " is not equippable gear.") return end
    ns.Print(link .. "  (" .. info.equipLoc .. (info.typeFlag and (", " .. info.typeFlag) or "")
        .. (info.unusable and ", |cffff3030cannot wear|r" or "")
        .. (info.needsTraining and (ns.CanWear(info) and ", |cffffd100needs training|r" or ", |cffff3030cannot learn|r") or "") .. ")")
    local keys = {}
    for k in pairs(info.stats) do keys[#keys + 1] = k end
    table.sort(keys)
    for _, k in ipairs(keys) do
        print(("   %s = %s"):format(ns.STAT_LABEL[k] or k, ns.FormatNumber(info.stats[k])))
    end
    for _, id in ipairs(ns.ActiveProfiles()) do
        local sc = ns.Score(id, s)
        print(("   [%s] score: %s"):format(ns.GetProfile(id).name, sc and ns.FormatNumber(sc) or "-"))
    end
end
