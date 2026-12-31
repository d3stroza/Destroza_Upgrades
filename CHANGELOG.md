# Patch notes – Destroza Upgrades

## v2.17.3

- The comparison under Naowh's Enchanting window and the arrows in its recipe list now follow right after you enchant an item you are wearing. They kept comparing with the old enchant.

## v2.17.2

- AH Upgrades: the "Out of date" / scan panel is smaller and only covers the character, the last results stay readable.
- Random suffix items were never found ("0 random suffix variants"): WoW Forever keeps the suffix in another place of the item link. Scan once more at the Auction House.

## v2.17.1

- AH Upgrades: with "Upgrades" selected, the slots show the items to buy too, and the character puts them on again once its model has finished loading, weapons in hand. "Equipped" shows what you wear in both places.
- The character no longer turns with the mouse and is a bit larger.
- `/dsw model` lists what the game says about each item on the character, in case one does not show.

## v2.17.0

AH Upgrades, reworked:

- **Rank by** (Score / Value / Long-term) now decides everything on the page: the item each slot shows, the ranks and colours, the list in the middle and the offers below. Default: Score.
- **How long an upgrade lasts**: every upgrade is compared with the items on the Auction House you can wear in the next 15 levels. A small bar and "until 40" show when something clearly better comes; the tooltip names that item and its price. Drops and quest rewards are not compared.
- **Long-term** ranks by score x levels per gold, so an expensive item you keep for 10 levels can beat a cheap one you replace soon.
- **Random suffix items** ("... of the Bear") are read from the normal Auction House scan. The slow "Check random bonus" search is gone. Scan once after this update to fill the list.
- **Your character** in the middle, wearing what you have on or all suggested upgrades (drag to turn), next to the ranking.
- **Budget**: enter an amount of gold and the page picks the combination over all slots with the most score for it.
- A two-hander and an off hand item are no longer suggested together.

## v2.16.5
- Fixed: effects with a zone bonus behind them were not counted at all, like the block damage of Unearthed Barrier ("Deals 6 to 38 Nature damage every time you block. Damage is doubled in swamps."). They now count with the number the tooltip shows, so the bonus is included while you are in such a zone.

## v2.16.4
- Recovery was scored too low: it now counts 5 heals a minute while leveling and 4 at level 60 (before: 3).
- Fixed: the tooltip line in the enchant list that says what a proc counts as disappeared once the game had loaded the reagents.

## v2.16.3
- Armor kits show up from the character level they ask for, and only on gear with the item level they need (before: all of them at level 60 only). The Light, Medium and Heavy kits were added.
- Recovery is scored with the health your character has now instead of 5000.
- Insight is no longer offered to warriors and rogues, who have no mana.

## v2.16.2
- Enchants tab: "New enchant" now shows the enchant that is on the gear until you pick another one, instead of "keep current".
- Fixed: a picked enchant counted as done as soon as any enchant was put on the item, and one that was already on the gear still asked for materials. It now compares with the real enchant; a pick is dropped when you put something else on that item.
- Scores on the Enchants tab show one decimal.

## v2.16.1
- Fixed: a gain of "+0.0" could show next to an enchant you already have.

## v2.16.0
- Enchants tab: BiS lists per spec, the same ones Destroza Raid Breakdown uses (both are made from one data file, simulated with WoWSims Forever). Your enchants and the ones you can pick are marked BiS, fine or off-spec. Level 60 only.
- "Best for my profile" now goes by that list; among several BiS enchants it takes the one with the highest score. It leaves slots alone that already have a BiS enchant. The list follows the profile's name and can be changed (or switched off) in the new "BiS" menu.
- Proc enchants have a score: Crusader (+48 Strength), Fiery Weapon, Lifestealing, Grand Sorcerer, Revelation, Insight, Recovery and Absorption count as their average over a fight. The tooltip in the enchant list says what each one counts as.
- Armor kits (at level 60) and shield spikes can be picked.
- Enchants that are not in the game yet are marked "later" and never picked by "Best for my profile".
- Fixed: Lesser Arcanum of Constitution counted as 100 health instead of Forever's 150.

## v2.15.3
- Fixed: many enchants already on your gear had a score of 0, because the addon only read "+5 Agility" and not "Stamina +9", "HP +150" or "Defense +4 and Stamina +10". Gains on the Enchants tab are now the real difference, and "Best for my profile" no longer suggests the enchant you already have. The same goes for "Count enchants on equipped items" and Naowh's enchant comparison.
- Shield spikes ("Thorium Spike (20-30)") count as Damage on Block, with their average.
- Procs and speed (Crusader, Minor Speed) still have no score.

## v2.15.2
- Enchants tab: the Neck slot was missing. It now has its own row with Forever's necklace enchants (Strength, Agility, Spell Power, Healing Power, Deflection), and "Best for my profile", the materials and the mini view include it.
- Naowh Professions: necklace enchants are compared with the necklace you wear, so they get upgrade arrows too.

## v2.15.1
- Fixed: "Warrior Protection" (and other Warrior tank profiles) offered off-hand weapons instead of shields, because weapon DPS outscored every shield. Off-hand weapons are now excluded there. Existing profiles are changed once, unless you gave off-hand weapons a weight yourself.
- Profiles that exclude off-hand weapons no longer compare one-handers with an empty off hand.

## v2.15.0
- AH Upgrades: two marks in the list of a slot. SCORE = the biggest score increase, VALUE = the most score per gold, both within your max. price. One item can have both.
- AH Upgrades: the offers are sorted by "Biggest score" by default. Existing settings are switched once; you can change it back under Sort.
- Clicking a slot without an offer now stays on that slot and says so, instead of jumping to another one.
- The max. price tooltip says that the limit counts for each item on its own, not for all slots together.

## v2.14.2
- Ratings counted 10x too high (or 14x for crit) on items whose tooltip line the addon did not read: the game's item stats give Forever's ratings in rating points (10 hit rating = 1%), the weights are per 1%. Hit, crit, haste, expertise, dodge, parry and block from the game's item stats are now turned into their percent first (points per 1% as Naowh's StatWeights reads them: hit/haste/expertise 10, crit 14, dodge 12, parry 15, block 5). Affects every profile.

## v2.14.1
- Warrior Protection: Expertise at level 60 lowered from 131 to 65 per 1%. The tank sim it came from sat at the hit cap and put the leftover value on Expertise; 1% Expertise takes 1% off both dodge and parry (about twice Hit) plus a little for the boss's parry haste. Profiles that still hold 131 are changed once.

## v2.14.0
- Naowh Professions: the "Stat Weights vs. current enchant" lines now sit in a small panel of their own under Naowh's window - inside the detail pane they covered the reagents of recipes with many of them.
- New /dupgrades trace: for 10 seconds counts what makes Naowh's profession window draw itself again and who asks the game for item data, then prints the top callers (to find the remaining flicker).

## v2.13.2
- AH Upgrades with a Weapon Skill profile: the weapon slots now offer every weapon type you can wield, not only weapons better than the one in your hand (a 2H Axe is slower than your dagger, but you may want to level Two-Handed Axes). One weapon per type - the best by your sort - with the type in front.

## v2.13.1
- Weapon Skill profiles (Warrior, Rogue, Hunter): the off hand swings too, so it gets a weapon - held-in-off-hand items (orbs) and shields no longer count. The Paladin profile keeps them (Paladins can't dual-wield). Profiles you have not edited are updated.

## v2.13.0
- AH Upgrades with a Weapon Skill profile: the Main Hand, Off Hand and Ranged offers show the best 2 weapons of every weapon type, with the type in front ("Dagger", "Sword", "2H Axe", ...), so you find the fastest cheap weapon for the skill you are leveling. Other profiles keep the full list.

## v2.12.1
- Weapon Skill profiles: fast weapons first - more hits, more chances for a skill-up. Weapon speed counts far more than Intellect (-20 per second of speed: a 1.5 weapon beats a 2.8 one by 26 points), Intellect only decides between equally fast weapons. Every weapon type has a base of 100 so weapon scores and gains stay normal. Profiles you have not edited are updated.

## v2.12.0
- New profiles "Warrior Weapon Skill", "Paladin Weapon Skill", "Rogue Weapon Skill" and "Hunter Weapon Skill": only Intellect counts, for leveling weapon skills in cheap Intellect gear from the AH (Intellect makes weapon skill rise faster). Off by default - switch them on for a character on the Profiles page. Light blue (#8CD9FF).

## v2.11.1
- Fixed: Naowh's profession window kept redrawing itself (the reagents flickered) on characters with unlearned recipes that need an item Forever doesn't have (e.g. item 234011). The arrows asked Naowh on every redraw whether each unlearned recipe can be learned now, which made it request that item again, and every "no such item" answer redrew the window. The answer is now kept per recipe until your skills or recipes change, and items the server reports as missing are not asked for again for 5 minutes.

## v2.11.0
- Window buttons in Windows style, drawn as icons: X closes (red on hover), one square = Maximize (Enchants checklist), two squares = Restore Down (big window, Enchants tab: opens the checklist and closes the window).

## v2.10.4
- Enchants tab: practical enchants (run and mount speed, gathering and fishing skill, stealth, Lotus Claw) show "Utility" instead of "?". Proc and threat enchants stay unrated ("?").

## v2.10.3
- Enchants: checked against every enchant text in WoW Forever. 59 more enchants are rated now - older wordings ("increases the wearer's Agility by 3", "the Stamina of the wearer by 2", "add 5 to Intellect", "resistance to fire by 10", "add 65 Spell Power", "do +9 damage", "1% chance to dodge", "1% critical strike chance", "+1% attack speed"), school spell power on gloves, Winter's Might, and healing enchants with their spell damage part.
- Beastslayer and Elemental Slayer no longer count as plain weapon damage (they only work against one kind of enemy).
- /dupgrades enchantdump writes every enchant text into the saved variables (for checking new enchants).

## v2.10.2
- Fixed: enchants worded "+3 Stamina", "+30 Armor", "+2% chance to block" ... (shield and other enchants) had no score ("?"). The Enchants tab and enchant recipe arrows now rate them.

## v2.10.1
- Flat Health and Mana now count as 1 Stamina / 1 Intellect per 16.5 (15 per point, +10 % from Blessing of Kings) instead of 10 Health / 15 Mana. Applies to item scores, enchant scores and the Enchants tab.

## v2.10.0
- New tab **Enchants**: your gear slot by slot - item with icon, the enchant it carries and its score - and the enchant you want.
  - Click a slot's enchant to see every enchant for that slot (Naowh's Enchanting recipes, and for head and legs the arcanums from librams), best score for the chosen profile first, with cost and score per gold. Right-click: keep the current enchant.
  - Scores use the stat profile picked at the top. Health counts as Stamina (10 : 1), mana as Intellect (15 : 1), weapon damage as the weapon's DPS; an enchant whose stats the profile does not weight shows "?".
  - "Best for my profile" picks for every slot the enchant with the highest score when it beats the one you have.
  - Costs at Naowh's AH price. Arcanums: Lorekeeper Lydros (Dire Maul: libram, Pristine Black Diamond, Large Brilliant Shards and a soulbound part) and Mathredis Firestar (Burning Steppes: libram, Black Diamond, materials and 30 gold). Lesser arcanums are bought on the AH when that is cheaper than the turn-in; Lung Juice Cocktail and Gizzard Gum are priced by their Blasted Lands mats.
  - Materials list: what all picked enchants need, what your characters hold (bags, bank, mail via Syndicator), what is left to buy, what you have to loot yourself (soulbound), and where to turn in librams. "Shopping List" puts the missing parts on Naowh's Shopping List.
  - Mini view: the picked enchants as a checklist (done once the new enchant is on the item) with their materials; a maximize button opens the big window again. Opening the mini view closes the big window.

## v2.9.0
- New title bar like Destroza QoL and Crafts: "Destroza Upgrades", text tabs with an accent line, version and x at the right.
- Tabs: **Stat Weights | AH Upgrades | Settings | Profiles**. Settings replaces the gear button; Profiles holds the account-wide settings profiles (the "Settings profiles" button is gone).
- Shared Destroza Profiles (v2): the profile panel can sit inside a tab; the stand-alone window with every Destroza addon stays (QoL > Character Setup > Destroza Profiles).

## v2.8.0
- Same look as Destroza_QoL and Destroza_Crafts: EllesmereUI's warm dark panel and font, faint white borders, buttons with an accent border on hover (22 px high), the standard pill switch (Media/toggle-pill, toggle-knob), edit boxes, slider tracks, menus and a thin white scrollbar in the same style. New media files: restart WoW once.

## v2.7.13
- "Warrior Arms" at level 60 takes a WoWSims-style DPS sim's weights ("Pre-BiS - Arms", Attack Power = 1, under the hit cap): Strength 2.2, Agility 1.76, Hit 50.3, Crit 32.48, Haste 12.9, Expertise 15.7, two-hander DPS 16.71 (Melee DPS 14 + Two-Hand DPS 2.71). Stats the sim doesn't weigh (Stamina, Armor, Dodge, Parry, Hp5, resistances, weapon speed) stay. Strength and Two-Hand DPS change from 55 on only; once, and in the example for new profiles.

## v2.7.12
- "Warrior Protection" at level 60 also takes the tank sim's offensive weights: Strength 2.3, Agility 2.22, Crit 22.8, Haste 10, Expertise 131. Hit stays at 27.6 (the sim was at the hit cap) and Weapon DPS at 13.8 (the sim's 5.2 is far below every other source). Levels 1-54 unchanged; once, and in the example for new profiles.

## v2.7.11
- "Warrior Protection" at level 60 takes its survival weights from a WoWSims-style tank sim ("Pre-BiS - Offensive", threat and mitigation mixed, converted to Attack Power = 1): Stamina 4.26, Armor 0.33, Dodge 4.89, Parry 9.44, Defense 2, Block 0, Block Value 2.89, Hp5 0.48. Offense and Hit stay (the sim's gear was at the hit cap). Levels 1-54 unchanged; once, and in the example for new profiles.

## v2.7.10
- "Warrior Protection": Attack Power is 1 again at level 60 (2.7.9 left it at 0.84). Every level-60 weight x1.19, so all ratios and upgrades stay the same; weights that didn't scale with level (Damage on Block, Damage when Struck, resistances) now climb from 55 like the rest, levels 1-54 unchanged. Level 60 now: Strength 2.26, Stamina 3.45, Hit 27.6, Crit 24.2, Haste 14.5, Expertise 93.9, Weapon DPS 13.8, Defense 3.33.

## v2.7.9
- "Warrior Protection" at level 60 takes the offensive weights from Naowh's simmed Forever defaults (MythicSim threat sim, converted from Stamina = 1 to this profile's Stamina 2.9): Strength 1.9, Attack Power 0.84, Hit 23.2, Crit 20.3, Haste 12.2, Expertise 78.9, Weapon DPS 11.6. Defense goes halfway to Naowh's (1.3 -> 2.8). Survival weights, Agility and every stat Naowh doesn't weigh (Damage on Block, Damage when Struck, Parry, Hp5, resistances, ...) stay as they were. Levels 1-54 are unchanged: Strength and Attack Power now climb from 55 like the other tank stats. Once, and in the example for new profiles.

## v2.7.8
- WoW Forever patch (1 Stamina = 15 health, was 10): Stamina x1.25 in the profiles "Troll Warrior Sustain", "Warrior Protection" and "Warrior Arms PvP", once, plain and level-scaled weights. Not the full x1.5, because armor, dodge and parry gain too (their worth scales with total health, which rises about x1.3). New example seeds use the new values.

## v2.7.7
- AH Upgrades: slot and item icons are zoomed in slightly (edges cropped by 8%), like EllesmereUI.

## v2.7.6
- Profession tools never get an upgrade arrow and are never suggested by AH Upgrades: Mining Pick, Arclight Spanner, Gyromatic Micro-Adjustor, Blacksmith Hammer, Skinning Knife, Finkle's Skinner, all fishing poles (Fishing Pole, Strong, Darkwood, Big Iron, Blump Family, Nat Pagle's Extreme Angler FC-5000, Arcanite), Lucky Fishing Hat and Nat Pagle's Extreme Anglin' Boots.

## v2.7.5
- Armor types and Dual Wield that the trainer only teaches at a certain level (Mail for Shamans and Hunters at 40, Plate for Warriors and Paladins at 40, Dual Wield) no longer count as upgrades while leveling. They count from 5 levels before you can learn them (e.g. Mail for a Shaman from level 35).

## v2.7.4
- Addon icon without the round frame (only the symbol).

## v2.7.3
- New green addon icon (minimap button and AddOn list).

## v2.7.2
- "Troll Warrior Sustain": Armor 0.18 -> 0.13 (armor is worth less the more you already have; a mid value for leveling).

## v2.7.1
- "Troll Warrior Sustain" tuned for long AoE pulls: Dodge 20, Parry 20, Block 14, Agility 1.3, Stamina 2.5, Block Value 0.2 (damage stats unchanged).

## v2.7.0
- Removed the "Troll: Spirit +" setting. A Spirit bonus for Troll regeneration now belongs in the profile's own Spirit weight.
- A profile named "Warrior Immortal Puller" becomes **"Troll Warrior Sustain"** once: the troll bonus is added to its Spirit weight and Hp5 is set to 4.7 - as much per HP as Spirit's regeneration in combat.

## v2.6.0
- AH Upgrades: **heatmap** on the character slots - the stronger the tint, the better the deal (score per gold), plus a rank badge (1 = best slot).
- AH Upgrades: the price age is a coloured badge: green under 1 h, yellow under 24 h, red older.
- Settings: the arrow options (position, size, colour, several) are greyed out while no place shows arrows.
- Tooltips added for settings that had none.

## v2.5.2
- Local changes after v2.5.1 (not listed in detail).

## v2.5.1
- Fixed: Item scores now also show on the comparison tooltips ("Equipped") when you compare an item with what you are wearing.

## v2.5.0
- Renamed: **Destroza_StatWeights** is now **Destroza_Upgrades**.
- First version on GitHub (install and update via WowUp).

## v2.4.1
- Upgrade arrows now also show in **EllesmereUI's new loot roll frame**.

## v2.4.0
- PvP example profiles for 11 specs (marked silver, never activated automatically).

## v2.3.3
- AH Upgrades: new **Best random suffixes** box – which "of the …" variants are worth the most for your profile; clicking one filters the listings.

## v2.3.2
- AH Upgrades now only shows items that were actually on the Auction House in the last scan.

## v2.3.1
- Fixed: One-hand weapons were rated lower than pure main-hand weapons.
