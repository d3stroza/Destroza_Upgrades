-- Destroza_Upgrades Core.lua (frueher EUI-StatWeights)
-- Saved data, the WoW Forever stat list, stat profiles (class + per-character
-- activation) and Pawn scale tag import / export.
--
-- Stat keys are Pawn's own stat names on purpose: a Pawn scale tag
-- ("( Pawn: v1: "Name": Strength=1, HitRating=10 )") imports and exports
-- without any translation table.

local ADDON_NAME, ns = ...

ns.ID = ADDON_NAME                 -- folder name
ns.TITLE = "Destroza Upgrades"
ns.ACCENT_HEX = "|cff0cd29f"

function ns.Print(msg)
    print(ns.ACCENT_HEX .. ns.TITLE .. "|r: " .. tostring(msg))
end

-- Accent color: EllesmereUI's accent when it is there, else EUI's teal.
function ns.Accent()
    if EllesmereUI and EllesmereUI.GetAccentColor then
        local ok, r, g, b = pcall(EllesmereUI.GetAccentColor)
        if ok and r then return r, g, b end
    end
    return 0.05, 0.82, 0.62
end

-------------------------------------------------------------------------------
--  Stat list (WoW Forever = vanilla content on the 12.1 engine)
--  Only stats that exist on Forever items. Percent stats (hit, crit, dodge...)
--  are weighted per 1%, exactly like Pawn's Classic scales.
-------------------------------------------------------------------------------
ns.STAT_SECTIONS = {
    { title = "PRIMARY STATS", stats = {
        { "Strength",  "Strength" },
        { "Agility",   "Agility" },
        { "Stamina",   "Stamina" },
        { "Intellect", "Intellect" },
        { "Spirit",    "Spirit" },
        { "Armor",     "Armor" },
    } },
    { title = "PHYSICAL", stats = {
        { "Ap",          "Attack Power" },
        { "Rap",         "Ranged Attack Power" },
        { "FeralAp",     "Feral Attack Power", "Attack Power in Cat, Bear and Dire Bear Form (druid weapons)." },
        { "HitRating",   "Hit (%)", "Per 1% chance to hit with melee and ranged attacks." },
        { "CritRating",  "Critical Strike (%)", "Per 1% chance to get a critical strike with melee and ranged attacks." },
        { "HasteRating", "Attack Speed (%)", "Per 1% increased attack speed." },
        { "ExpertiseRating", "Expertise (%)", "Per 1% less chance for your attacks to be dodged or parried (new on WoW Forever)." },
    } },
    { title = "SPELL", stats = {
        { "SpellDamage",      "Spell Damage", "Damage done by all magical spells. Items with \"damage and healing\" count for both Spell Damage and Healing (like Pawn)." },
        { "Healing",          "Healing", "Healing done by spells and effects." },
        { "SpellHitRating",   "Spell Hit (%)", "Per 1% chance to hit with spells." },
        { "SpellCritRating",  "Spell Critical Strike (%)", "Per 1% chance to get a critical strike with spells." },
        { "SpellHasteRating", "Casting Speed (%)", "Per 1% increased casting speed." },
        { "SpellPenetration", "Spell Penetration", "Decreases the magical resistances of your spell targets." },
        { "Mp5",              "Mana per 5 sec." },
    } },
    { title = "SCHOOL SPELL DAMAGE", stats = {
        { "FireSpellDamage",   "Fire Spell Damage" },
        { "FrostSpellDamage",  "Frost Spell Damage" },
        { "ShadowSpellDamage", "Shadow Spell Damage" },
        { "NatureSpellDamage", "Nature Spell Damage" },
        { "ArcaneSpellDamage", "Arcane Spell Damage" },
        { "HolySpellDamage",   "Holy Spell Damage" },
    } },
    { title = "DEFENSE", stats = {
        { "DefenseRating", "Defense", "Per point of Defense skill." },
        { "DodgeRating",   "Dodge (%)", "Per 1% chance to dodge." },
        { "ParryRating",   "Parry (%)", "Per 1% chance to parry." },
        { "BlockRating",   "Block (%)", "Per 1% chance to block with a shield." },
        { "BlockValue",    "Block Value", "The shield's block value (\"+X Block\" and \"Increases the block value of your shield\")." },
        { "BlockDamage",   "Damage on Block", "Per point of damage dealt every time you block (\"Equip: Deals 4 to 7 Physical damage every time you block\" counts as 5.5, the average)." },
        { "StruckDamage",  "Damage when Struck", "Per point of damage dealt to the attacker every time you are hit (\"Equip: When struck in combat, inflicts 1 Nature damage to the attacker\"). A range counts as its average." },
        { "Hp5",           "Health per 5 sec." },
    } },
    { title = "RESISTANCES", stats = {
        { "FireResist",   "Fire Resistance" },
        { "NatureResist", "Nature Resistance" },
        { "FrostResist",  "Frost Resistance" },
        { "ShadowResist", "Shadow Resistance" },
        { "ArcaneResist", "Arcane Resistance" },
    } },
    { title = "WEAPON DPS", stats = {
        { "Dps",         "DPS (every weapon)", "Per point of the weapon's damage per second, any weapon." },
        { "MeleeDps",    "Melee DPS", "Per point of DPS, melee weapons only." },
        { "RangedDps",   "Ranged DPS", "Per point of DPS: bows, guns, crossbows, thrown weapons and wands." },
        { "MainHandDps", "Main Hand DPS", "Per point of DPS, Main Hand weapons only." },
        { "OffHandDps",  "Off Hand DPS", "Per point of DPS, Off Hand weapons only." },
        { "OneHandDps",  "One-Hand DPS", "Per point of DPS, One-Hand weapons only." },
        { "TwoHandDps",  "Two-Hand DPS", "Per point of DPS, Two-Hand weapons only." },
    } },
    { title = "WEAPON SPEED", speedSection = true, stats = {
        { "Speed",         "Speed (every weapon)", "Per second of the weapon's speed (\"Speed 2.60\"), any weapon." },
        { "MeleeSpeed",    "Melee Speed", "Per second of weapon speed, melee weapons only." },
        { "RangedSpeed",   "Ranged Speed", "Per second of weapon speed: bows, guns, crossbows, thrown weapons and wands." },
        { "MainHandSpeed", "Main Hand Speed", "Per second of weapon speed, Main Hand weapons only." },
        { "OffHandSpeed",  "Off Hand Speed", "Per second of weapon speed, Off Hand weapons only." },
        { "OneHandSpeed",  "One-Hand Speed", "Per second of weapon speed, One-Hand weapons only." },
        { "TwoHandSpeed",  "Two-Hand Speed", "Per second of weapon speed, Two-Hand weapons only." },
    } },
    { title = "ITEM TYPES", typeSection = true, stats = {
        { "IsTwoHand",  "Two-Hand (all)", "Every two-hand weapon: axes, maces, swords, polearms and staves." },
        { "IsOneHand",  "One-Hand (all)", "Every one-hand weapon that fits either hand." },
        { "IsCloth",    "Cloth" },
        { "IsLeather",  "Leather" },
        { "IsMail",     "Mail" },
        { "IsPlate",    "Plate" },
        { "IsShield",   "Shield" },
        { "IsAxe",      "One-Hand Axe" },
        { "Is2HAxe",    "Two-Hand Axe" },
        { "IsMace",     "One-Hand Mace" },
        { "Is2HMace",   "Two-Hand Mace" },
        { "IsSword",    "One-Hand Sword" },
        { "Is2HSword",  "Two-Hand Sword" },
        { "IsDagger",   "Dagger" },
        { "IsFist",     "Fist Weapon" },
        { "IsPolearm",  "Polearm" },
        { "IsStaff",    "Staff" },
        { "IsBow",      "Bow" },
        { "IsCrossbow", "Crossbow" },
        { "IsGun",      "Gun" },
        { "IsThrown",   "Thrown" },
        { "IsWand",     "Wand" },
        { "IsOffHand",  "Off Hand Weapon" },
        { "IsFrill",    "Held In Off-hand" },
        { "IsRelic",    "Relic (Libram, Idol, Totem)" },
    } },
}

ns.STAT_LABEL = {}
for _, sec in ipairs(ns.STAT_SECTIONS) do
    for _, s in ipairs(sec.stats) do ns.STAT_LABEL[s[1]] = s[2] end
end

-- Forever's classes, in the character-select order.
ns.CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }

-- Item types a class can never use on Forever (Pawn's PawnNeverUsableStats,
-- with its Classic/Forever rules: no dual wield for Shamans. Rogues can use
-- one-hand axes on Forever). The options hide these rows for a profile of that class.
local NEVER = {
    WARRIOR = { "IsWand", "IsRelic" },
    PALADIN = { "IsDagger", "IsFist", "IsStaff", "IsWand", "IsBow", "IsCrossbow", "IsGun", "IsOffHand", "IsThrown" },
    HUNTER  = { "IsWand", "IsMace", "Is2HMace", "IsPlate", "IsShield", "IsRelic" },
    ROGUE   = { "IsPolearm", "IsStaff", "Is2HAxe", "Is2HMace", "Is2HSword", "IsWand", "IsMail", "IsPlate", "IsShield", "IsRelic" },
    PRIEST  = { "IsAxe", "Is2HAxe", "IsFist", "IsPolearm", "IsSword", "Is2HSword", "Is2HMace", "IsBow", "IsCrossbow", "IsGun", "IsOffHand", "IsLeather", "IsMail", "IsPlate", "IsShield", "IsThrown", "IsRelic" },
    SHAMAN  = { "IsPolearm", "IsSword", "Is2HSword", "IsWand", "IsBow", "IsCrossbow", "IsGun", "IsPlate", "IsThrown", "IsOffHand" },
    MAGE    = { "IsAxe", "Is2HAxe", "IsFist", "IsPolearm", "Is2HSword", "IsMace", "Is2HMace", "IsBow", "IsCrossbow", "IsGun", "IsOffHand", "IsLeather", "IsMail", "IsPlate", "IsShield", "IsThrown", "IsRelic" },
    WARLOCK = { "IsAxe", "Is2HAxe", "IsFist", "IsPolearm", "Is2HSword", "IsMace", "Is2HMace", "IsBow", "IsCrossbow", "IsGun", "IsOffHand", "IsLeather", "IsMail", "IsPlate", "IsShield", "IsThrown", "IsRelic" },
    DRUID   = { "IsWand", "IsBow", "IsCrossbow", "IsGun", "IsAxe", "Is2HAxe", "IsSword", "Is2HSword", "IsOffHand", "IsMail", "IsPlate", "IsShield", "IsThrown" },
}
ns.TWO_HAND_TYPES = { "Is2HAxe", "Is2HMace", "Is2HSword", "IsPolearm", "IsStaff" }
local RANGED_TYPES = { "IsBow", "IsCrossbow", "IsGun", "IsThrown", "IsWand" }

-- Rows the Stat Weights page leaves out for this profile: types its class
-- can never use (and the DPS fields only those types have), and the single
-- two-hand types once Two-Hand (all) is excluded with X.
function ns.HiddenRows(p)
    local hidden = {}
    for _, t in ipairs(NEVER[p.class] or {}) do hidden[t] = true end
    local function All(list)
        for _, t in ipairs(list) do if not hidden[t] then return false end end
        return true
    end
    if hidden.IsOffHand then hidden.OffHandDps = true; hidden.OffHandSpeed = true end
    if All(RANGED_TYPES) then hidden.RangedDps = true; hidden.RangedSpeed = true end
    if All(ns.TWO_HAND_TYPES) then hidden.IsTwoHand = true; hidden.TwoHandDps = true; hidden.TwoHandSpeed = true end
    if p.ignore and p.ignore.IsTwoHand then
        for _, t in ipairs(ns.TWO_HAND_TYPES) do hidden[t] = true end
        hidden.TwoHandDps = true
        hidden.TwoHandSpeed = true
    end
    return hidden
end

function ns.ClassName(classFile)
    local names = LOCALIZED_CLASS_NAMES_MALE
    return (names and names[classFile]) or (classFile and (classFile:sub(1, 1) .. classFile:sub(2):lower())) or "?"
end

function ns.ClassColored(classFile)
    local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
    local name = ns.ClassName(classFile)
    if c and c.colorStr then return "|c" .. c.colorStr .. name .. "|r" end
    return name
end

function ns.PlayerClass()
    local _, classFile = UnitClass("player")
    return classFile
end

-------------------------------------------------------------------------------
--  Saved data
-------------------------------------------------------------------------------
local DEFAULT_SETTINGS = {
    arrowBags = true,
    arrowBank = true,
    arrowQuest = true,
    arrowMerchant = true,
    arrowLoot = true,
    arrowAH = true,
    arrowAtlas = true,
    arrowJournal = true,
    arrowCraft = true,
    arrowEnchant = true,
    arrowPos = "TOPRIGHT",
    arrowSize = 18,
    arrowColorMode = "profile",   -- "profile" | "accent" | "custom"
    arrowMulti = "each",          -- "best" (one arrow) | "each" (one per profile)
    arrowR = 0.15, arrowG = 1.0, arrowB = 0.15,
    tooltipScores = true,
    tooltipDelta = true,
    bestArmorOnly = true,
    countEnchants = false,
    showAllStats = false,
    minimapButton = true,
    minimapAngle = 210,
    ahMaxPrice = 20000,           -- AH Upgrades: max. price per item in copper (0 = no limit)
    ahLimitEff = false,           -- AH Upgrades: the max. price limits the effective cost instead
    ahProfile = nil,              -- AH Upgrades: profile id (nil = highest priority active profile)
    ahSort = "gain",              -- AH Upgrades, "Rank by": "gain" | "value" (score per gold) | "long" (score x levels per gold)
    ahBudget = 0,                 -- AH Upgrades: gold to spend on all slots together, in copper (0 = off)
    ahModelNew = true,            -- AH Upgrades: the model wears the upgrades
}

local db, cdb

function ns.DB() return db end
function ns.Settings() return db and db.settings end

-- Takeover from EUI-StatWeights: it loads before us (OptionalDeps), so its
-- saved data is there on our ADDON_LOADED. Copied once per account and once
-- per character; afterwards EUI-StatWeights is switched off for this character.
ns.migrated = nil   -- "account", "char" or nil (shown as a popup after login)
local function Migrate()
    if DestrozaStatWeightsDB == nil and type(EUIStatWeightsDB) == "table" then
        DestrozaStatWeightsDB = CopyTable(EUIStatWeightsDB)
        ns.migrated = "account"
    end
    if DestrozaStatWeightsCharDB == nil and type(EUIStatWeightsCharDB) == "table" then
        DestrozaStatWeightsCharDB = CopyTable(EUIStatWeightsCharDB)
        ns.migrated = ns.migrated or "char"
    end
end

function ns.OldAddonLoaded()
    return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("EUI-StatWeights") or false
end

local function InitDB()
    Migrate()
    DestrozaStatWeightsDB = DestrozaStatWeightsDB or {}
    db = DestrozaStatWeightsDB
    -- 2.15: AH Upgrades sorts by the biggest score by default. Once, in the
    -- settings and in every saved settings profile.
    if not db.ahSortGain then
        local function Gain(s) if type(s) == "table" and s.ahSort == "value" then s.ahSort = "gain" end end
        Gain(db.settings)
        for _, p in pairs(type(db.dzProfiles) == "table" and db.dzProfiles.list or {}) do Gain(p.settings) end
        db.ahSortGain = true
    end
    -- account-wide settings profiles: only the display settings, the stat profiles stay shared
    DestrozaProfiles.Init({ id = "statweights", title = "Destroza Upgrades", addon = ADDON_NAME,
        keys = { "settings" } }, db)
    db.version = 1
    db.profiles = db.profiles or {}
    db.nextId = db.nextId or 1
    db.settings = db.settings or {}
    -- 1.3 -> 1.4: "Use EUI Accent Color" became one of three color sources.
    if db.settings.arrowColorMode == nil and db.settings.arrowFollowAccent then
        db.settings.arrowColorMode = "accent"
    end
    db.settings.arrowFollowAccent = nil
    for k, v in pairs(DEFAULT_SETTINGS) do
        if db.settings[k] == nil then db.settings[k] = v end
    end
    -- Troll Spirit: first a multiplier, then a flat bonus setting; both gone
    -- now -- the bonus lives in the profile's own Spirit weight.
    local trollBonus = tonumber(db.settings.trollSpiritBonus) or 0.75
    db.settings.trollSpirit, db.settings.trollSpirit175, db.settings.trollSpirit15 = nil, nil, nil
    db.settings.trollSpiritBonus = nil
    -- "Warrior Immortal Puller" becomes "Troll Warrior Sustain": the troll
    -- bonus moves into its Spirit weight, Hp5 counts as much as Spirit's
    -- regeneration in combat (2.25 per 0.48 HP/5s -> 4.7). Once.
    if not db.trollSustain1 then
        for _, p in pairs(db.profiles or {}) do
            if p.name == "Warrior Immortal Puller" and p.weights then
                p.name = "Troll Warrior Sustain"
                if p.weights.Spirit then p.weights.Spirit = p.weights.Spirit + trollBonus end
                if p.levelScale and p.levelScale.Spirit then
                    local ls = p.levelScale.Spirit
                    ls.lo, ls.hi = (ls.lo or 0) + trollBonus, (ls.hi or 0) + trollBonus
                end
                p.weights.Hp5 = 4.7
            end
        end
        db.trollSustain1 = true
    end
    -- "Troll Warrior Sustain" tuned for standing in AoE pulls (per 1 % / point,
    -- measured in HP saved per 5 s against same-level mobs): avoidance and
    -- block up, Agility and Stamina up, Block Value down. Damage stats stay. Once.
    if not db.trollSustain2 then
        for _, p in pairs(db.profiles or {}) do
            if p.name == "Troll Warrior Sustain" and p.weights then
                local w = p.weights
                w.DodgeRating, w.ParryRating, w.BlockRating = 20, 20, 14
                w.Agility, w.Stamina, w.BlockValue = 1.3, 2.5, 0.2
            end
        end
        db.trollSustain2 = true
    end
    -- Armor 0.18 -> 0.13: each point is worth less the more armor you have
    -- already (a mid value for leveling). Once.
    if not db.trollSustain3 then
        for _, p in pairs(db.profiles or {}) do
            if p.name == "Troll Warrior Sustain" and p.weights then p.weights.Armor = 0.13 end
        end
        db.trollSustain3 = true
    end
    -- Warrior profiles: Spirit now falls 1 -> 0.4 instead of 1 -> 0 (health
    -- regeneration still counts at 60 for players who never eat). Once, and
    -- only where Spirit still has the old 1 -> 0 curve.
    if not db.spiritFloor04 then
        for _, p in pairs(db.profiles or {}) do
            local ls = p.class == "WARRIOR" and p.levelScale and p.levelScale.Spirit
            if ls and ls.lo == 1 and (ls.hi or 0) == 0 then ls.hi = 0.4 end
        end
        db.spiritFloor04 = true
    end
    -- WoW Forever patch: 1 Stamina now gives 15 health (was 10). Stamina in
    -- the tank / sustain / PvP warrior profiles x1.25 (not the full x1.5:
    -- armor, dodge and parry also gain, since they scale with total health).
    -- Once; plain weights and level-scaled ones.
    if not db.stamina15 then
        local NAMES = { ["Troll Warrior Sustain"] = true, ["Warrior Protection"] = true, ["Warrior Arms PvP"] = true }
        local function Up(v)
            if type(v) ~= "number" then return v end
            v = v * 1.25
            local step = v < 1 and 0.05 or 0.1
            return math.floor(v / step + 0.5) * step
        end
        for _, p in pairs(db.profiles or {}) do
            if p.name and NAMES[p.name] then
                if p.weights and p.weights.Stamina then p.weights.Stamina = Up(p.weights.Stamina) end
                local ls = p.levelScale and p.levelScale.Stamina
                if ls then ls.lo, ls.hi = Up(ls.lo), Up(ls.hi) end
            end
        end
        db.stamina15 = true
    end
    -- "Warrior Protection" at 60: the offensive weights from Naowh's simmed
    -- Forever defaults (MythicSim threat sim, in Stamina = 1, here x2.9 =
    -- our Stamina at 60), Defense halfway to Naowh's (1.3 -> 2.8). Survival
    -- weights and Agility (it carries dodge/armor here) stay. Level 1-54
    -- keep their weights: Strength and Attack Power become level-scaled
    -- from 55 like the others.
    if not db.naowhProt1 then
        for _, p in pairs(db.profiles or {}) do
            if p.name == "Warrior Protection" and p.class == "WARRIOR" and p.weights then
                p.levelScale = p.levelScale or {}
                local ls = p.levelScale
                local function Late(stat, hi)
                    if ls[stat] then ls[stat].hi = hi
                    else
                        local lo = p.weights[stat] or 0
                        ls[stat] = { lo = lo, hi = hi, from = 55 }
                    end
                end
                Late("Strength", 1.9)
                Late("Ap", 0.84)
                Late("HitRating", 23.2)
                Late("CritRating", 20.3)
                Late("HasteRating", 12.2)
                Late("ExpertiseRating", 78.9)
                Late("MeleeDps", 11.6)
                Late("DefenseRating", 2.8)
            end
        end
        db.naowhProt1 = true
    end
    -- "Warrior Protection": Attack Power back to 1 at 60 (it was 0.84 after
    -- naowhProt1). Every level-60 weight x1/0.84, so all ratios stay; plain
    -- weights become level-scaled from 55 (level 1-54 unchanged).
    if not db.naowhProt2 then
        local f = 1 / 0.84
        local function R(v) return math.floor(v * f * 100 + 0.5) / 100 end
        for _, p in pairs(db.profiles or {}) do
            if p.name == "Warrior Protection" and p.class == "WARRIOR" and p.weights and db.naowhProt1 then
                p.levelScale = p.levelScale or {}
                local ls = p.levelScale
                for _, v in pairs(ls) do if type(v.hi) == "number" then v.hi = R(v.hi) end end
                for stat, w in pairs(p.weights) do
                    if type(w) == "number" and w ~= 0 and not ls[stat] and ns.LEVEL_SCALED and ns.LEVEL_SCALED[stat] then
                        ls[stat] = { lo = w, hi = R(w), from = 55 }
                    end
                end
                if ls.Ap then ls.Ap.hi = 1 end
            end
        end
        db.naowhProt2 = true
    end
    -- "Warrior Protection" at 60: survival weights from a WoWSims-style
    -- tank sim ("Pre-BiS - Offensive": threat and mitigation mixed, EP in
    -- Attack Power = 1). Offense and Hit stay (the sim's gear sat at the hit
    -- cap, so it measured hit near 0). Level 1-54 unchanged.
    if not db.simProt1 then
        for _, p in pairs(db.profiles or {}) do
            if p.name == "Warrior Protection" and p.class == "WARRIOR" and p.weights then
                p.levelScale = p.levelScale or {}
                local ls = p.levelScale
                local function Set(stat, hi)
                    if ls[stat] then ls[stat].hi = hi
                    else ls[stat] = { lo = p.weights[stat] or 0, hi = hi, from = 55 } end
                end
                Set("Stamina", 4.26)
                Set("Armor", 0.33)
                Set("DodgeRating", 4.89)
                Set("ParryRating", 9.44)
                Set("DefenseRating", 2)
                Set("BlockRating", 0)
                Set("BlockValue", 2.89)
                Set("Hp5", 0.48)
            end
        end
        db.simProt1 = true
    end
    -- "Warrior Protection" at 60: the offensive weights from the same tank
    -- sim too (Strength, Agility, Crit, Haste, Expertise). Hit stays (the
    -- sim was at the hit cap), Weapon DPS stays (the sim's 5.2 is far below
    -- every other source). Level 1-54 unchanged.
    if not db.simProt2 then
        for _, p in pairs(db.profiles or {}) do
            if p.name == "Warrior Protection" and p.class == "WARRIOR" and p.weights then
                p.levelScale = p.levelScale or {}
                local ls = p.levelScale
                local function Set(stat, hi)
                    if ls[stat] then ls[stat].hi = hi
                    else ls[stat] = { lo = p.weights[stat] or 0, hi = hi, from = 55 } end
                end
                Set("Strength", 2.3)
                Set("Agility", 2.22)
                Set("CritRating", 22.8)
                Set("HasteRating", 10)
                Set("ExpertiseRating", 131)
            end
        end
        db.simProt2 = true
    end
    -- "Warrior Protection": Expertise at 60 131 -> 65 per 1%. The sim sat at
    -- the hit cap and put all leftover value on Expertise; 1% Expertise takes
    -- 1% off both dodge and parry (about 2x Hit = 55) plus a little for the
    -- boss's parry haste. Only where it still holds the sim's 131.
    if not db.protExpertise65 then
        for _, p in pairs(db.profiles or {}) do
            if p.name == "Warrior Protection" and p.class == "WARRIOR" then
                local e = p.levelScale and p.levelScale.ExpertiseRating
                if e and e.hi == 131 then e.hi = 65 end
                if p.weights and p.weights.ExpertiseRating == 131 then p.weights.ExpertiseRating = 65 end
            end
        end
        db.protExpertise65 = true
    end
    -- "Warrior Arms" at 60: a WoWSims-style DPS sim ("Pre-BiS - Arms",
    -- Attack Power = 1, under the hit cap). Weapon DPS: 14 (any weapon) +
    -- 2.71 (two-hander) = the sim's 16.71. Stats the sim doesn't weigh stay.
    if not db.simArms1 then
        for _, p in pairs(db.profiles or {}) do
            if p.name == "Warrior Arms" and p.class == "WARRIOR" and p.weights then
                p.levelScale = p.levelScale or {}
                local ls = p.levelScale
                local function Set(stat, hi)
                    if ls[stat] then ls[stat].hi = hi
                    else ls[stat] = { lo = p.weights[stat] or 0, hi = hi, from = 55 } end
                end
                Set("Strength", 2.2)
                Set("Agility", 1.76)
                Set("HitRating", 50.3)
                Set("CritRating", 32.48)
                Set("HasteRating", 12.9)
                Set("ExpertiseRating", 15.7)
                Set("TwoHandDps", 2.71)
            end
        end
        db.simArms1 = true
    end
    -- New stat "Damage on Block": every Warrior tank profile (example
    -- "Warrior Protection" or a name with "prot" / "tank") gets weight 1.0.
    -- Once, and only where the profile has no value for it yet.
    if not db.blockDamage2 then
        for _, p in pairs(db.profiles or {}) do
            local n = (p.name or ""):lower()
            local isProt = p.class == "WARRIOR" and ((p.example and p.example.name == "Warrior Protection")
                or n:find("prot", 1, true) or n:find("tank", 1, true))
            if isProt and p.weights and p.weights.BlockDamage == nil
                and not (p.levelScale and p.levelScale.BlockDamage)
                and not (p.ignore and p.ignore.BlockDamage) then
                p.weights.BlockDamage = 1
            end
        end
        db.blockDamage2 = true
        db.blockDamage1 = nil
    end
    -- New stat "Damage when Struck": the same tank profiles get weight 2.0
    -- (it hits every attacker, no block needed). Once, only where unset.
    if not db.struckDamage1 then
        for _, p in pairs(db.profiles or {}) do
            local n = (p.name or ""):lower()
            local isProt = p.class == "WARRIOR" and ((p.example and p.example.name == "Warrior Protection")
                or n:find("prot", 1, true) or n:find("tank", 1, true))
            if isProt and p.weights and p.weights.StruckDamage == nil
                and not (p.levelScale and p.levelScale.StruckDamage)
                and not (p.ignore and p.ignore.StruckDamage) then
                p.weights.StruckDamage = 2
            end
        end
        db.struckDamage1 = true
    end
    -- Warrior tank profiles carry a shield: off-hand weapons are excluded.
    -- Their DPS used to outscore every shield. Once, unless you gave them a
    -- weight yourself.
    if not db.protNoOffHand then
        for _, p in pairs(db.profiles or {}) do
            local n = (p.name or ""):lower()
            local isTank = p.class == "WARRIOR" and ((p.example and p.example.name == "Warrior Protection")
                or n:find("prot", 1, true) or n:find("tank", 1, true) or n == "troll warrior sustain")
            local w = p.weights or {}
            if isTank and not w.IsOffHand and not w.OffHandDps and not (p.ignore and p.ignore.IsShield) then
                p.ignore = p.ignore or {}
                p.ignore.IsOffHand = true
            end
        end
        db.protNoOffHand = true
    end
    DestrozaStatWeightsCharDB = DestrozaStatWeightsCharDB or {}
    cdb = DestrozaStatWeightsCharDB
    cdb.active = cdb.active or {}
    -- Drop activations of profiles that no longer exist.
    for id in pairs(cdb.active) do
        if not db.profiles[id] then cdb.active[id] = nil end
    end
    -- Profiles from before 1.4 get a color of their own.
    for _, id in ipairs(ns.SortedProfileIds()) do
        local p = db.profiles[id]
        if not p.color then p.color = ns.NextColor() end
        if not p.priority then p.priority = 5 end
        if p.ignore and p.ignore.TwoHandDps then
            p.ignore.TwoHandDps = nil
            p.ignore.IsTwoHand = true
        end
    end
    -- Example profiles: each one is created once (a deleted one stays deleted;
    -- one added in an update still arrives). An example you never edited is
    -- brought up to date when its weights change in an update.
    db.seededExamples = db.seededExamples or {}
    if db.seeded then db.seededExamples["Warrior Protection"] = true; db.seeded = nil end
    for _, ex in ipairs(ns.EXAMPLE_PROFILES) do
        local name, classFile, weights, ignore = ns.ParseScaleTag(ex.tag)
        local scale = name and ns.TakeLevelScale(weights)
        if name and not db.seededExamples[name] then
            db.seededExamples[name] = true
            local id = ns.CreateProfile(name, classFile, weights, ignore)
            db.profiles[id].levelScale = scale
            local c = ns.EXAMPLE_COLORS[name]
            if c then db.profiles[id].color = { r = c[1], g = c[2], b = c[3] } end
            db.profiles[id].example = { name = name, v = ex.v }
        elseif name then
            for _, p in pairs(db.profiles) do
                local e = p.example
                -- 1.4 and older seeded without a marker: an exact match is untouched
                if not e and p.name == name and ex.prev then
                    local _, _, pw, pig = ns.ParseScaleTag(ex.prev)
                    if ns.SameWeights(p, pw, pig) then e = { name = name, v = ex.v - 1 }; p.example = e end
                end
                if e and e.name == name and e.v < ex.v then
                    p.weights, p.ignore, p.levelScale = weights, ignore, scale
                    e.v = ex.v
                end
            end
        end
    end
    -- 1.20.1: brighter example colors. Only colors nobody changed by hand.
    for _, p in pairs(db.profiles) do
        local key = (p.example and p.example.name) or p.name
        local o, n, c = ns.OLD_EXAMPLE_COLORS[key], ns.EXAMPLE_COLORS[key], p.color
        if o and n and c and math.abs(c.r - o[1]) < 0.01 and math.abs(c.g - o[2]) < 0.01
            and math.abs(c.b - o[3]) < 0.01 then
            p.color = { r = n[1], g = n[2], b = n[3] }
        end
    end
    -- A character seen for the first time starts with every profile of its class on.
    local me = ns.PlayerClass()
    if not cdb.initialized then
        cdb.initialized = true
        for id, p in pairs(db.profiles) do
            local pvp = p.example and ((ns.PVP_EXAMPLES and ns.PVP_EXAMPLES[p.example.name])
                or (ns.OFF_EXAMPLES and ns.OFF_EXAMPLES[p.example.name]))
            if p.class == me and not pvp then cdb.active[id] = true end
        end
    else
        -- Example profiles added in a later update (ex.added): switched on
        -- once on an existing character of their class -- but only when it
        -- has no active profile of its class yet. A character that already
        -- uses a profile keeps its choice; new specs are then switched on by
        -- hand on the Profiles page (no flood of arrows from three specs).
        local seen = cdb.exampleGen or 1
        local added = {}
        for _, ex in ipairs(ns.EXAMPLE_PROFILES) do
            local exName = ex.tag:match('"([^"]+)"')
            if (ex.added or 1) > seen and not ex.pvp and not ex.off then added[exName] = true end
        end
        local hasActive = false
        for id in pairs(cdb.active) do
            local p = db.profiles[id]
            if p and p.class == me then hasActive = true; break end
        end
        if not hasActive then
            for id, p in pairs(db.profiles) do
                if p.class == me and p.example and added[p.example.name] then cdb.active[id] = true end
            end
        end
    end
    cdb.exampleGen = ns.EXAMPLE_GEN
end

-- Example profiles, created once on first load (Pawn scale tags).
-- Warrior Protection: Attack Power = 1.0, everything else in AP equivalents
-- (2 AP per Strength, 1 DPS per 14 AP), ranked after the "Balanced" Forever
-- prot priority: Stamina > Expertise > Hit > Strength > Agility/Crit >
-- raw avoidance > Haste > Armor.
ns.EXAMPLE_PROFILES = {
    -- Warrior Protection (v4): Attack Power = 1.0, everything else in AP
    -- equivalents. Forever "Balanced" prot priority: Stamina > Expertise >
    -- Hit > Strength > Agility/Crit > raw avoidance > Haste > Armor.
    -- Level scaling from the user's in-game measurements (5 Agility per 1%
    -- crit at level 10, ~10.5 at 30, 20 at 60) and a damage model where half
    -- the damage is Revenge (0.48 AP): Agility 2.2 -> 1.4 (its crit + dodge
    -- per point shrink with the level), Crit 0 -> 12 (1% crit is worth more
    -- AP the more damage you do). Spirit 1 -> 0, resistances as tie-breakers,
    -- two-handers excluded.
    -- v5: Hit 6 -> 24, Expertise 6 -> 26, Haste 2 -> 10 (a rating point buys
    -- more % early, but each % is worth far less AP while damage is small;
    -- Hit / Expertise keep a little more early value for threat), Held In
    -- Off-hand excluded (prot needs the shield).
    -- v6: level 60 ends checked against WoWSims Forever (Pre-BiS Threat) and
    -- WoWSims TBC (P1 BiS): Strength 2 -> 2.2 (2 AP + Blessing of Kings +
    -- a little Block Value), Agility at 60 1.4 -> 1.7, Expertise at 60
    -- 26 -> 50 (1% lowers both dodge AND parry), Crit at 60 12 -> 18, Haste
    -- at 60 10 -> 14, Block Value 0.3 -> 2 (Shield Slam + every block),
    -- Armor 0.05 -> 0.1. Dodge / Parry 14 -> 7 (they give rage on Forever,
    -- so not 0 like in the sims), Block 10 -> 3 (Shield Block covers it).
    -- Defense now scales 0.5 -> 1.3: a trap while leveling, worth more at 60
    -- for crit immunity, but always below Agility. Stamina and Hit unchanged.
    -- v7: leveling is all about damage, the level 60 ends stay as in v6.
    -- Tank stats use the late curve: they hold a low leveling weight until
    -- 55 and climb to their raid weight over the last five levels:
    -- Stamina 0.6 -> 2.3, Defense 0.1 -> 1.3, Dodge / Parry 2 -> 7,
    -- Block 1 -> 3, Block Value 0.3 -> 2, Armor 0.02 -> 0.1, Expertise
    -- 6 -> 50 (the parry part only counts in front of a boss). Melee DPS
    -- 14 -> 8 late (the weapon drives white hits, Heroic Strike, Revenge and
    -- rage while leveling), Hp5 1.5 -> 1 late (less eating between pulls).
    -- Damage stats stay linear: Hit 6 -> 24, Crit 0 -> 4 at level 1 (-> 18),
    -- Haste 2 -> 14, Agility 2.2 -> 1.7.
    { v = 7, tag = '( Pawn: v1: "Warrior Protection": Class=Warrior, ApLevel1=1, ApLevel60=1, ApLateFrom=55, StrengthLevel1=2.2, StrengthLevel60=2.3, StrengthLateFrom=55, '
    .. 'StaminaLevel1=0.75, StaminaLevel60=4.26, StaminaLateFrom=55, '
    .. 'MeleeDpsLevel1=14, MeleeDpsLevel60=13.81, MeleeDpsLateFrom=55, '
    .. 'ExpertiseRatingLevel1=6, ExpertiseRatingLevel60=65, ExpertiseRatingLateFrom=55, '
    .. 'HitRatingLevel1=6, HitRatingLevel60=27.62, CritRatingLevel1=4, CritRatingLevel60=22.8, '
    .. 'HasteRatingLevel1=2, HasteRatingLevel60=10, AgilityLevel1=2.2, AgilityLevel60=2.22, '
    .. 'DefenseRatingLevel1=0.1, DefenseRatingLevel60=2, DefenseRatingLateFrom=55, '
    .. 'DodgeRatingLevel1=2, DodgeRatingLevel60=4.89, DodgeRatingLateFrom=55, '
    .. 'ParryRatingLevel1=2, ParryRatingLevel60=9.44, ParryRatingLateFrom=55, '
    .. 'BlockRatingLevel1=1, BlockRatingLevel60=0, BlockRatingLateFrom=55, '
    .. 'BlockValueLevel1=0.3, BlockValueLevel60=2.89, BlockValueLateFrom=55, '
    .. 'ArmorLevel1=0.02, ArmorLevel60=0.33, ArmorLateFrom=55, '
    .. 'Hp5Level1=1.5, Hp5Level60=0.48, Hp5LateFrom=55, '
    .. 'FireResist=0.05, NatureResist=0.05, FrostResist=0.05, ShadowResist=0.05, ArcaneResist=0.05, '
    .. 'BlockDamageLevel1=1, BlockDamageLevel60=1.19, BlockDamageLateFrom=55, StruckDamageLevel1=2, StruckDamageLevel60=2.38, StruckDamageLateFrom=55, IsTwoHand=X, IsFrill=X, IsOffHand=X, SpiritLevel1=1, SpiritLevel60=0.48 )' },
    -- Warrior Fury (v4): damage first. Same model as Protection, but more of
    -- the damage comes from the weapons (white hits, Whirlwind) and crits also
    -- feed Flurry and rage, so Hit / Crit / Expertise / Haste are worth more
    -- and all of them grow with the level: Hit 0 -> 22, Crit 0 -> 20,
    -- Expertise 0 -> 18, Haste 0 -> 12. Agility is mostly crit here (dodge
    -- barely counts): 0.8 -> 1.2. Dual wield: Melee DPS 11 for any
    -- one-hander, +3 Main Hand / Two-Hand (= 14 AP per DPS), -4 Off Hand
    -- (= 7). Defensive stats a little, resistances and Ranged DPS as
    -- tie-breakers, Spirit 1 -> 0, shields excluded.
    -- v5: Held In Off-hand excluded (the off hand is a weapon).
    { v = 5, tag = '( Pawn: v1: "Warrior Fury": Class=Warrior, Ap=1, Strength=2, '
    .. 'MeleeDps=11, MainHandDps=3, TwoHandDps=3, OffHandDps=-4, RangedDps=0.5, '
    .. 'Stamina=0.5, Armor=0.01, DefenseRating=0.1, DodgeRating=2, ParryRating=1.5, Hp5=0.3, '
    .. 'FireResist=0.05, NatureResist=0.05, FrostResist=0.05, ShadowResist=0.05, ArcaneResist=0.05, '
    .. 'IsShield=X, IsFrill=X, AgilityLevel1=0.8, AgilityLevel60=1.2, HitRatingLevel1=0, HitRatingLevel60=22, '
    .. 'CritRatingLevel1=0, CritRatingLevel60=20, ExpertiseRatingLevel1=0, ExpertiseRatingLevel60=18, '
    .. 'HasteRatingLevel1=0, HasteRatingLevel60=12, SpiritLevel1=1, SpiritLevel60=0.4 )' },
    -- Warlock Affliction (v1, mobalytics Forever leveling guide): Spell Power
    -- = 1.0. Guide priority: Spell Power > Hit > Intellect > Stamina > Crit >
    -- Spirit > Haste. Almost all damage is Shadow (Corruption, Bane of Agony,
    -- Drain Life, Shadow Bolt), only Immolate is Fire: Shadow 0.95, Fire 0.2.
    -- Healing 0 ("damage and healing" items already count as Spell Damage).
    -- Percent stats grow with the level, because 1% of a small spell is only
    -- a point or two of damage early on, while a few Spell Power are a big
    -- share of it: Hit 1 -> 14, Crit 0.5 -> 9 (DoTs and Drains can crit),
    -- Casting Speed 0.3 -> 4 (does not speed up DoTs or channels).
    -- Wand DPS 4 -> 0.3: the wand is a large part of the damage until the
    -- 30s, later only a stat stick. Stamina 0.5 -> 0.4 (Drain Tanking,
    -- Life Tap), Spirit 0.3 -> 0.1, resistances as tie-breakers.
    { v = 1, tag = '( Pawn: v1: "Warlock Affliction": Class=Warlock, SpellDamage=1, '
    .. 'ShadowSpellDamage=0.95, FireSpellDamage=0.2, Intellect=0.4, Mp5=0.8, Hp5=0.5, '
    .. 'SpellPenetration=0.2, Armor=0.02, '
    .. 'FireResist=0.05, NatureResist=0.05, FrostResist=0.05, ShadowResist=0.05, ArcaneResist=0.05, '
    .. 'SpellHitRatingLevel1=1, SpellHitRatingLevel60=14, SpellCritRatingLevel1=0.5, SpellCritRatingLevel60=9, '
    .. 'SpellHasteRatingLevel1=0.3, SpellHasteRatingLevel60=4, StaminaLevel1=0.5, StaminaLevel60=0.4, '
    .. 'SpiritLevel1=0.3, SpiritLevel60=0.1, RangedDpsLevel1=4, RangedDpsLevel60=0.3 )' },
    -- Warlock Demonology (v1, mobalytics Forever leveling guide, pet build
    -- 20/31/0 with Soul Link): same model as Affliction, Spell Power = 1.0.
    -- The demon inherits part of your Stamina and Intellect and Soul Link
    -- shares damage with it, so Stamina 0.6 -> 0.5 and Intellect 0.45 count
    -- more. More of the damage comes from the pet, so your own Hit / Crit /
    -- Casting Speed count a little less: Hit 1 -> 12, Crit 0.5 -> 7, Casting
    -- Speed 0.3 -> 3. Wand and the rest as in Affliction.
    -- v2 (patch Nov 2): a demon gets only 2 health per point of your
    -- Stamina (was 7.5), so Stamina goes back to the Affliction values
    -- (0.5 -> 0.4).
    { v = 2, tag = '( Pawn: v1: "Warlock Demonology": Class=Warlock, SpellDamage=1, '
    .. 'ShadowSpellDamage=0.95, FireSpellDamage=0.2, Intellect=0.45, Mp5=0.8, Hp5=0.5, '
    .. 'SpellPenetration=0.2, Armor=0.03, '
    .. 'FireResist=0.05, NatureResist=0.05, FrostResist=0.05, ShadowResist=0.05, ArcaneResist=0.05, '
    .. 'SpellHitRatingLevel1=1, SpellHitRatingLevel60=12, SpellCritRatingLevel1=0.5, SpellCritRatingLevel60=7, '
    .. 'SpellHasteRatingLevel1=0.3, SpellHasteRatingLevel60=3, StaminaLevel1=0.5, StaminaLevel60=0.4, '
    .. 'SpiritLevel1=0.3, SpiritLevel60=0.1, RangedDpsLevel1=4, RangedDpsLevel60=0.3 )' },
    -- Mage Frost (v1, mobalytics Forever leveling guide): Spell Power = 1.0.
    -- Guide priority: Spell Hit (up to 17%) > Spell Power > Spell Crit >
    -- Casting Speed > Intellect > Spirit > Stamina. Frostbolt, Ice Lance and
    -- Blizzard are Frost: Frost 1.0, Fire / Arcane 0.15 (Fire Blast, Arcane
    -- Missiles procs, Arcane Explosion). Percent stats grow with the level
    -- like on the Warlock: Hit 1 -> 16, Crit 0.6 -> 11 (Shatter, Ice Shards),
    -- Casting Speed 0.4 -> 6. Intellect 0.5, Spirit 0.35 -> 0.1 (a lot of
    -- drinking while leveling), Stamina 0.4 -> 0.2, wand 4 -> 0.3.
    -- v2: Precision 2/3 already gives 4% hit (no misses on same-level
    -- mobs), so hit on gear is worth little while leveling: Hit 1 -> 16
    -- becomes 0.5 -> 6.
    { v = 2, tag = '( Pawn: v1: "Mage Frost": Class=Mage, SpellDamage=1, '
    .. 'FrostSpellDamage=1, FireSpellDamage=0.15, ArcaneSpellDamage=0.15, Intellect=0.5, Mp5=1, Hp5=0.3, '
    .. 'SpellPenetration=0.2, Armor=0.02, '
    .. 'FireResist=0.05, NatureResist=0.05, FrostResist=0.05, ShadowResist=0.05, ArcaneResist=0.05, '
    .. 'SpellHitRatingLevel1=0.5, SpellHitRatingLevel60=6, SpellCritRatingLevel1=0.6, SpellCritRatingLevel60=11, '
    .. 'SpellHasteRatingLevel1=0.4, SpellHasteRatingLevel60=6, StaminaLevel1=0.4, StaminaLevel60=0.2, '
    .. 'SpiritLevel1=0.35, SpiritLevel60=0.1, RangedDpsLevel1=4, RangedDpsLevel60=0.3 )' },
    -- Shaman Enhancement (v1, mobalytics Forever leveling guide): Attack
    -- Power = 1.0. Guide priority: Crit > Strength > Intellect > Attack
    -- Power > Agility > Spell Power > Spirit > Hit. Crit 3 -> 22 (Flurry,
    -- Elemental Devastation). Intellect 0.6 -> 1.3: mana early, then Mental
    -- Dexterity turns it into Attack Power. Agility 0.9 (below AP in the
    -- guide). Spell Power for shocks and Maelstrom Lightning Bolts: Spell
    -- Damage 0.5, Nature +0.3, Fire +0.2 for school items. Two-handers first
    -- (Windfury, Stormstrike): Melee DPS 14, Two-Hand +2, slow two-handers
    -- preferred (+6 per second of speed). Shields and off-hand items
    -- excluded. Mana is the big problem: Mp5 1.5, Spirit 0.5 -> 0.4.
    -- Hit 0.5 -> 12 (not a priority while leveling).
    -- v2 (patch Nov 2): Mental Dexterity now turns 150% of Intellect into
    -- Attack Power (was 100%): Intellect 0.6 -> 1.3 becomes 0.8 -> 1.8.
    { v = 2, tag = '( Pawn: v1: "Shaman Enhancement": Class=Shaman, Ap=1, Strength=2, Agility=0.9, '
    .. 'SpellDamage=0.5, NatureSpellDamage=0.3, FireSpellDamage=0.2, Mp5=1.5, Hp5=0.5, '
    .. 'MeleeDps=14, TwoHandDps=2, TwoHandSpeed=6, Armor=0.03, DodgeRating=2, '
    .. 'FireResist=0.05, NatureResist=0.05, FrostResist=0.05, ShadowResist=0.05, ArcaneResist=0.05, '
    .. 'IsShield=X, IsFrill=X, CritRatingLevel1=3, CritRatingLevel60=22, IntellectLevel1=0.8, IntellectLevel60=1.8, '
    .. 'HitRatingLevel1=0.5, HitRatingLevel60=12, ExpertiseRatingLevel1=1, ExpertiseRatingLevel60=12, '
    .. 'HasteRatingLevel1=2, HasteRatingLevel60=14, StaminaLevel1=0.6, StaminaLevel60=0.4, '
    .. 'SpiritLevel1=0.5, SpiritLevel60=0.4 )' },
    -- Druid Feral (v1, mobalytics Forever leveling guide): Attack Power =
    -- 1.0. Guide: weapon damage is the single biggest stat (normalized in
    -- forms, so speed does not matter): Melee DPS 14 (= 14 AP per DPS).
    -- "1 Strength = 1 Agility = 2 Attack Power" while leveling. Feral Attack
    -- Power 1. Stamina & Spirit next for sustain (0.7 and 0.6 -> 0.2), then
    -- Intellect 0.2, Spell Damage / Healing barely. Hit and Crit "1% is
    -- roughly 10-11 Strength": 14 -> 22, Expertise 4 -> 16, Attack Speed
    -- 2 -> 10. A little armor and dodge for Bear Form.
    { v = 1, tag = '( Pawn: v1: "Druid Feral": Class=Druid, Ap=1, FeralAp=1, Strength=2, Agility=2, '
    .. 'MeleeDps=14, Stamina=0.7, Intellect=0.2, SpellDamage=0.1, Healing=0.05, Mp5=0.8, Hp5=0.5, '
    .. 'Armor=0.03, DodgeRating=3, '
    .. 'FireResist=0.05, NatureResist=0.05, FrostResist=0.05, ShadowResist=0.05, ArcaneResist=0.05, '
    .. 'HitRatingLevel1=14, HitRatingLevel60=22, CritRatingLevel1=14, CritRatingLevel60=22, '
    .. 'ExpertiseRatingLevel1=4, ExpertiseRatingLevel60=16, HasteRatingLevel1=2, HasteRatingLevel60=10, '
    .. 'SpiritLevel1=0.6, SpiritLevel60=0.2 )' },
    -- Rogue Combat (v1, mobalytics Forever leveling guide): Attack Power =
    -- 1.0. Guide priority: Agility > Strength > Attack Power > Stamina, then
    -- Hit > Expertise > Crit. Agility = 1 AP + crit + dodge: about 2 AP all
    -- the way (more crit per point early, but each % is worth more later).
    -- Strength 1.1 (1 AP + Blessing of Kings). Hit 2 -> 24 (dual wield misses
    -- a lot, auto attacks are most of the damage, worth it past 8%),
    -- Expertise 1 -> 20, Crit 1 -> 18 (no Lethality while leveling), Attack
    -- Speed 1 -> 14. Weapons: Melee DPS 12 for any one-hander (14 AP per DPS
    -- minus the off hand's lower share), Main Hand only +4 and a slow one
    -- preferred (Sinister Strike), Off Hand only -5 and a fast one preferred.
    -- Parry 4 (feeds Riposte), Dodge 3, Stamina 0.6 -> 0.3, Spirit 0.5 -> 0,
    -- Held In Off-hand excluded.
    -- v2 (patch Nov 2): Shank (level 24, 10 s cooldown) hits with the off
    -- hand, so Off Hand only goes from -5 to -3 (= 9 AP per DPS).
    { v = 2, tag = '( Pawn: v1: "Rogue Combat": Class=Rogue, Ap=1, Strength=1.1, Agility=2, '
    .. 'MeleeDps=12, MainHandDps=4, OffHandDps=-3, MainHandSpeed=6, OffHandSpeed=-2, RangedDps=0.5, '
    .. 'DodgeRating=3, ParryRating=4, DefenseRating=0.2, Armor=0.02, Hp5=0.5, '
    .. 'FireResist=0.05, NatureResist=0.05, FrostResist=0.05, ShadowResist=0.05, ArcaneResist=0.05, '
    .. 'IsFrill=X, HitRatingLevel1=2, HitRatingLevel60=24, ExpertiseRatingLevel1=1, ExpertiseRatingLevel60=20, '
    .. 'CritRatingLevel1=1, CritRatingLevel60=18, HasteRatingLevel1=1, HasteRatingLevel60=14, '
    .. 'StaminaLevel1=0.6, StaminaLevel60=0.3, SpiritLevel1=0.5, SpiritLevel60=0 )' },
}
-- Paladin Retribution (v1, added in 1.19.1; Forever leveling guides by Method,
-- Warcraft Tavern, Leprestore, wow.gg): Attack Power = 1.0. A slow two-hander
-- first: Melee DPS 14 (= 14 AP per DPS), Two-Hand +2, slow ones preferred
-- (+4 per second of speed: Seal of Command procs per hit). Strength 2.2
-- (2 AP + Kings / Divine Strength). Seals, Judgement and Holy Strike scale
-- with Spell Power: Spell Damage 0.6, Holy +0.6 for Holy-only items.
-- Intellect 0.4 -> 0.6 (mana, Champion of the Light turns it into Spell
-- Power), Mp5 1.2, Spirit 0.4 -> 0.1. Healing 0.1 for some off-healing.
-- Percent stats grow with the level like on the Warrior: Crit 3 -> 20
-- (Vengeance), Hit 1 -> 20, Expertise 1 -> 16, Attack Speed 1 -> 10.
-- Agility 1.2 -> 0.9 (crit only, no AP for paladins). Shields and
-- off-hand items excluded.
table.insert(ns.EXAMPLE_PROFILES, { v = 1, added = 2, tag = '( Pawn: v1: "Paladin Retribution": Class=Paladin, Ap=1, Strength=2.2, '
    .. 'MeleeDps=14, TwoHandDps=2, TwoHandSpeed=4, SpellDamage=0.6, HolySpellDamage=0.6, Healing=0.1, '
    .. 'Stamina=0.5, Mp5=1.2, Hp5=0.5, Armor=0.02, DefenseRating=0.2, DodgeRating=2, ParryRating=2, '
    .. 'FireResist=0.05, NatureResist=0.05, FrostResist=0.05, ShadowResist=0.05, ArcaneResist=0.05, '
    .. 'IsShield=X, IsFrill=X, AgilityLevel1=1.2, AgilityLevel60=0.9, IntellectLevel1=0.4, IntellectLevel60=0.6, '
    .. 'CritRatingLevel1=3, CritRatingLevel60=20, HitRatingLevel1=1, HitRatingLevel60=20, '
    .. 'ExpertiseRatingLevel1=1, ExpertiseRatingLevel60=16, HasteRatingLevel1=1, HasteRatingLevel60=10, '
    .. 'SpiritLevel1=0.4, SpiritLevel60=0.1 )' })

-- Warrior Arms (v1, added in 1.19.2; Forever guides by Warcraft Tavern,
-- wow.gg, Method): same Attack Power = 1.0 model as Fury, but two-handers
-- only. Mortal Strike, Overpower and Slam hit with the weapon's damage per
-- swing: Melee DPS 14 (= 14 AP per DPS), Two-Hand +2 (Two-Handed
-- Specialization) and slow two-handers preferred (+4 per second of speed).
-- Crit is the top secondary stat (double rage on crit, Deep Wounds, Impale):
-- 0 -> 24. Hit 0 -> 20 (a two-hander needs only 8% vs. bosses, less than
-- dual wield), Expertise 0 -> 16, Attack Speed 0 -> 8 (fewer, bigger swings
-- are the point). Agility 0.8 -> 1.2 (crit), defensive stats a little,
-- resistances as tie-breakers, Spirit 1 -> 0. Shields, held-in-off-hand
-- items and off-hand weapons excluded.
table.insert(ns.EXAMPLE_PROFILES, { v = 1, added = 3, tag = '( Pawn: v1: "Warrior Arms": Class=Warrior, Ap=1, StrengthLevel1=2, StrengthLevel60=2.2, StrengthLateFrom=55, '
    .. 'MeleeDps=14, TwoHandDpsLevel1=2, TwoHandDpsLevel60=2.71, TwoHandDpsLateFrom=55, TwoHandSpeed=4, RangedDps=0.5, '
    .. 'Stamina=0.5, Armor=0.01, DefenseRating=0.1, DodgeRating=2, ParryRating=1.5, Hp5=0.3, '
    .. 'FireResist=0.05, NatureResist=0.05, FrostResist=0.05, ShadowResist=0.05, ArcaneResist=0.05, '
    .. 'IsShield=X, IsFrill=X, IsOffHand=X, AgilityLevel1=0.8, AgilityLevel60=1.76, HitRatingLevel1=0, HitRatingLevel60=50.3, '
    .. 'CritRatingLevel1=0, CritRatingLevel60=32.48, ExpertiseRatingLevel1=0, ExpertiseRatingLevel60=15.7, '
    .. 'HasteRatingLevel1=0, HasteRatingLevel60=12.9, SpiritLevel1=1, SpiritLevel60=0.4 )' })

-- Mage Fire (v1, added in 1.19.3; Warcraft Tavern, wow.gg Forever guides):
-- same model as Frost, Spell Power = 1.0. Guide priority: Hit > Spell Power
-- > Crit > Casting Speed > Intellect > Spirit > Mp5. Fireball, Pyroblast,
-- Fire Blast, Scorch and Flamestrike are Fire: Fire 1.0; Arcane 0.2 (Arcane
-- Blast / Missiles procs in the Fire build), Frost 0.1. Crit counts more
-- than for Frost (Ignite, Heating Up -> Pyroblast, Critical Mass):
-- 0.8 -> 14. Hit 1 -> 14 (17% vs. bosses, Precision covers part, not 6
-- like Frost's 2/3), Casting Speed 0.4 -> 6. Intellect 0.5, Spirit 0.35 ->
-- 0.15, Stamina 0.4 -> 0.2, wand 4 -> 0.3.
table.insert(ns.EXAMPLE_PROFILES, { v = 1, added = 4, tag = '( Pawn: v1: "Mage Fire": Class=Mage, SpellDamage=1, '
    .. 'FireSpellDamage=1, ArcaneSpellDamage=0.2, FrostSpellDamage=0.1, Intellect=0.5, Mp5=1, Hp5=0.3, '
    .. 'SpellPenetration=0.2, Armor=0.02, '
    .. 'FireResist=0.05, NatureResist=0.05, FrostResist=0.05, ShadowResist=0.05, ArcaneResist=0.05, '
    .. 'SpellHitRatingLevel1=1, SpellHitRatingLevel60=14, SpellCritRatingLevel1=0.8, SpellCritRatingLevel60=14, '
    .. 'SpellHasteRatingLevel1=0.4, SpellHasteRatingLevel60=6, StaminaLevel1=0.4, StaminaLevel60=0.2, '
    .. 'SpiritLevel1=0.35, SpiritLevel60=0.15, RangedDpsLevel1=4, RangedDpsLevel60=0.3 )' })

-- Mage Arcane (v1, added in 1.19.3; Warcraft Tavern Forever guide):
-- Spell Power = 1.0. Guide priority: Spell Power > Hit > Casting Speed >
-- Intellect > Crit > Spirit > Mp5. Arcane Blast, Missiles, Explosion and
-- Arcane Wrath are Arcane: Arcane 1.0, Frost / Fire 0.15 (Frostbolt and
-- Fireball early on). Casting Speed above Crit: 0.6 -> 9. Intellect 0.6 ->
-- 0.8 (Arcane Mind grants Intellect, mana for Arcane Blast). Crit 0.5 -> 8.
-- Hit 1 -> 14. Spirit 0.4 -> 0.2 (Arcane Meditation keeps up to 50% of the
-- regen while casting), Mp5 1.2, Stamina 0.4 -> 0.2, wand 4 -> 0.3.
table.insert(ns.EXAMPLE_PROFILES, { v = 1, added = 4, tag = '( Pawn: v1: "Mage Arcane": Class=Mage, SpellDamage=1, '
    .. 'ArcaneSpellDamage=1, FrostSpellDamage=0.15, FireSpellDamage=0.15, Mp5=1.2, Hp5=0.3, '
    .. 'SpellPenetration=0.2, Armor=0.02, '
    .. 'FireResist=0.05, NatureResist=0.05, FrostResist=0.05, ShadowResist=0.05, ArcaneResist=0.05, '
    .. 'IntellectLevel1=0.6, IntellectLevel60=0.8, '
    .. 'SpellHitRatingLevel1=1, SpellHitRatingLevel60=14, SpellCritRatingLevel1=0.5, SpellCritRatingLevel60=8, '
    .. 'SpellHasteRatingLevel1=0.6, SpellHasteRatingLevel60=9, StaminaLevel1=0.4, StaminaLevel60=0.2, '
    .. 'SpiritLevel1=0.4, SpiritLevel60=0.2, RangedDpsLevel1=4, RangedDpsLevel60=0.3 )' })

-- Specs added in 1.20.0 (added = 5). Same models as the existing examples of
-- each class; sources: Warcraft Tavern Forever class guides (Warlock, Druid,
-- Shaman, Rogue). Percent stats grow with the level as everywhere else.

-- Warlock Destruction: Spell Power = 1.0. Priority Spell Power / Fire > Crit
-- > Hit. Shadow Bolt is the filler until Incinerate (Fire, 30-point capstone)
-- takes over, so Shadow 0.9 -> 0.3 and Fire 0.3 -> 0.95. Crit 0.6 -> 12,
-- Hit 1 -> 11, Casting Speed 0.3 -> 4. Spirit 0.4 all the way (Life Tap
-- scales with Spirit on Forever), Intellect 0.4, Mp5 0.8, wand 4 -> 0.3.
table.insert(ns.EXAMPLE_PROFILES, { v = 1, added = 5, tag = '( Pawn: v1: "Warlock Destruction": Class=Warlock, SpellDamage=1, '
    .. 'Intellect=0.4, Spirit=0.4, Mp5=0.8, Hp5=0.5, SpellPenetration=0.2, Armor=0.02, '
    .. 'FireResist=0.05, NatureResist=0.05, FrostResist=0.05, ShadowResist=0.05, ArcaneResist=0.05, '
    .. 'ShadowSpellDamageLevel1=0.9, ShadowSpellDamageLevel60=0.3, FireSpellDamageLevel1=0.3, FireSpellDamageLevel60=0.95, '
    .. 'SpellHitRatingLevel1=1, SpellHitRatingLevel60=11, SpellCritRatingLevel1=0.6, SpellCritRatingLevel60=12, '
    .. 'SpellHasteRatingLevel1=0.3, SpellHasteRatingLevel60=4, StaminaLevel1=0.5, StaminaLevel60=0.4, '
    .. 'RangedDpsLevel1=4, RangedDpsLevel60=0.3 )' })

-- Druid Balance: Spell Power = 1.0. Wrath is Nature, Starfire / Moonfire
-- Arcane: 0.5 each on top. Hit 1 -> 14 (Nature's Reach helps), Crit 0.6 ->
-- 10 (Moonkin Form, Nature's Majesty), Casting Speed 0.4 -> 6, Intellect
-- 0.5, Spirit 0.35 -> 0.15, Mp5 1, a little Healing for off-healing.
table.insert(ns.EXAMPLE_PROFILES, { v = 1, added = 5, tag = '( Pawn: v1: "Druid Balance": Class=Druid, SpellDamage=1, '
    .. 'ArcaneSpellDamage=0.5, NatureSpellDamage=0.5, Healing=0.1, Intellect=0.5, Mp5=1, Hp5=0.3, '
    .. 'SpellPenetration=0.2, Armor=0.03, '
    .. 'FireResist=0.05, NatureResist=0.05, FrostResist=0.05, ShadowResist=0.05, ArcaneResist=0.05, '
    .. 'SpellHitRatingLevel1=1, SpellHitRatingLevel60=14, SpellCritRatingLevel1=0.6, SpellCritRatingLevel60=10, '
    .. 'SpellHasteRatingLevel1=0.4, SpellHasteRatingLevel60=6, StaminaLevel1=0.4, StaminaLevel60=0.2, '
    .. 'SpiritLevel1=0.35, SpiritLevel60=0.15 )' })

-- Druid Restoration: Healing = 1.0. Intellect 0.6, Spirit 0.6 -> 0.5 (Living
-- Spirit, Reflection keeps up to 50% regen while casting), Mp5 1.5. HoTs can
-- crit on Forever: Crit 0.3 -> 6, Casting Speed 0.3 -> 6. No hit.
table.insert(ns.EXAMPLE_PROFILES, { v = 1, added = 5, tag = '( Pawn: v1: "Druid Restoration": Class=Druid, Healing=1, '
    .. 'Intellect=0.6, Mp5=1.5, Hp5=0.3, Stamina=0.3, Armor=0.02, '
    .. 'FireResist=0.05, NatureResist=0.05, FrostResist=0.05, ShadowResist=0.05, ArcaneResist=0.05, '
    .. 'SpellCritRatingLevel1=0.3, SpellCritRatingLevel60=6, SpellHasteRatingLevel1=0.3, SpellHasteRatingLevel60=6, '
    .. 'SpiritLevel1=0.6, SpiritLevel60=0.5 )' })

-- Druid Bear (Feral tank): same model as Warrior Protection, Attack Power =
-- 1.0. Bear Form multiplies the armor of items and druids cannot block or
-- parry: Armor 0.25 (warrior 0.1), Dodge 10. Agility 2.5 (dodge, crit,
-- armor), Strength 2.2, Stamina 2.5, Feral Attack Power 1, Melee DPS 10
-- (form attacks use the weapon). Expertise 6 -> 40 and Hit 6 -> 22 for
-- threat, Crit 0 -> 14, Attack Speed 2 -> 10, Defense 0.5 -> 1.3.
table.insert(ns.EXAMPLE_PROFILES, { v = 1, added = 5, tag = '( Pawn: v1: "Druid Bear": Class=Druid, Ap=1, FeralAp=1, Strength=2.2, '
    .. 'Agility=2.5, Stamina=2.5, Armor=0.25, DodgeRating=10, MeleeDps=10, Hp5=1, '
    .. 'FireResist=0.05, NatureResist=0.05, FrostResist=0.05, ShadowResist=0.05, ArcaneResist=0.05, '
    .. 'ExpertiseRatingLevel1=6, ExpertiseRatingLevel60=40, HitRatingLevel1=6, HitRatingLevel60=22, '
    .. 'CritRatingLevel1=0, CritRatingLevel60=14, HasteRatingLevel1=2, HasteRatingLevel60=10, '
    .. 'DefenseRatingLevel1=0.5, DefenseRatingLevel60=1.3, SpiritLevel1=0.5, SpiritLevel60=0 )' })

-- Shaman Elemental: Spell Power = 1.0. Guide priority Hit > Casting Speed >
-- Spell Penetration > Spell Power > Intellect > Crit. Lightning Bolt /
-- Chain Lightning are Nature: Nature 0.9, Fire 0.3 (Flame Shock, totems).
-- Hit 1 -> 16 (17% cap), Casting Speed 0.6 -> 10, Spell Penetration 0.8,
-- Intellect 0.6, Crit 0.5 -> 8, Mp5 1.5, Spirit 0.4 -> 0.2 (Mindfulness).
table.insert(ns.EXAMPLE_PROFILES, { v = 1, added = 5, tag = '( Pawn: v1: "Shaman Elemental": Class=Shaman, SpellDamage=1, '
    .. 'NatureSpellDamage=0.9, FireSpellDamage=0.3, SpellPenetration=0.8, Intellect=0.6, Mp5=1.5, Hp5=0.3, '
    .. 'Healing=0.1, Armor=0.03, '
    .. 'FireResist=0.05, NatureResist=0.05, FrostResist=0.05, ShadowResist=0.05, ArcaneResist=0.05, '
    .. 'SpellHitRatingLevel1=1, SpellHitRatingLevel60=16, SpellHasteRatingLevel1=0.6, SpellHasteRatingLevel60=10, '
    .. 'SpellCritRatingLevel1=0.5, SpellCritRatingLevel60=8, StaminaLevel1=0.4, StaminaLevel60=0.3, '
    .. 'SpiritLevel1=0.4, SpiritLevel60=0.2 )' })

-- Shaman Restoration: Healing = 1.0. Guide priority Healing > Intellect >
-- Casting Speed > Mp5 > Spirit > Crit. Intellect 0.7, Casting Speed 0.4 ->
-- 8, Mp5 1.8, Spirit 0.5 -> 0.4 (Mindfulness), Crit 0.3 -> 5 (Water Shield
-- and Ancestral Healing feed on healing crits).
table.insert(ns.EXAMPLE_PROFILES, { v = 1, added = 5, tag = '( Pawn: v1: "Shaman Restoration": Class=Shaman, Healing=1, '
    .. 'Intellect=0.7, Mp5=1.8, Hp5=0.3, Stamina=0.3, Armor=0.02, '
    .. 'FireResist=0.05, NatureResist=0.05, FrostResist=0.05, ShadowResist=0.05, ArcaneResist=0.05, '
    .. 'SpellHasteRatingLevel1=0.4, SpellHasteRatingLevel60=8, SpellCritRatingLevel1=0.3, SpellCritRatingLevel60=5, '
    .. 'SpiritLevel1=0.5, SpiritLevel60=0.4 )' })

-- Rogue Assassination: same model as Combat, Attack Power = 1.0. Mutilate
-- needs daggers: other one-hand types are excluded (X), so arrows only
-- show daggers. Poisons scale with AP and can crit / need spell-like hit:
-- Hit 2 -> 26 (17% for poisons), Crit 1 -> 20 (Malice), Attack Speed
-- 1 -> 16, Expertise 1 -> 16. Melee DPS 12, Main Hand +2, Off Hand -2
-- (the off hand applies poisons too).
table.insert(ns.EXAMPLE_PROFILES, { v = 1, added = 5, tag = '( Pawn: v1: "Rogue Assassination": Class=Rogue, Ap=1, Strength=1.1, Agility=2, '
    .. 'MeleeDps=12, MainHandDps=2, OffHandDps=-2, RangedDps=0.5, '
    .. 'DodgeRating=3, ParryRating=2, DefenseRating=0.2, Armor=0.02, Hp5=0.5, '
    .. 'FireResist=0.05, NatureResist=0.05, FrostResist=0.05, ShadowResist=0.05, ArcaneResist=0.05, '
    .. 'IsFrill=X, IsSword=X, IsMace=X, IsFist=X, IsAxe=X, '
    .. 'HitRatingLevel1=2, HitRatingLevel60=26, ExpertiseRatingLevel1=1, ExpertiseRatingLevel60=16, '
    .. 'CritRatingLevel1=1, CritRatingLevel60=20, HasteRatingLevel1=1, HasteRatingLevel60=16, '
    .. 'StaminaLevel1=0.6, StaminaLevel60=0.3, SpiritLevel1=0.5, SpiritLevel60=0 )' })

-- Rogue Subtlety: same model, daggers preferred (Ghostly Strike and
-- Hemorrhage are buffed with daggers, Ambush / Backstab need one): +15 for
-- a dagger. Main Hand +4 (Ambush, Backstab, Hemorrhage hit with it), Off Hand
-- -4. Crit 1 -> 22 (Improved Ambush), Hit 2 -> 22, Attack Speed 1 -> 12,
-- Expertise 1 -> 16.
table.insert(ns.EXAMPLE_PROFILES, { v = 1, added = 5, tag = '( Pawn: v1: "Rogue Subtlety": Class=Rogue, Ap=1, Strength=1.1, Agility=2, '
    .. 'MeleeDps=12, MainHandDps=4, OffHandDps=-4, IsDagger=15, RangedDps=0.5, '
    .. 'DodgeRating=3, ParryRating=2, DefenseRating=0.2, Armor=0.02, Hp5=0.5, '
    .. 'FireResist=0.05, NatureResist=0.05, FrostResist=0.05, ShadowResist=0.05, ArcaneResist=0.05, '
    .. 'IsFrill=X, HitRatingLevel1=2, HitRatingLevel60=22, ExpertiseRatingLevel1=1, ExpertiseRatingLevel60=16, '
    .. 'CritRatingLevel1=1, CritRatingLevel60=22, HasteRatingLevel1=1, HasteRatingLevel60=12, '
    .. 'StaminaLevel1=0.6, StaminaLevel60=0.3, SpiritLevel1=0.5, SpiritLevel60=0 )' })

-- Paladin Holy (v1, added in 1.20.1; Warcraft Tavern Forever guide):
-- Healing = 1.0. Intellect 0.7 (mana and crit, "don't skimp"), Crit 0.5 -> 9
-- (Illumination refunds mana, Holy Power), Spirit 0.4 (Reverence: Spirit
-- regenerates mana in combat), Mp5 1.5, Casting Speed 0.3 -> 5. One-hander
-- and shield / off-hand: two-handers excluded.
table.insert(ns.EXAMPLE_PROFILES, { v = 1, added = 6, tag = '( Pawn: v1: "Paladin Holy": Class=Paladin, Healing=1, '
    .. 'Intellect=0.7, Spirit=0.4, Mp5=1.5, Hp5=0.3, Stamina=0.3, Armor=0.01, '
    .. 'FireResist=0.05, NatureResist=0.05, FrostResist=0.05, ShadowResist=0.05, ArcaneResist=0.05, '
    .. 'IsTwoHand=X, SpellCritRatingLevel1=0.5, SpellCritRatingLevel60=9, '
    .. 'SpellHasteRatingLevel1=0.3, SpellHasteRatingLevel60=5 )' })

-- Paladin Protection (v1, added in 1.20.1; Warcraft Tavern Forever guide):
-- Spell Power = 1.0 -- Seal of Fury, Judgement, Consecration, Holy Shield and
-- Holy Strike deal Holy damage. Guide priority: Hit > Spell Power > Stamina /
-- Armor / avoidance > Strength / AP > Crit > Agility. Holy +1 for Holy-only
-- items. Stamina 2, Strength 1 and Attack Power 0.5 (AP counts half as much as
-- Spell Power here), Hit 2 -> 18 plus Spell Hit 2 -> 14 (spells and attacks
-- must land), Expertise 2 -> 12, Crit 0 -> 6, Agility 0.5. Avoidance as on the
-- warrior but a bit lower (Dodge / Parry 6, Block 3, Block Value 1), Defense
-- 0.5 -> 1.2, Armor 0.08, Intellect 0.4 and Mp5 1 for mana. Shield always:
-- two-handers and held-in-off-hand items excluded.
table.insert(ns.EXAMPLE_PROFILES, { v = 1, added = 6, tag = '( Pawn: v1: "Paladin Protection": Class=Paladin, SpellDamage=1, '
    .. 'HolySpellDamage=1, Ap=0.5, Strength=1, Stamina=2, Agility=0.5, Intellect=0.4, Mp5=1, Hp5=0.8, '
    .. 'DodgeRating=6, ParryRating=6, BlockRating=3, BlockValue=1, Armor=0.08, MeleeDps=3, '
    .. 'FireResist=0.05, NatureResist=0.05, FrostResist=0.05, ShadowResist=0.05, ArcaneResist=0.05, '
    .. 'IsTwoHand=X, IsFrill=X, HitRatingLevel1=2, HitRatingLevel60=18, SpellHitRatingLevel1=2, SpellHitRatingLevel60=14, '
    .. 'ExpertiseRatingLevel1=2, ExpertiseRatingLevel60=12, CritRatingLevel1=0, CritRatingLevel60=6, '
    .. 'HasteRatingLevel1=1, HasteRatingLevel60=4, DefenseRatingLevel1=0.5, DefenseRatingLevel60=1.2, '
    .. 'SpiritLevel1=0.2, SpiritLevel60=0 )' })

-- PvP profiles (added in 2.4.0, added = 7): the most played PvP spec of each
-- class (Druid and Shaman both specs). Same models as the PvE examples, but
-- Stamina counts 2-3 times as much (burst from other players, not mobs),
-- Spell Hit / Spell Penetration a little more (players resist more than
-- mobs), resistances 0.15 instead of 0.05 (Frost / Shadow / Nature casters),
-- melee Hit and Expertise less (no boss to hit, players don't parry from
-- behind as often). Never switched on by themselves: on the Profiles page by
-- hand. All in one color (silver) so PvP arrows are told apart at a glance.
ns.PVP_EXAMPLES = {}
table.insert(ns.EXAMPLE_PROFILES, { v = 1, added = 7, pvp = true, tag = '( Pawn: v1: "Warrior Arms PvP": Class=Warrior, Ap=1, Strength=2, MeleeDps=14, TwoHandDps=2, TwoHandSpeed=5, RangedDps=0.5, Stamina=1.9, Armor=0.03, DodgeRating=1, ParryRating=1, Hp5=0.3, FireResist=0.15, NatureResist=0.15, FrostResist=0.15, ShadowResist=0.15, ArcaneResist=0.1, IsShield=X, IsFrill=X, IsOffHand=X, AgilityLevel1=1, AgilityLevel60=1.2, HitRatingLevel1=0, HitRatingLevel60=14, CritRatingLevel1=0, CritRatingLevel60=22, ExpertiseRatingLevel1=0, ExpertiseRatingLevel60=10, HasteRatingLevel1=0, HasteRatingLevel60=6, SpiritLevel1=0.5, SpiritLevel60=0 )' })
ns.PVP_EXAMPLES["Warrior Arms PvP"] = true
table.insert(ns.EXAMPLE_PROFILES, { v = 1, added = 7, pvp = true, tag = '( Pawn: v1: "Paladin Retribution PvP": Class=Paladin, Ap=1, Strength=2.2, MeleeDps=14, TwoHandDps=2, TwoHandSpeed=5, SpellDamage=0.6, HolySpellDamage=0.6, Healing=0.3, Stamina=1.6, Intellect=0.6, Mp5=1.2, Armor=0.02, Agility=1, FireResist=0.15, NatureResist=0.15, FrostResist=0.15, ShadowResist=0.15, ArcaneResist=0.1, IsShield=X, IsFrill=X, IsOffHand=X, CritRatingLevel1=2, CritRatingLevel60=20, HitRatingLevel1=0, HitRatingLevel60=12, ExpertiseRatingLevel1=0, ExpertiseRatingLevel60=10, HasteRatingLevel1=0, HasteRatingLevel60=6, SpiritLevel1=0.3, SpiritLevel60=0.1 )' })
ns.PVP_EXAMPLES["Paladin Retribution PvP"] = true
table.insert(ns.EXAMPLE_PROFILES, { v = 1, added = 7, pvp = true, tag = '( Pawn: v1: "Rogue Subtlety PvP": Class=Rogue, Ap=1, Strength=1.1, Agility=2, MeleeDps=12, MainHandDps=4, OffHandDps=-3, IsDagger=15, RangedDps=0.5, Stamina=1.3, DodgeRating=2, ParryRating=1, Armor=0.03, FireResist=0.15, NatureResist=0.15, FrostResist=0.15, ShadowResist=0.15, ArcaneResist=0.1, IsFrill=X, HitRatingLevel1=1, HitRatingLevel60=16, ExpertiseRatingLevel1=1, ExpertiseRatingLevel60=10, CritRatingLevel1=1, CritRatingLevel60=20, HasteRatingLevel1=1, HasteRatingLevel60=10, SpiritLevel1=0.3, SpiritLevel60=0 )' })
ns.PVP_EXAMPLES["Rogue Subtlety PvP"] = true
table.insert(ns.EXAMPLE_PROFILES, { v = 1, added = 7, pvp = true, tag = '( Pawn: v1: "Mage Frost PvP": Class=Mage, SpellDamage=1, FrostSpellDamage=1, FireSpellDamage=0.15, ArcaneSpellDamage=0.15, Stamina=1.2, Intellect=0.6, Mp5=1, SpellPenetration=0.5, Armor=0.03, FireResist=0.15, NatureResist=0.15, FrostResist=0.15, ShadowResist=0.15, ArcaneResist=0.1, SpellHitRatingLevel1=1, SpellHitRatingLevel60=12, SpellCritRatingLevel1=0.6, SpellCritRatingLevel60=8, SpellHasteRatingLevel1=0.4, SpellHasteRatingLevel60=5, SpiritLevel1=0.2, SpiritLevel60=0.05, RangedDpsLevel1=3, RangedDpsLevel60=0.2 )' })
ns.PVP_EXAMPLES["Mage Frost PvP"] = true
table.insert(ns.EXAMPLE_PROFILES, { v = 1, added = 7, pvp = true, tag = '( Pawn: v1: "Warlock Affliction PvP": Class=Warlock, SpellDamage=1, ShadowSpellDamage=0.95, FireSpellDamage=0.2, Stamina=1.3, Intellect=0.4, Mp5=0.6, SpellPenetration=0.6, Armor=0.03, FireResist=0.15, NatureResist=0.15, FrostResist=0.15, ShadowResist=0.15, ArcaneResist=0.1, SpellHitRatingLevel1=1, SpellHitRatingLevel60=14, SpellCritRatingLevel1=0.3, SpellCritRatingLevel60=5, SpellHasteRatingLevel1=0.3, SpellHasteRatingLevel60=4, SpiritLevel1=0.2, SpiritLevel60=0.1, RangedDpsLevel1=3, RangedDpsLevel60=0.2 )' })
ns.PVP_EXAMPLES["Warlock Affliction PvP"] = true
table.insert(ns.EXAMPLE_PROFILES, { v = 1, added = 7, pvp = true, tag = '( Pawn: v1: "Priest Shadow PvP": Class=Priest, SpellDamage=1, ShadowSpellDamage=0.95, HolySpellDamage=0.1, Healing=0.2, Stamina=1.3, Intellect=0.5, Spirit=0.4, Mp5=1, SpellPenetration=0.6, Armor=0.03, FireResist=0.15, NatureResist=0.15, FrostResist=0.15, ShadowResist=0.15, ArcaneResist=0.1, SpellHitRatingLevel1=1, SpellHitRatingLevel60=14, SpellCritRatingLevel1=0.3, SpellCritRatingLevel60=5, SpellHasteRatingLevel1=0.3, SpellHasteRatingLevel60=5, RangedDpsLevel1=4, RangedDpsLevel60=0.3 )' })
ns.PVP_EXAMPLES["Priest Shadow PvP"] = true
table.insert(ns.EXAMPLE_PROFILES, { v = 1, added = 7, pvp = true, tag = '( Pawn: v1: "Hunter Marksmanship PvP": Class=Hunter, Rap=1, Ap=0.1, Agility=2.4, Strength=0.1, RangedDps=12, MeleeDps=1, Stamina=1.3, Intellect=0.4, Mp5=0.6, Armor=0.02, DodgeRating=1, FireResist=0.15, NatureResist=0.15, FrostResist=0.15, ShadowResist=0.15, ArcaneResist=0.1, IsShield=X, IsFrill=X, CritRatingLevel1=2, CritRatingLevel60=20, HitRatingLevel1=2, HitRatingLevel60=16, HasteRatingLevel1=0, HasteRatingLevel60=6, SpiritLevel1=0.3, SpiritLevel60=0.1 )' })
ns.PVP_EXAMPLES["Hunter Marksmanship PvP"] = true
table.insert(ns.EXAMPLE_PROFILES, { v = 1, added = 7, pvp = true, tag = '( Pawn: v1: "Druid Restoration PvP": Class=Druid, Healing=1, Intellect=0.6, Mp5=1.6, Stamina=1.2, Spirit=0.4, Agility=0.2, Armor=0.05, FireResist=0.15, NatureResist=0.15, FrostResist=0.15, ShadowResist=0.15, ArcaneResist=0.1, SpellCritRatingLevel1=0.3, SpellCritRatingLevel60=5, SpellHasteRatingLevel1=0.3, SpellHasteRatingLevel60=6 )' })
ns.PVP_EXAMPLES["Druid Restoration PvP"] = true
table.insert(ns.EXAMPLE_PROFILES, { v = 1, added = 7, pvp = true, tag = '( Pawn: v1: "Druid Feral PvP": Class=Druid, Ap=1, FeralAp=1, Strength=2, Agility=2, MeleeDps=12, Stamina=1.5, Armor=0.08, Intellect=0.3, Mp5=0.5, DodgeRating=2, FireResist=0.15, NatureResist=0.15, FrostResist=0.15, ShadowResist=0.15, ArcaneResist=0.1, CritRatingLevel1=4, CritRatingLevel60=20, HitRatingLevel1=4, HitRatingLevel60=14, ExpertiseRatingLevel1=2, ExpertiseRatingLevel60=10, HasteRatingLevel1=1, HasteRatingLevel60=6, SpiritLevel1=0.3, SpiritLevel60=0.1 )' })
ns.PVP_EXAMPLES["Druid Feral PvP"] = true
table.insert(ns.EXAMPLE_PROFILES, { v = 1, added = 7, pvp = true, tag = '( Pawn: v1: "Shaman Enhancement PvP": Class=Shaman, Ap=1, Strength=2, Agility=0.9, MeleeDps=14, TwoHandDps=2, TwoHandSpeed=6, SpellDamage=0.5, NatureSpellDamage=0.3, FireSpellDamage=0.2, Healing=0.2, Stamina=1.5, Mp5=1.2, Armor=0.03, FireResist=0.15, NatureResist=0.15, FrostResist=0.15, ShadowResist=0.15, ArcaneResist=0.1, IsShield=X, IsFrill=X, IntellectLevel1=0.8, IntellectLevel60=1.8, CritRatingLevel1=3, CritRatingLevel60=20, HitRatingLevel1=0.5, HitRatingLevel60=12, ExpertiseRatingLevel1=1, ExpertiseRatingLevel60=10, HasteRatingLevel1=2, HasteRatingLevel60=10, SpiritLevel1=0.4, SpiritLevel60=0.2 )' })
ns.PVP_EXAMPLES["Shaman Enhancement PvP"] = true
table.insert(ns.EXAMPLE_PROFILES, { v = 1, added = 7, pvp = true, tag = '( Pawn: v1: "Shaman Elemental PvP": Class=Shaman, SpellDamage=1, NatureSpellDamage=0.9, FireSpellDamage=0.3, SpellPenetration=0.8, Intellect=0.6, Mp5=1.5, Healing=0.3, Stamina=1.3, Armor=0.04, FireResist=0.15, NatureResist=0.15, FrostResist=0.15, ShadowResist=0.15, ArcaneResist=0.1, SpellHitRatingLevel1=1, SpellHitRatingLevel60=14, SpellHasteRatingLevel1=0.6, SpellHasteRatingLevel60=8, SpellCritRatingLevel1=0.5, SpellCritRatingLevel60=8, SpiritLevel1=0.3, SpiritLevel60=0.1 )' })
ns.PVP_EXAMPLES["Shaman Elemental PvP"] = true

-- Weapon Skill profiles (added in 2.12.0, added = 8): for leveling weapon
-- skills in cheap Intellect gear (how fast a weapon skill rises depends on
-- Intellect). Intellect is the only armor stat that counts. Weapons: speed
-- counts far more than Intellect - more hits, more chances for a skill-up:
-- Speed = -20 per second (a 1.5 weapon beats a 2.8 one by 26 points, about
-- the Intellect of five cheap items), so the fastest weapon wins and
-- Intellect only decides between equally fast ones. Melee classes whose
-- normal gear has no Intellect: Warrior, Paladin, Rogue, Hunter. Never
-- switched on by themselves: on the Profiles page by hand. Light blue.
-- Every weapon type also gets 100 points, so a weapon's score stays above 0
-- (speed alone would make it negative) and the gain reads as a normal %.
ns.OFF_EXAMPLES = {}
local WEAPON_BASE = "IsAxe=100, Is2HAxe=100, IsMace=100, Is2HMace=100, IsSword=100, Is2HSword=100, "
    .. "IsDagger=100, IsFist=100, IsPolearm=100, IsStaff=100, IsBow=100, IsGun=100, IsCrossbow=100, "
    .. "IsThrown=100, IsWand=100"
-- Classes that dual-wield (Warrior, Rogue, Hunter): the off hand swings too,
-- so held-in-off-hand items (orbs) and shields don't count there (X) - the
-- off hand gets a weapon. A Paladin can't dual-wield: it keeps them.
local DUAL_WIELD = { Warrior = true, Rogue = true, Hunter = true }
for _, c in ipairs({ "Warrior", "Paladin", "Rogue", "Hunter" }) do
    local name = c .. " Weapon Skill"
    table.insert(ns.EXAMPLE_PROFILES, { v = 3, added = 8, off = true,
        tag = '( Pawn: v1: "' .. name .. '": Class=' .. c .. ', Intellect=1, Speed=-20, ' .. WEAPON_BASE
            .. (DUAL_WIELD[c] and ', IsFrill=X, IsShield=X' or '') .. ' )' })
    ns.OFF_EXAMPLES[name] = true
end

-- Highest "added" generation among the examples (see InitDB).
ns.EXAMPLE_GEN = 1
for _, ex in ipairs(ns.EXAMPLE_PROFILES) do ns.EXAMPLE_GEN = math.max(ns.EXAMPLE_GEN, ex.added or 1) end

-- Bright, saturated colors that stand out on dark bags and tooltips. Within
-- one class every spec has a clearly different hue.
ns.EXAMPLE_COLORS = {
    ["Warrior Protection"]  = { 0.15, 0.55, 1.00 },  -- #268CFF blue
    ["Warrior Fury"]        = { 1.00, 0.55, 0.00 },  -- #FF8C00 orange
    ["Warrior Arms"]        = { 1.00, 0.13, 0.13 },  -- #FF2121 red
    ["Mage Frost"]          = { 0.20, 0.85, 1.00 },  -- #33D9FF ice blue
    ["Mage Fire"]           = { 1.00, 0.35, 0.00 },  -- #FF5900 fire
    ["Mage Arcane"]         = { 0.80, 0.25, 1.00 },  -- #CC40FF arcane violet
    ["Warlock Affliction"]  = { 0.60, 0.30, 1.00 },  -- #994DFF purple
    ["Warlock Demonology"]  = { 1.00, 0.15, 0.75 },  -- #FF26BF demon pink
    ["Warlock Destruction"] = { 0.30, 1.00, 0.15 },  -- #4DFF26 fel green
    ["Shaman Enhancement"]  = { 0.10, 0.40, 1.00 },  -- #1A66FF deep blue
    ["Shaman Elemental"]    = { 0.00, 0.90, 1.00 },  -- #00E6FF lightning cyan
    ["Shaman Restoration"]  = { 0.00, 1.00, 0.60 },  -- #00FF99 tidal green
    ["Druid Feral"]         = { 1.00, 0.50, 0.00 },  -- #FF8000 druid orange
    ["Druid Bear"]          = { 1.00, 0.80, 0.00 },  -- #FFCC00 gold
    ["Druid Balance"]       = { 0.65, 0.30, 1.00 },  -- #A64DFF moonkin violet
    ["Druid Restoration"]   = { 0.15, 1.00, 0.30 },  -- #26FF4D nature green
    ["Rogue Combat"]        = { 1.00, 0.95, 0.00 },  -- #FFF200 yellow
    ["Rogue Assassination"] = { 0.40, 1.00, 0.00 },  -- #66FF00 poison green
    ["Rogue Subtlety"]      = { 0.00, 0.75, 1.00 },  -- #00BFFF shadow blue
    ["Paladin Retribution"] = { 1.00, 0.30, 0.70 },  -- #FF4DB3 pink
    ["Paladin Holy"]        = { 1.00, 0.90, 0.20 },  -- #FFE633 holy gold
    ["Paladin Protection"]  = { 0.25, 0.45, 1.00 },  -- #4073FF steel blue
}
-- PvP profiles: all silver (#E6E6E6).
for name in pairs(ns.PVP_EXAMPLES) do ns.EXAMPLE_COLORS[name] = { 0.90, 0.90, 0.90 } end
-- Weapon Skill profiles: light blue (#8CD9FF), Intellect's color.
for name in pairs(ns.OFF_EXAMPLES) do ns.EXAMPLE_COLORS[name] = { 0.55, 0.85, 1.00 } end

-- The colors earlier versions gave the examples. A profile that still has
-- its old color gets the new one; a color you picked yourself stays.
ns.OLD_EXAMPLE_COLORS = {
    ["Paladin Retribution"] = { 0.96, 0.55, 0.73 }, ["Warrior Arms"] = { 0.78, 0.61, 0.43 },
    ["Mage Fire"] = { 1.00, 0.45, 0.10 }, ["Mage Arcane"] = { 0.75, 0.40, 1.00 },
    ["Warlock Destruction"] = { 0.90, 0.35, 0.20 }, ["Druid Balance"] = { 0.55, 0.45, 1.00 },
    ["Druid Restoration"] = { 0.20, 0.85, 0.40 }, ["Druid Bear"] = { 0.60, 0.40, 0.20 },
    ["Shaman Elemental"] = { 0.40, 0.75, 1.00 }, ["Shaman Restoration"] = { 0.10, 0.85, 0.70 },
    ["Rogue Assassination"] = { 0.45, 0.85, 0.20 }, ["Rogue Subtlety"] = { 0.55, 0.55, 0.65 },
    ["Warrior Protection"] = { 0.25, 0.60, 1.00 }, ["Warrior Fury"] = { 1.00, 0.30, 0.20 },
    ["Warlock Affliction"] = { 0.58, 0.51, 0.79 }, ["Rogue Combat"] = { 1.00, 0.96, 0.41 },
    ["Warlock Demonology"] = { 0.85, 0.35, 0.65 }, ["Mage Frost"] = { 0.41, 0.80, 0.94 },
    ["Shaman Enhancement"] = { 0.00, 0.44, 0.87 }, ["Druid Feral"] = { 1.00, 0.49, 0.04 },
}

-- Colors handed to new profiles, the least used one first.
local PALETTE = {
    { 0.15, 1.00, 0.15 }, { 0.25, 0.60, 1.00 }, { 1.00, 0.30, 0.20 }, { 1.00, 0.82, 0.00 },
    { 0.75, 0.40, 1.00 }, { 0.10, 0.90, 0.90 }, { 1.00, 0.55, 0.10 }, { 1.00, 0.45, 0.75 },
}
function ns.NextColor()
    local used = {}
    for _, p in pairs(db.profiles) do
        if p.color then
            local key = ("%.2f%.2f%.2f"):format(p.color.r, p.color.g, p.color.b)
            used[key] = (used[key] or 0) + 1
        end
    end
    local best, bestN
    for _, c in ipairs(PALETTE) do
        local n = used[("%.2f%.2f%.2f"):format(c[1], c[2], c[3])] or 0
        if not bestN or n < bestN then best, bestN = c, n end
    end
    return { r = best[1], g = best[2], b = best[3] }
end

function ns.ProfileColor(id)
    local p = db.profiles[id]
    local c = p and p.color
    if c then return c.r, c.g, c.b end
    return 0.05, 0.82, 0.62
end

function ns.ProfileHex(id)
    local r, g, b = ns.ProfileColor(id)
    return ("|cff%02x%02x%02x"):format(math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end

function ns.Priority(id)
    local p = db.profiles[id]
    return p and p.priority or 5
end

function ns.SetPriority(id, value)
    local p = db.profiles[id]
    if not p then return end
    p.priority = math.max(1, math.min(10, math.floor((tonumber(value) or 5) + 0.5)))
    ns.Changed("priority")
end

function ns.SetProfileColor(id, r, g, b)
    local p = db.profiles[id]
    if not p then return end
    p.color = { r = r, g = g, b = b }
    ns.Changed("color")
end

-- The example (baseline) a profile can be reset to: by its example marker,
-- else by its name.
function ns.ExampleFor(id)
    local p = db.profiles[id]
    if not p then return nil end
    local name = (p.example and p.example.name) or p.name
    for _, ex in ipairs(ns.EXAMPLE_PROFILES) do
        local exName = ex.tag:match('"([^"]+)"')
        if exName == name then return ex end
    end
end

-- Overwrites the profile's weights with its baseline; name, class, color,
-- priority, arrow / tooltip switches and activations stay.
function ns.ResetToExample(id)
    local p, ex = db.profiles[id], ns.ExampleFor(id)
    if not (p and ex) then return false end
    local name, _, weights, ignore = ns.ParseScaleTag(ex.tag)
    p.levelScale = ns.TakeLevelScale(weights)
    p.weights, p.ignore = weights, ignore
    p.example = { name = name, v = ex.v }
    ns.Changed("weights")
    return true
end

function ns.ResetSettings()
    wipe(db.settings)
    for k, v in pairs(DEFAULT_SETTINGS) do db.settings[k] = v end
end

-------------------------------------------------------------------------------
--  Profiles
-------------------------------------------------------------------------------
-- profile = { name, class, arrow, tooltip, weights = { stat = number }, ignore = { stat = true } }

local listeners = {}
local activeCache
function ns.OnChange(fn) listeners[#listeners + 1] = fn end
-- what: "weights" (scores change), "profiles" (list / activation / class), "settings"
function ns.Changed(what)
    activeCache = nil
    for _, fn in ipairs(listeners) do
        local ok, err = pcall(fn, what)
        if not ok then geterrorhandler()(err) end
    end
end

function ns.GetProfile(id) return id and db.profiles[id] end

local function NameTaken(name, exceptId)
    for id, p in pairs(db.profiles) do
        if id ~= exceptId and p.name == name then return true end
    end
    return false
end

function ns.UniqueName(base, exceptId)
    base = (base and strtrim(base) ~= "") and strtrim(base) or "New Profile"
    if not NameTaken(base, exceptId) then return base end
    local i = 2
    while NameTaken(base .. " (" .. i .. ")", exceptId) do i = i + 1 end
    return base .. " (" .. i .. ")"
end

-- Sorted list of ids: own class first, then by class order, then by name.
function ns.SortedProfileIds()
    local me = ns.PlayerClass()
    local order = {}
    for i, c in ipairs(ns.CLASSES) do order[c] = i end
    local ids = {}
    for id in pairs(db.profiles) do ids[#ids + 1] = id end
    table.sort(ids, function(a, b)
        local pa, pb = db.profiles[a], db.profiles[b]
        local ma, mb = pa.class == me, pb.class == me
        if ma ~= mb then return ma end
        local oa, ob = order[pa.class] or 99, order[pb.class] or 99
        if oa ~= ob then return oa < ob end
        return (pa.name or ""):lower() < (pb.name or ""):lower()
    end)
    return ids
end

function ns.CreateProfile(name, classFile, weights, ignore)
    local id = "p" .. db.nextId
    db.nextId = db.nextId + 1
    db.profiles[id] = {
        name = ns.UniqueName(name),
        class = classFile or ns.PlayerClass(),
        arrow = true,
        tooltip = true,
        color = ns.NextColor(),
        priority = 5,           -- 1-10: arrow color and tooltip order, never the score
        weights = weights or {},
        ignore = ignore or {},
    }
    -- A profile made on a character of its class starts active there.
    if db.profiles[id].class == ns.PlayerClass() then cdb.active[id] = true end
    db.selected = id
    ns.Changed("profiles")
    return id
end

function ns.DuplicateProfile(id)
    local p = db.profiles[id]
    if not p then return end
    local w, ig = {}, {}
    for k, v in pairs(p.weights) do w[k] = v end
    for k, v in pairs(p.ignore or {}) do ig[k] = v end
    local newId = ns.CreateProfile(p.name .. " Copy", p.class, w, ig)
    if p.levelScale then
        local ls = {}
        for k, v in pairs(p.levelScale) do ls[k] = { lo = v.lo, hi = v.hi, from = v.from } end
        db.profiles[newId].levelScale = ls
    end
    db.profiles[newId].arrow = p.arrow
    db.profiles[newId].tooltip = p.tooltip
    return newId
end

function ns.DeleteProfile(id)
    if not db.profiles[id] then return end
    db.profiles[id] = nil
    cdb.active[id] = nil
    if db.selected == id then db.selected = nil end
    ns.Changed("profiles")
end

function ns.RenameProfile(id, name)
    local p = db.profiles[id]
    name = name and strtrim(name) or ""
    if not p or name == "" then return false end
    p.name = ns.UniqueName(name, id)
    ns.Changed("profiles")
    return true
end

function ns.SetProfileClass(id, classFile)
    local p = db.profiles[id]
    if not p or p.class == classFile then return end
    p.class = classFile
    ns.Changed("profiles")
end

function ns.SetProfileFlag(id, key, value)
    local p = db.profiles[id]
    if not p then return end
    p[key] = value and true or false
    ns.Changed(key == "arrow" and "weights" or "profiles")
end

ns.TYPE_STAT = {}
for _, sec in ipairs(ns.STAT_SECTIONS) do
    if sec.typeSection then
        for _, s in ipairs(sec.stats) do ns.TYPE_STAT[s[1]] = true end
    end
end

-- value: number, nil (clear) or "X" (exclude items that have this stat / type).
-- 0 is kept as an explicit "does not count"; only X ever excludes items.
function ns.SetWeight(id, stat, value)
    local p = db.profiles[id]
    if not p then return end
    -- X on Two-Hand DPS excludes exactly the two-hand weapons: store it as
    -- Two-Hand (all), so the options show (and hide) it in one place.
    if stat == "TwoHandDps" and value == "X" then
        p.weights.TwoHandDps = nil
        if p.ignore then p.ignore.TwoHandDps = nil end
        stat = "IsTwoHand"
    end
    p.example = nil   -- edited by hand: updates never overwrite it
    p.ignore = p.ignore or {}
    if value == "X" then
        p.weights[stat] = nil
        p.ignore[stat] = true
    else
        p.ignore[stat] = nil
        p.weights[stat] = value
    end
    ns.Changed("weights")
end

-------------------------------------------------------------------------------
--  Level-scaled weights (Spirit): one weight at level 1, one at level 60,
--  linear in between or a late curve. Stored as
--  p.levelScale[stat] = { lo = w1, hi = w60, from = nil | level }.
-------------------------------------------------------------------------------
ns.MAX_LEVEL = 60
-- Every stat can scale with level, item types cannot (filled below, once the
-- stat list and the item-type set exist).
ns.LEVEL_SCALED = {}
for _, sec in ipairs(ns.STAT_SECTIONS) do
    if not sec.typeSection then
        for _, st in ipairs(sec.stats) do ns.LEVEL_SCALED[st[1]] = true end
    end
end


-- Curve: linear from level 1 to 60, or "late" (ls.from = a level): the
-- level 1 weight holds until that level, then it climbs in a straight line
-- to the level 60 weight.
local function ValidFrom(from)
    from = tonumber(from)
    if from and from > 1 and from < ns.MAX_LEVEL then return math.floor(from) end
    return nil
end
ns.ValidLateFrom = ValidFrom

local function LevelFraction(from, level)
    local lvl = level or UnitLevel and UnitLevel("player") or 1
    local start = ValidFrom(from) or 1
    return math.min(1, math.max(0, ((lvl or 1) - start) / (ns.MAX_LEVEL - start)))
end

-- Racial bonus on a stat's weight. Until 2.6 Troll Warriors / Rogues got a
-- flat bonus on Spirit here; since 2.7.0 it belongs in the profile itself.
-- (2.7.0: no automatic bonus any more -- put it into the profile's Spirit weight.)
function ns.RaceBonus(stat)
    return 0
end

-- The weight that counts right now (level-scaled when switched on).
function ns.EffectiveWeight(p, stat, level)   -- level: nil = yours now
    local ls = p.levelScale and p.levelScale[stat]
    if ls then return (ls.lo or 0) + ((ls.hi or 0) - (ls.lo or 0)) * LevelFraction(ls.from, level) end
    return p.weights[stat]
end

function ns.LevelScale(id, stat)
    local p = db.profiles[id]
    return p and p.levelScale and p.levelScale[stat]
end

function ns.SetLevelScaled(id, stat, on)
    local p = db.profiles[id]
    if not p then return end
    p.example = nil
    p.levelScale = p.levelScale or {}
    if on then
        if not p.levelScale[stat] then
            p.levelScale[stat] = { lo = p.weights[stat] or 0, hi = 0 }
        end
    else
        local ls = p.levelScale[stat]
        -- back to a fixed weight: keep what counts at the current level
        if ls then p.weights[stat] = tonumber(ns.FormatNumber(ns.EffectiveWeight(p, stat))) end
        p.levelScale[stat] = nil
    end
    ns.Changed("weights")
end

function ns.SetLevelScaleValue(id, stat, which, value)
    local p = db.profiles[id]
    local ls = p and p.levelScale and p.levelScale[stat]
    if not ls then return end
    p.example = nil
    ls[which] = value or 0
    ns.Changed("weights")
end

-- from = nil: linear; from = a level (2..59): late curve from that level.
function ns.SetLevelScaleCurve(id, stat, from)
    local p = db.profiles[id]
    local ls = p and p.levelScale and p.levelScale[stat]
    if not ls then return end
    p.example = nil
    ls.from = ValidFrom(from)
    ns.Changed("weights")
end

-- Import / export keys: SpiritLevel1=2, SpiritLevel60=0, and for a late
-- curve DefenseRatingLateFrom=55 (without it: linear).
local function TakeLevelScale(weights)
    local out
    local hiSuffix = "Level" .. ns.MAX_LEVEL
    local keys, froms = {}, {}
    for k in pairs(weights) do keys[#keys + 1] = k end
    for _, k in ipairs(keys) do
        local stat = k:match("^(.-)Level1$") or k:match("^(.-)" .. hiSuffix .. "$")
        local fromStat = k:match("^(.-)LateFrom$")
        if stat and stat ~= "" and ns.LEVEL_SCALED[stat] then
            out = out or {}
            out[stat] = out[stat] or { lo = 0, hi = 0 }
            if k == stat .. "Level1" then out[stat].lo = weights[k] else out[stat].hi = weights[k] end
            weights[k] = nil
        elseif fromStat and fromStat ~= "" and ns.LEVEL_SCALED[fromStat] then
            froms[fromStat] = weights[k]
            weights[k] = nil
        end
    end
    for stat, from in pairs(froms) do
        if out and out[stat] then out[stat].from = ValidFrom(from) end
    end
    return out
end
ns.TakeLevelScale = TakeLevelScale

-- "off": the stat is switched off (0) or its items are excluded (X / type 0).
function ns.WeightState(id, stat)
    local p = db.profiles[id]
    if not p then return nil end
    if p.ignore and p.ignore[stat] then return "excluded" end
    if p.weights[stat] == 0 then return "zero" end
    return nil
end

function ns.ClearWeights(id)
    local p = db.profiles[id]
    if not p then return end
    p.example = nil
    wipe(p.weights)
    if p.ignore then wipe(p.ignore) end
    ns.Changed("weights")
end

function ns.IsActiveHere(id)
    local p = db.profiles[id]
    return p and p.class == ns.PlayerClass() and cdb.active[id] == true or false
end

function ns.SetActiveHere(id, on)
    if not db.profiles[id] then return end
    cdb.active[id] = on and true or nil
    ns.Changed("weights")
end

-- Profiles that count on this character, in display order.
-- Highest priority first; equal priorities keep the profile list order.
function ns.ActiveProfiles()
    if activeCache then return activeCache end
    local out, rank = {}, {}
    for _, id in ipairs(ns.SortedProfileIds()) do
        if ns.IsActiveHere(id) then out[#out + 1] = id; rank[id] = #out end
    end
    table.sort(out, function(a, b)
        local pa, pb = ns.Priority(a), ns.Priority(b)
        if pa ~= pb then return pa > pb end
        return rank[a] < rank[b]
    end)
    activeCache = out
    return out
end

-- The profile being edited in the options (falls back to the first one).
function ns.SelectedId()
    if db.selected and db.profiles[db.selected] then return db.selected end
    local ids = ns.SortedProfileIds()
    db.selected = ids[1]
    return db.selected
end

function ns.Select(id)
    if db.profiles[id] then db.selected = id end
end

-------------------------------------------------------------------------------
--  Pawn scale tags
--  ( Pawn: v1: "Name": Class=Warrior, Strength=1, HitRating=10, IsCloth=X )
-------------------------------------------------------------------------------
local function PawnClassName(classFile)
    if classFile == "DEATHKNIGHT" then return "DeathKnight" end
    if classFile == "DEMONHUNTER" then return "DemonHunter" end
    return classFile:sub(1, 1) .. classFile:sub(2):lower()
end

local function FormatNumber(v)
    local s = string.format("%.4f", v):gsub("0+$", ""):gsub("%.$", "")
    if s == "-0" then s = "0" end
    return s
end
ns.FormatNumber = FormatNumber

function ns.SameWeights(p, weights, ignore)
    local function Eq(a, b)
        for k, v in pairs(a) do if b[k] ~= v then return false end end
        for k, v in pairs(b) do if a[k] ~= v then return false end end
        return true
    end
    return Eq(p.weights or {}, weights or {}) and Eq(p.ignore or {}, ignore or {})
end

function ns.ExportProfile(id)
    local p = db.profiles[id]
    if not p then return nil end
    local name = (p.name or "Profile"):gsub("\"", "'")
    local parts = {}
    if p.class then parts[#parts + 1] = "Class=" .. PawnClassName(p.class) end
    local keys = {}
    for k, v in pairs(p.weights) do if v and v ~= 0 then keys[#keys + 1] = k end end
    for k in pairs(p.ignore or {}) do keys[#keys + 1] = k end
    table.sort(keys)
    for _, k in ipairs(keys) do
        if p.ignore and p.ignore[k] then
            parts[#parts + 1] = k .. "=X"
        elseif not (p.levelScale and p.levelScale[k]) then
            parts[#parts + 1] = k .. "=" .. FormatNumber(p.weights[k])
        end
    end
    -- Level-scaled stats: today's weight for Pawn, plus both ends for us.
    local scaled = {}
    for stat in pairs(p.levelScale or {}) do scaled[#scaled + 1] = stat end
    table.sort(scaled)
    for _, stat in ipairs(scaled) do
        local ls = p.levelScale[stat]
        if not (p.ignore and p.ignore[stat]) then
            parts[#parts + 1] = stat .. "=" .. FormatNumber(ns.EffectiveWeight(p, stat))
        end
        parts[#parts + 1] = stat .. "Level1=" .. FormatNumber(ls.lo or 0)
        parts[#parts + 1] = stat .. "Level" .. ns.MAX_LEVEL .. "=" .. FormatNumber(ls.hi or 0)
        if ValidFrom(ls.from) then parts[#parts + 1] = stat .. "LateFrom=" .. ValidFrom(ls.from) end
    end
    return ("( Pawn: v1: \"%s\": %s )"):format(name, table.concat(parts, ", "))
end

-- Returns name, classFile|nil, weights, ignore -- or nil, error message.
function ns.ParseScaleTag(tag)
    if type(tag) ~= "string" then return nil, "nothing to import" end
    local version, name, values = tag:match("^%s*%(%s*Pawn%s*:%s*v(%d+)%s*:%s*\"([^\"]+)\"%s*:%s*(.-)%s*%)%s*$")
    if not version then return nil, "this is not a Pawn scale tag" end
    if tonumber(version) > 1 then return nil, "unsupported Pawn scale version v" .. version end
    local weights, ignore, classFile = {}, {}, nil
    for pair in (values .. ","):gmatch("([^,]*),") do
        local stat, value = pair:match("^%s*([%a%d]+)%s*=%s*(%-?[%w%.]+)%s*$")
        if stat then
            if stat == "Class" then
                local c = value:upper():gsub("%s", "")
                for _, known in ipairs(ns.CLASSES) do
                    if known == c then classFile = c end
                end
            elseif stat == "Spec" then
                -- Forever has no specs: dropped.
            elseif value == "X" or value == "x" then
                ignore[(stat == "TwoHandDps") and "IsTwoHand" or stat] = true
            else
                local n = tonumber(value)
                if n then weights[stat] = n end   -- 0 = does not count; only X excludes
            end
        end
    end
    return name, classFile, weights, ignore
end

-- Replaces an existing profile's weights with the ones of a string. Name,
-- color, priority, switches and activations stay; the class follows the
-- string when it names one.
function ns.UpdateFromScaleTag(id, tag)
    local p = db.profiles[id]
    if not p then return nil, "profile not found" end
    local name, classFile, weights, ignore = ns.ParseScaleTag(tag)
    if not name then return nil, classFile end
    p.levelScale = TakeLevelScale(weights)
    p.weights, p.ignore = weights, ignore
    if classFile then p.class = classFile end
    p.example = nil
    ns.Changed("weights")
    return true
end

function ns.ImportScaleTag(tag)
    local name, classFile, weights, ignore = ns.ParseScaleTag(tag)
    if not name then return nil, classFile end
    local scale = TakeLevelScale(weights)
    local id = ns.CreateProfile(name, classFile or ns.PlayerClass(), weights, ignore)
    db.profiles[id].levelScale = scale
    return id
end

-------------------------------------------------------------------------------
--  Boot
-------------------------------------------------------------------------------
local boot = CreateFrame("Frame")
boot:RegisterEvent("ADDON_LOADED")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", function(self, event, name)
    if event == "ADDON_LOADED" and name == ADDON_NAME then
        InitDB()
        if ns.OnDBReady then ns.OnDBReady() end
    elseif event == "PLAYER_LOGIN" then
        if ns.OnLogin then ns.OnLogin() end
        self:UnregisterEvent("PLAYER_LOGIN")
    end
    if ns.OnAddonLoaded and event == "ADDON_LOADED" then ns.OnAddonLoaded(name) end
end)

SLASH_DESTROZASTATWEIGHTS1 = "/dsw"
SLASH_DESTROZASTATWEIGHTS2 = "/statweights"
SLASH_DESTROZASTATWEIGHTS3 = "/dupgrades"
SlashCmdList.DESTROZASTATWEIGHTS = function(msg)
    msg = strtrim((msg or ""):lower())
    if msg == "dump" then
        if ns.DumpHoveredItem then ns.DumpHoveredItem() end
    elseif msg == "ah" then
        if ns.AH and ns.AH.Toggle then ns.AH.Toggle() end
    elseif msg == "model" then
        if ns.AH and ns.AH.ExplainModel then ns.AH.ExplainModel() end
    elseif msg:match("^explain") then
        if ns.AH and ns.AH.Explain then ns.AH.Explain(msg:match("^explain%s*(.*)$")) end
    elseif msg == "trace" then
        if ns.RenderTrace then ns.RenderTrace() end
    elseif msg == "enchantdump" then
        if ns.DumpEnchants then ns.DumpEnchants() end
    elseif msg == "why" then
        if ns.AH and ns.AH.WhyText then ns.Print("AH Upgrades: " .. ns.AH.WhyText()) end
    elseif ns.Window and ns.Window.Toggle then
        ns.Window.Toggle()
    end
end
