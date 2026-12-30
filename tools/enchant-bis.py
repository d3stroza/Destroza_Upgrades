#!/usr/bin/env python3
"""Builds Destroza_Upgrades/EnchantBiS.lua from Raid Breakdown's enchant data,
so the addon and the website share one BiS list.

  python3 tools/enchant-bis.py                 reads the data from GitHub
  python3 tools/enchant-bis.py ../raid-breakdown        reads a local checkout

The rules are enchStd() in Raid Breakdown's app.js; its default limits are read
from there.
"""
import json, os, re, sys, urllib.request

RAW = "https://raw.githubusercontent.com/d3stroza/Raid-Breakdown/main/"
SPEED, MINOR_SPEED = 8737, 911      # boots: +8 % is always best, +4 % always fine
# Raid Breakdown's slot index -> inventory slot (18 = a two-hander in the main hand)
SLOT = {"0": "1", "1": "2", "14": "15", "4": "5", "8": "9", "9": "10", "7": "8", "15": "16", "16": "17", "18": "2H"}
# enchants that come from an item: name (without the part in brackets) -> effect
ITEM_ENCHANTS = {
    "Wild Leather Armor Kit": 8719, "Forceful Rugged Armor Kit": 8491, "Mystic Rugged Armor Kit": 8492,
    "Rugged Armor Kit": 8490, "Mystic Thick Armor Kit": 8489, "Forceful Thick Armor Kit": 8488,
    "Thick Armor Kit": 8487, "Core Armor Kit": 2503, "Enchant Boots - Speed": SPEED,
    "Thorium Shield Spike": 1704, "Iron Shield Spike": 43, "Mithril Shield Spike": 463,
    "Arcanum of Rapidity": 2543, "Arcanum of Focus": 2544, "Arcanum of Protection": 2545,
    "Lesser Arcanum of Constitution": 1503, "Lesser Arcanum of Tenacity": 1504,
    "Lesser Arcanum of Resilience": 1505, "Lesser Arcanum of Rumination": 1483,
    "Lesser Arcanum of Voracity (+8 Strength)": 1506, "Lesser Arcanum of Voracity (+8 Stamina)": 1507,
    "Lesser Arcanum of Voracity (+8 Agility)": 1508, "Lesser Arcanum of Voracity (+8 Intellect)": 1509,
    "Lesser Arcanum of Voracity (+8 Spirit)": 1510,
}
ARCANA = [2543, 2544, 2545, 1503, 1504, 1505, 1506, 1507, 1508, 1509, 1510, 1483]


def load(name):
    if len(sys.argv) > 1:
        with open(os.path.join(sys.argv[1], name), encoding="utf-8") as f:
            return f.read()
    with urllib.request.urlopen(RAW + name, timeout=60) as r:
        return r.read().decode("utf-8")


ep, ench = json.loads(load("data/enchant-ep.json")), json.loads(load("data/enchants.json"))
# the website's default limits: BiS from .. %, fine from .. %, or fewer than .. DPS behind
limits = re.search(r"const LIM_DEF = \{.*?\bench: \[([\d.]+), ([\d.]+)\].*?\benchGap: \[([\d.]+),", load("app.js"))
if not limits:
    sys.exit("LIM_DEF not found in app.js")
BEST, OK, GAP = map(float, limits.groups())
names, spells = {}, {}
for sid, name in ench["recipeNames"].items():
    e = ench["ench"].get(sid)
    if not e or sid == "1217203":    # an old duplicate, dropped on the website too
        continue
    names[name] = e["enchant"]
    spells[int(sid)] = e["enchant"]
spells.setdefault(1328948, SPEED)


def effect(name):
    short = re.sub(r" \(.*\)$", "", name)
    for n in (name, short):
        if n in names:
            return names[n]
        if n in ITEM_ENCHANTS:
            return ITEM_ENCHANTS[n]
    sys.exit("Unknown enchant in enchant-ep.json: " + name)


# What a spec can put on the slot at all: enchOptions() / kindsFor() in app.js.
SLOT_WORD = {"1": ["Necklace"], "4": ["Chest"], "7": ["Boots"], "8": ["Bracer"], "9": ["Gloves"], "14": ["Cloak"],
             "15": ["Weapon", "2H Weapon"], "16": ["Shield", "Off-Hand", "Weapon"], "18": ["2H Weapon", "Weapon"]}
SHIELD = {"PALADIN Holy", "PALADIN Holy Shock", "PALADIN Protection", "SHAMAN Elemental", "SHAMAN Restoration",
          "WARRIOR Protection"}
HELD = SHIELD - {"PALADIN Protection", "WARRIOR Protection"} | {"DRUID Balance", "DRUID Restoration"}
ARMOR = {"WARRIOR": 4, "PALADIN": 4, "HUNTER": 3, "SHAMAN": 3, "ROGUE": 2, "DRUID": 2}


def kinds(spec, idx):
    """[(inventory type, item class, subclass)]"""
    cls = spec.split(" ")[0]
    if idx == "18":
        return [] if cls == "ROGUE" or spec in ("WARRIOR Protection", "PALADIN Protection") else [(17, 2, 10)]
    if idx == "15":
        return [(13, 2, 7)]
    if idx == "16":
        out = [(14, 4, 6)] if spec in SHIELD else []
        if spec in HELD or cls in ("MAGE", "WARLOCK", "PRIEST"):
            out.append((23, 4, 0))
        if cls in ("ROGUE", "HUNTER") or spec in ("WARRIOR Fury", "SHAMAN Enhancement"):
            out.append((13, 2, 7))
        return out
    sub = {"1": 0, "14": 1}.get(idx, ARMOR.get(cls, 1))
    return [({"1": 2, "14": 16, "4": 5, "8": 9, "9": 10, "7": 8}[idx], 4, sub)]


def fits(e, kind):
    inv, cls, sub = kind
    if e["class"] == 2:
        return cls == 2 and bool(e["sub"] >> sub & 1)
    if e["inv"]:
        return bool(e["inv"] >> inv & 1) and not (e["sub"] and cls == 4 and not e["sub"] >> sub & 1)
    return cls == 4 and bool(e["sub"] >> sub & 1)


def possible(spec, idx, name):
    if idx == "0":
        return True
    ks = kinds(spec, idx)
    short = re.sub(r" \(.*\)$", "", name)
    if short.endswith("Armor Kit"):
        return idx in ("4", "7", "9")
    if short.endswith("Shield Spike"):
        return idx == "16" and any(k[0] == 14 for k in ks)
    return any(ench["recipeNames"].get(sid) == name and sid != "1217203" and any(fits(e, k) for k in ks)
               and any(name.startswith("Enchant %s -" % w) for w in SLOT_WORD[idx])
               for sid, e in ench["ench"].items())


later = set(ep["later"])
specs = {}
for spec, slots in ep["pct"].items():
    if not re.fullmatch(r"[A-Z]+ [A-Za-z ]+", spec):
        sys.exit("Unexpected spec name: " + repr(spec))
    out = specs[spec] = {}
    for idx, pct in slots.items():
        pct = {n: v for n, v in pct.items() if possible(spec, idx, n)}
        gap = ep.get("gap", {}).get(spec, {}).get(idx, {})
        best = [effect(n) for n, v in pct.items()
                if n not in later and (v >= BEST or (v >= OK and gap.get(n, 99) < GAP))]
        ok = [effect(n) for n, v in pct.items() if v >= OK]
        if idx == "7":
            best = [SPEED] + [e for e in best if e != MINOR_SPEED]
            ok = [MINOR_SPEED] + ok
        if idx == "0":
            ok += ARCANA
        best = list(dict.fromkeys(best))
        ok = [e for e in dict.fromkeys(ok) if e not in best]
        if best:
            out[SLOT[idx]] = (best, ok)

source = re.sub(r'[^\w .()+-]', "", ep["source"])
lua = ["-- Destroza_Upgrades EnchantBiS.lua",
       "-- GENERATED by tools/enchant-bis.py from Raid Breakdown's data/enchant-ep.json",
       "-- (github.com/d3stroza/Raid-Breakdown) - do not edit by hand.",
       "-- Per spec and equipment slot: \"best | fine\" as enchant effect IDs; an enchant",
       "-- in neither list does not fit the spec. 2H = a two-hander in the main hand.",
       "local _, ns = ...", "",
       'ns.ENCHANT_BIS_SOURCE = "%s"' % source, "",
       "-- enchanting recipe -> enchant effect", "ns.ENCHANT_EFFECT = {"]
row = []
for sid in sorted(spells):
    row.append("[%d]=%d" % (sid, spells[sid]))
    if len(row) == 8:
        lua.append("    " + ", ".join(row) + ","); row = []
if row:
    lua.append("    " + ", ".join(row) + ",")
lua += ["}", "", "-- not in the game yet: never picked", "ns.ENCHANT_LATER = { %s }" %
        ", ".join("[%d]=true" % e for e in sorted({effect(n) for n in later})), "", "ns.ENCHANT_BIS = {"]
for spec in sorted(specs):
    lua.append('    ["%s"] = {' % spec)
    for slot in sorted(specs[spec], key=lambda s: 99 if s == "2H" else int(s)):
        b, o = specs[spec][slot]
        key = "[%s]" % slot if slot != "2H" else '["2H"]'
        lua.append('        %s = "%s|%s",' % (key, ",".join(map(str, b)), ",".join(map(str, o))))
    lua.append("    },")
lua += ["}", ""]
path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Destroza_Upgrades", "EnchantBiS.lua")
with open(path, "w", encoding="utf-8", newline="\n") as f:
    f.write("\n".join(lua))
print("EnchantBiS.lua: %d specs, %d recipes, %s" % (len(specs), len(spells), source))
