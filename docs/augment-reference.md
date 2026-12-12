# Elite Training — Augment Reference
> Complete reference for every augment the Fields of Valor **Elite Training** reward system can roll, how magnitudes scale by chapter, and how the item/display math works. Numbers are computed from the engine's own formulas (`elite_training.lua` / `elite_training_data.lua`), so they match what the server actually produces.
**Scope:** this documents the *reward augments*. For install/operation see `../index.md`; for config and caveats see `../notes.md`; for the project story see `../README.md`.

## 1. How a reward is built
When you defeat a zone's Elite NM and claim the brown casket, the traded gear is returned with a set of augments produced by `E.rollAugments(tier, isRandom, isWeapon)`:
1. **Pick the pool set** for the mode (Normal or Random Playstyle, below).
2. **Drop weapon-only augments** (`DMG+`, `DMG-`) unless the traded item is a weapon.
3. **Choose how many augments** — 1-3 (`augMin/Max`), and in Random Playstyle a **+15% chance of a 4th**.
4. **For each slot:** in Random Playstyle there is a per-augment **~8% chance it is "cursed"** (drawn from the negative pool); otherwise a normal augment is picked and its value rolled.
5. **No duplicate augment id** appears twice in one reward.

Each augment is one **id + a value**. The id fixes *what* the augment is (and its displayed text, from the client DAT); the value is rolled per reward and is *what makes one id scale* from a small Introduction bonus to a big Chapter 7 one.

## 2. The two modes
| | **Normal** | **Random Playstyle** |
|---|---|---|
| Pools used | Weapon DMG, Main, Sub, Resist, Defensive (cats 1-5) | **All** of the above **+ Trait % and Trait flat** (cats 1-6) |
| Augment count | 1-3 | 1-3, +15% chance of a 4th |
| Magnitude | small **fixed caps** (`E.normalCap`), does **not** scale by chapter | **scales by chapter** (`E.scale`), Introduction -> Chapter 7 (~x5 growth) |
| Cursed augments | never | ~8% per augment |
| Trait augments (Double/Triple/Quad Attack, Haste%, etc.) | never | yes |

Mode is read from the server's `xi.hardcore` playstyle (`RANDOM`); a character not in Random Playstyle gets the Normal roll.

## 3. Every augment, by category

### 1. Weapon Damage
| id | Augment | mod | Scaling band | Weapon-only | Notes |
|---:|---|---:|---|:---:|---|
| 740 | DMG+ | 287 | `weaponDmg` | yes | Base weapon damage. Rolls ONLY on a weapon. |

### 2. Main Stats
| id | Augment | mod | Scaling band | Weapon-only | Notes |
|---:|---|---:|---|:---:|---|
| 512 | STR+ | 8 | `mainStat` | - |  |
| 513 | DEX+ | 9 | `mainStat` | - |  |
| 514 | VIT+ | 10 | `mainStat` | - |  |
| 515 | AGI+ | 11 | `mainStat` | - |  |
| 516 | INT+ | 12 | `mainStat` | - |  |
| 517 | MND+ | 13 | `mainStat` | - |  |
| 518 | CHR+ | 14 | `mainStat` | - |  |

### 3. Sub Stats
| id | Augment | mod | Scaling band | Weapon-only | Notes |
|---:|---|---:|---|:---:|---|
| 23 | Accuracy+ | 25 | `subStat` | - |  |
| 25 | Attack+ | 23 | `subStat` | - |  |
| 31 | Evasion+ | 68 | `subStat` | - |  |
| 35 | Magic Accuracy+ | 30 | `subStat` | - |  |
| 133 | Magic Atk. Bonus+ | 28 | `subStat` | - | player (non-pet) variant |

### 4. Resists (status-ailment resistance)
| id | Augment | mod | Scaling band | Weapon-only | Notes |
|---:|---|---:|---|:---:|---|
| 176 | Resist Sleep+ | 240 | `resist` | - | client-verified |
| 177 | Resist Poison+ | 241 | `resist` | - | client-verified |
| 178 | Resist Paralyze+ | 242 | `resist` | - | client-verified |
| 179 | Resist Blind+ | 243 | `resist` | - | client-verified |
| 180 | Resist Silence+ | 244 | `resist` | - | client-verified |

### 5. Defensive (damage-taken reduction, shown as -N%)
| id | Augment | mod | Scaling band | Weapon-only | Notes |
|---:|---|---:|---|:---:|---|
| 71 | Damage Taken | 160 | `defensive` | - | all damage; x1 steps (every %) |
| 1155 | Physical Damage Taken | 161 | `defensive` | - | x2 steps (even % only) |
| 1156 | Magic Damage Taken | 163 | `defensive` | - | x2 steps (even % only) |

### 6a. Trait % (Random Playstyle only)
| id | Augment | mod | Scaling band | Weapon-only | Notes |
|---:|---|---:|---|:---:|---|
| 143 | Double Attack+% | 288 | `traitPct` | - |  |
| 144 | Triple Attack+% | 302 | `traitPct` | - |  |
| 354 | Quadruple Attack+% | 430 | `traitPct` | - |  |
| 351 | Quick Magic+% | 909 | `traitPct` | - |  |
| 49 | Haste+% | 384 | `traitPct` | - |  |
| 140 | Fast Cast+% | 170 | `traitPct` | - |  |

### 6b. Trait flat (Random Playstyle only)
| id | Augment | mod | Scaling band | Weapon-only | Notes |
|---:|---|---:|---|:---:|---|
| 142 | Store TP+ | 73 | `traitFlat` | - |  |
| 146 | Dual Wield+ | 259 | `traitFlat` | - |  |
| 198 | Zanshin+ | 306 | `traitFlat` | - |  |
| 195 | Subtle Blow+ | 289 | `traitFlat` | - |  |

### Cursed / negative pool (Random Playstyle only, ~8% per augment)
| id | Augment | Value | Weapon-only |
|---:|---|---:|:---:|
| 46 | DMG- | -1 | yes |
| 512 | STR- | -2 | - |
| 513 | DEX- | -2 | - |
| 514 | VIT- | -2 | - |
| 50 | Slow+ | +1 | - |

*`Slow+` stores a positive value because the Slow modifier is itself detrimental; `DMG-` only appears on weapons.*

## 4. Magnitude by chapter (Random Playstyle)
> **Note:** these magnitudes are intentionally **tuned a bit above retail** so the reward feels worth the fight on a modern private server. Every number here is data in `elite_training_data.lua` (`E.scale`, `E.normalCap`, `E.rules`) — an operator can dial it up, down, or back to a retail-ish feel without touching engine code.

The rolled value for each band is interpolated linearly from its Introduction range to its Chapter 7 range:

```
lo(tier) = round( lo0 + (lo7 - lo0) * tier/7 )
hi(tier) = round( hi0 + (hi7 - hi0) * tier/7 )
value    = random integer in [lo(tier), hi(tier)]
```

Each cell is the **value range** rolled at that chapter:

| Band | Introduction | Ch 1 | Ch 2 | Ch 3 | Ch 4 | Ch 5 | Ch 6 | Ch 7 |
|---|---|---|---|---|---|---|---|---|
| Weapon DMG+ | 1-2 | 2-4 | 3-6 | 4-8 | 5-9 | 6-11 | 7-13 | 8-15 |
| Main stat + | 1-2 | 2-3 | 3-5 | 4-6 | 4-8 | 5-9 | 6-11 | 7-12 |
| Sub stat + | 2-4 | 3-6 | 5-9 | 6-11 | 8-13 | 9-15 | 11-18 | 12-20 |
| Resist + | 1-3 | 2-5 | 4-8 | 5-10 | 6-13 | 7-15 | 9-18 | 10-20 |
| Dmg-taken -% | 1-2 | 2-3 | 2-4 | 3-5 | 4-5 | 5-6 | 5-7 | 6-8 |
| Trait +% | 1-2 | 2-3 | 3-4 | 4-5 | 4-6 | 5-7 | 6-8 | 7-9 |
| Trait flat + | 1 | 1-2 | 2 | 2-3 | 2-3 | 2-4 | 3-4 | 3-5 |

**Normal mode** ignores the table above and rolls a small fixed value `random(1, cap)`:

| Band | Weapon DMG+ | Main stat + | Sub stat + | Resist + | Dmg-taken -% |
|---|---|---|---|---|---|
| cap | 3 | 3 | 5 | 3 | 2 |

*(Trait bands never appear in Normal mode.)*

### Tier map — which zone is which tier

The tier comes from the zone whose Field Parchment you use. Higher tier = a higher-level Elite NM
(tougher to kill, but better augment ranges). The value table above is indexed by this tier
(Introduction = Tier 0 ... Chapter 7 = Tier 7).

| Tier | Elite NM level | Zones (where the Field Parchment is) |
|---:|:---:|---|
| 0 | 12 | North Gustaberg, South Gustaberg, West Ronfaure, East Ronfaure, West Sarutabaruta, East Sarutabaruta |
| 1 | 20 | La Theine Plateau, Konschtat Highlands, Tahrongi Canyon, Buburimu Peninsula, Valkurm Dunes |
| 2 | 30 | Jugner Forest, Meriphataud Mountains, Pashhow Marshlands, Qufim Island |
| 3 | 40 | Batallia Downs, Rolanberry Fields, Sauromugue Champaign, Beaucedine Glacier |
| 4 | 50 | Xarcabard, Behemoth's Dominion |
| 5 | 60 | Eastern Altepa Desert, Yuhtunga Jungle, The Sanctuary of Zi'Tah |
| 6 | 70 | Western Altepa Desert, Yhoator Jungle, Cape Teriggan, Ro'Maeve |
| 7 | 78 | Valley of Sorrows, Ru'Aun Gardens |

Each reward rolls **1-3 augments** (small chance of a 4th in randomized mode). In randomized mode there
is also an **~8% chance one augment is cursed** (a drawback). `Weapon DMG+` rolls on weapons only.

## 5. How the value becomes the number you see
The client renders an augment as **`(power + 1) x scale`**, where `scale = mult/100` (mult `0` or `100` -> x1; mult `200` -> x2). So to display a value `v` the engine stores `power = round(v/scale) - 1`, and the true displayed value is `(power+1) x scale`:
- **Most augments** (mult 0): stored `power = v-1`, so the item shows exactly the rolled value.
- **`Physical/Magic Damage Taken`** (mult 200): shown in **x2 steps**, so they land on **even percentages only** — a roll of 7 displays as 8, a roll of 6 as 6.
- **Defensive augments** read as a reduction and are echoed as **`-N%`** (e.g. `Magic Damage Taken -8%`).
- **Cursed augments** use the stat's dedicated **DOWN** augment id with a *positive* magnitude (e.g. VIT- = id 521), so the server applies a real penalty and the client displays it as a minus (e.g. `VIT -2`). They are never stored as a negative value (a negative would wrap in the 5-bit field and show as a huge `+31` bonus).

The chat echo on claim uses these **displayed** values, so the message always matches the item exactly.

## 6. Damage-taken augments (DT / PDT / BDT / MDT) — the multiplier "fraction" math
The defensive augments reduce incoming damage, and they do **not** all convert a rolled value to a percentage the same way. That is the one place the augment math is a *fraction*, so it is worth spelling out.

**The damage-taken mod family** (the server modifier each augment applies):

| mod | Modifier | Short | Covers | Augment id in pool | multiplier | scale (mult/100) |
|---:|---|:---:|---|---|---:|:---:|
| 160 | Damage Taken | DT | all damage (umbrella) | 71 (Damage Taken) | 0 | x1 |
| 161 | Physical Damage Taken | PDT | physical hits | 1155 (Physical Damage Taken) | 200 | x2 |
| 162 | Breath Damage Taken | BDT | breath attacks | — (not in shipped pool) | — | — |
| 163 | Magic Damage Taken | MDT | magic damage | 1156 (Magic Damage Taken) | 200 | x2 |

> **BDT (mod 162, Breath Damage Taken)** is a real member of the family but is **not in the shipped pool** — only DT, PDT and MDT roll. If you add a BDT augment later, it follows the exact same math as whatever multiplier its augment id carries.

**The fraction.** The client renders a damage-taken augment as:

```
displayed % = (power + 1) * (multiplier / 100)
```

`multiplier / 100` is the fraction (really a scale factor). The three shipped augments fall into two cases:
- **Damage Taken (id 71, mult 0 -> treated as x1):** one power step = **1%**. It can land on **every integer percent**.
- **Physical / Magic Damage Taken (ids 1155 / 1156, mult 200 -> x2):** one power step = **2%**. These can land on **even percentages only** (2, 4, 6, 8, ...).

**Storing a target value.** The engine inverts the formula to store the power that will display the value it rolled (`packAug`), using the engine's rounding `round(x) = floor(x + 0.5)`:

```
power = round( v / scale ) - 1      (then clamped to 0..31)
shown = (power + 1) * scale
```

For the x2 augments that rounding is why two consecutive rolls collapse onto one even step. Mapping a rolled value `v` through the math:

| rolled v | x1 power | x1 shown | x2 power | x2 shown |
|---:|---:|---:|---:|---:|
| 1 | 0 | 1% | 0 | 2% |
| 2 | 1 | 2% | 0 | 2% |
| 3 | 2 | 3% | 1 | 4% |
| 4 | 3 | 4% | 1 | 4% |
| 5 | 4 | 5% | 2 | 6% |
| 6 | 5 | 6% | 2 | 6% |
| 7 | 6 | 7% | 3 | 8% |
| 8 | 7 | 8% | 3 | 8% |

Notice the x2 column: rolls **1-2 -> 2%**, **3-4 -> 4%**, **5-6 -> 6%**, **7-8 -> 8%**. The x1 column shows the rolled number unchanged.

**Per chapter.** The defensive band rolls `v` in these ranges (same interpolation as every band), which then displays as follows for the two cases:

| Chapter | rolled v | Damage Taken (x1) reduction | Physical/Magic DT (x2) reduction |
|---|---|---|---|
| Introduction | 1-2 | 1-2% | 2% |
| Chapter 1 | 2-3 | 2-3% | 2 or 4% |
| Chapter 2 | 2-4 | 2-4% | 2 or 4% |
| Chapter 3 | 3-5 | 3-5% | 4 or 6% |
| Chapter 4 | 4-5 | 4-5% | 4 or 6% |
| Chapter 5 | 5-6 | 5-6% | 6% |
| Chapter 6 | 5-7 | 5-7% | 6 or 8% |
| Chapter 7 | 6-8 | 6-8% | 6 or 8% |

**Direction / sign.** These are *reductions*. The augment id itself carries the "minus" direction (its `augments.sql` value is `-1`), so the engine stores a **positive magnitude** and the echo formats it as **`-N%`** (e.g. `Physical Damage Taken -8%`). Do **not** also negate the value in code — an earlier build did, and combined with the multiplier it produced a nonsense `-64%`. The mod classification is verified against `augments.sql`: **160 = DT (umbrella), 161 = PDT (physical only, distinct from the umbrella), 162 = BDT, 163 = MDT** — 1155 maps to 161 (PDT) and 1156 to 163 (MDT), so they are not mis-tagged as the umbrella.

## 7. The resist block — why only five ship
The augment id -> displayed-text mapping lives in the **client DAT**, the server effect lives in `server/sql/augments.sql`, and our echo label lives in the data file. All three must agree. Using Windower's `Resources/resources_data/augments.lua` (extracted from the client DATs) we confirmed this build's `augments.sql` disagrees with the client from id 181 up — and **not by a clean offset** (181/182 are swapped, 183+ scrambled):

| id | Client shows | This build's augments.sql effect | All agree? |
|---:|---|---|:---:|
| 176 | Resist Sleep | Sleep (240) | **YES** |
| 177 | Resist Poison | Poison (241) | **YES** |
| 178 | Resist Paralyze | Paralyze (242) | **YES** |
| 179 | Resist Blind | Blind (243) | **YES** |
| 180 | Resist Silence | Silence (244) | **YES** |
| 181 | Resist Petrify | Virus (245) | no |
| 182 | Resist Virus | Petrify (246) | no |
| 183 | Resist Curse | Bind (247) | no |
| 184 | Resist Stun | Curse (248) | no |
| 185 | Resist Bind | Gravity (249) | no |
| 186 | Resist Gravity | Slow (250) | no |
| 187 | Resist Slow | Stun (251) | no |
| 188 | Resist Charm | - (none in sql) | - |

Only **176-180** agree on all three sides, so the shipped resist pool is those five. To enable the rest, correct the mod on each id in `augments.sql` (then re-import + restart) and add the ids to `E.pool.resist`:

| id (client stat) | set augments.sql mod to |
|---|---|
| 181 Petrify | 246 |
| 182 Virus | 245 |
| 183 Curse | 248 |
| 184 Stun | 251 |
| 185 Bind | 247 |
| 186 Gravity | 249 |
| 187 Slow | 250 |

## 8. Worked examples
**Chapter 7, Random Playstyle, on a weapon** — count might be 3 (+ a 15% shot at a 4th). A possible roll:
- `DMG+` rolled 11  -> weapon shows **DMG+11** (weaponDmg range 8-15 at Ch7)
- `Double Attack+%` rolled 8 -> **Double Attack +8%** (traitPct 7-9 at Ch7)
- `Magic Damage Taken` rolled 7 -> **Magic Damage Taken -8%** (mult 200 rounds up to the even step)

**Introduction, Normal, on a body piece** — count 1-3, small fixed values:
- `VIT+` rolled 2 -> **VIT+2** (mainStat cap 3)
- `Resist Sleep+` rolled 1 -> **Resist Sleep+1** (resist cap 3)

## 9. Where each tier lives (zone reference)
| Tier | Chapter | Item cap | NM level | Zones (NM) |
|---:|---|---|---:|---|
| 0 | Introduction | Lv5-10 | 12 | North Gustaberg (Deathly Stinger); South Gustaberg (Grylio); West Ronfaure (Gougetooth Ganzaga); East Ronfaure (Gawky Gawain); West Sarutabaruta (Bakru); East Sarutabaruta (Bolster) |
| 1 | Chapter 1 | Lv15-20 | 20 | La Theine Plateau (Zagh); Konschtat Highlands (Thunderhead); Tahrongi Canyon (Allocamelus); Buburimu Peninsula (Ketos); Valkurm Dunes (Blue Bascinet) |
| 2 | Chapter 2 | Lv25-30 | 30 | Jugner Forest (Kumbaba); Meriphataud Mountains (Tsaagan); Pashhow Marshlands (Ballistosporer); Qufim Island (Malefic Fencer) |
| 3 | Chapter 3 | Lv35-40 | 40 | Batallia Downs (Lanky Lenglen); Rolanberry Fields (Urayuli); Sauromugue Champaign (Balam-Agab); Beaucedine Glacier (Plumbago) |
| 4 | Chapter 4 | Lv45-50 | 50 | Xarcabard (Kulili); Behemoth's Dominion (Gudanna) |
| 5 | Chapter 5 | Lv55-60 | 60 | Eastern Altepa Desert (Satyral); Yuhtunga Jungle (Nutcracker); The Sanctuary of Zi'Tah (Ruebezahl) |
| 6 | Chapter 6 | Lv65-70 | 70 | Western Altepa Desert (Monarca de Altepa); Yhoator Jungle (Kedgebelly Kate); Cape Teriggan (Kaneakeluh); Ro'Maeve (Jackpot) |
| 7 | Chapter 7 | Lv75 | 78 | Valley of Sorrows (Skahnowa); Ru'Aun Gardens (Eraser) |

---
*Generated from the live engine formulas. If you change `E.scale`, `E.normalCap`, `E.pool`, or `E.rules`, regenerate this reference so it stays truthful.*
