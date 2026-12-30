# Destroza Upgrades

Pawn-style stat weights for **WoW Forever** (successor of EUI-StatWeights). Its own window in the EllesmereUI look; works with and without EllesmereUI.

## Opening
- **Minimap button:** left-click = profiles and weights, right-click = AH Upgrades
- Top right of the settings window: **AH Upgrades** and the **gear** (settings)

## Settings window
- **Left:** profiles. Your class on top, other classes folded away. Box = profile is active on this character.
- **Right:** everything about the selected profile: class, color, priority, arrows, tooltip, active; copy, export, baseline, delete.
- **Weights:** slider with the number beside it (mouse wheel works too; typing in the field takes any value, `X` excludes, empty removes).
- **Level scaling** sits in the row ("0.6 -> 1.2"). Click it: values for level 1 and 60, even or late from a level, or make it fixed again.
- **Exclude:** red chips (click removes), "+ Type or stat" adds one.
- **Test field:** drop an item in, shows each stat x weight and the difference to what you wear. Right-click clears it.
- **Gear:** where arrows show, position, size, color, tooltip, rules, minimap button.

## AH Upgrades
- Prices from **Naowh Forever** (the release's daily data plus your own scan) - works anywhere, not only at the Auction House.
- Only items you can wear **now** that beat what you wear for the chosen profile.
- **Effective** = AH price minus vendor value. **Per gold** = score gained per gold of effective cost.
- Clicking a slot lists everything better than what you wear there, biggest score first. Marks: **SCORE** = biggest score increase, **VALUE** = most score per gold.
- **Max.** price counts for each item on its own, not for all slots together.
- Slot border **green** = among the best third, **amber** = an upgrade. Middle: what pays off most.
- Clicking an offer with the Auction House open searches it there. **Shopping list at the AH** goes through the best slots one by one.
- **Check random bonus** (Auction House only): items like "... of the Bear" are searched live and every variant is scored (marked with *).

## Coming from EUI-StatWeights
If EUI-StatWeights still loads, Destroza Upgrades takes over its profiles and settings at the first login and switches it off for that character. After that the `EUI-StatWeights` folder can be deleted.

## Commands (optional)
`/dsw` window · `/dsw ah` AH Upgrades · `/dsw dump` over an item: what is read
