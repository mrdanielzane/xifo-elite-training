# Elite Training — Install & Operation Guide

**Audience:** another AI assistant, or a server operator, installing this on a LandSandBoat
(LSB) / XI Forever Offline style FFXI private server. This document is deliberately
high-detail. Read `notes.md` alongside it for the config schema and the known caveats.

---

## 0. What you are installing

Four files, all living in `server/modules/custom/lua/`:

| File | Role |
|---|---|
| `elite_training.lua` | The engine — trade handling, NM spawning, casket reward, augment packing. |
| `elite_training_data.lua` | The data/config — zones, tiers, NM templates, augment pool, rules. |
| `deploy_elite.py` | The installer — writes per-zone NPC scripts, patches `init.txt` and `npcs.yaml`. |
| `elite_training.selftest.py` | Offline determinism test. Needs `lupa` (a Python→Lua bridge); optional but recommended. |

The engine and data files load as a server module; the deploy script does the per-zone
wiring that a module alone cannot do.

---

## 1. Prerequisites

- A running **LSB-family server** with the standard layout:
  `server/modules/`, `server/scripts/zones/<Zone>/npcs/`, `server/data/zones/<Zone>/npcs.yaml`.
- **Fields of Valor must already exist** on the server — every FoV zone must have its native
  `Field Manual` NPC (`scripts/zones/<Zone>/npcs/Field_Manual.lua`). The deploy script finds
  FoV zones by globbing for `Field_Manual.lua`; if there are none, it stops with an error.
- **Python 3** on the machine (only to run the deploy script and the selftest).
- Write access to `server/modules/`, `server/scripts/zones/`, `server/data/zones/`.

> This content targets the **level-75 era** (the era Elite Training shipped in). It assumes
> an era-75 database. On a later-era server the zone/tier table still loads, but re-tune
> `elite_training_data.lua` for your level cap.

---

## 2. Install, step by step

### Step 1 — copy the four files
Copy everything from this repo's `lua/` folder into the server's custom-module folder:

```
server/modules/custom/lua/elite_training.lua
server/modules/custom/lua/elite_training_data.lua
server/modules/custom/lua/deploy_elite.py
server/modules/custom/lua/elite_training.selftest.py
```

Create `server/modules/custom/lua/` if it does not exist.

### Step 2 — run the deploy script from the server root
```bash
cd server
python modules/custom/lua/deploy_elite.py
```

This does four things, idempotently:
1. **Creates `Field_Parchment.lua`** in each FoV zone's `scripts/zones/<Zone>/npcs/` folder,
   routing `onTrigger` → `xi.regime.eliteParchmentOnTrigger` and `onTrade` →
   `xi.regime.bookOnTrade`. (The parchment entity already exists in every FoV `npcs.yaml`
   but had no script, so it was inert.)
2. **Edits `modules/init.txt`** to load the two Lua files — **data file first, engine
   second** (the engine reads the data at load time).
3. **Cleans up** any hooks left by earlier builds.
4. **Patches each zone's `npcs.yaml`** to add `entity_flags: 27` and `name_prefix: 32` to the
   Field Parchment entity, so the client enables the **gil slot** in its trade window. (The
   parchment was cloned from the passive Field Manual book, which lacks these.)

**Preview before applying:**
```bash
python modules/custom/lua/deploy_elite.py --check    # report only, writes nothing
```

**Undo everything it added:**
```bash
python modules/custom/lua/deploy_elite.py --undo
```

### Step 3 — restart the server (first install only)
Restart so the module (the two Lua files now listed in `init.txt`) loads. A later re-run of
the deploy script does **not** need a restart unless you have edited the two `.lua` files.

### Step 4 — verify
- Server boots with no Lua error mentioning `elite_training`.
- A Field Parchment NPC in any FoV zone responds when you trade or examine it.
- (Optional) run the selftest — see §4.

---

## 3. ⚠️ Updates may break this — re-run the installer

Private-server launchers (including XI Forever Offline's) **re-extract stock data files on
"Update."** That overwrites `server/data/zones/<Zone>/npcs.yaml`, **wiping the
`entity_flags`/`name_prefix` patch** from Step 2.4 — after which the Field Parchment's gil
slot goes dead again (gear and seals still work, but gil trades silently fail).

**After any launcher update, re-run the deploy script:**
```bash
cd server
python modules/custom/lua/deploy_elite.py
```

It is idempotent: it re-applies only what is missing and touches nothing already correct.
This is exactly why the installer ships as a re-runnable script rather than a one-time patch.

> An update could also change the engine's assumptions (trade API, casket mixins, augment
> exdata format). If something behaves oddly after an update, run the selftest first (§4),
> then check the server log for `elite` errors. Treat a major LSB bump as "re-verify," not
> "assume still working."

---

## 4. The selftest (offline, no server needed)

```bash
# needs the lupa package:  pip install lupa
python modules/custom/lua/elite_training.selftest.py
```

It loads `elite_training_data.lua` through a Lua bridge and runs ≈20k checks: the per-tier
zone counts, the augment scaling curve (tier 0 vs tier 7 magnitude), that a negative
("cursed") augment can appear, and — importantly — that **no augment category can ever roll
empty** (the roller is hardened to skip empty pools). Expect `ALL PASS`.

Run `python` with `-I` if you are running it from an untrusted working directory.

---

## 5. How it works (architecture)

```
Field Manual (native book)
   └─ player buys an "Elite Training" rank (tabs)        → E.tier
Field Parchment (this mod, per zone)
   ├─ onTrigger  → shows regime status / Playstyle choice
   └─ onTrade    → xi.regime.bookOnTrade
         ├─ gil only      → returns 2× gil           (E.rules.gilReturnMult)
         ├─ Beastmen's Seals → seal reward           (E.rules.sealReturnMult)
         └─ equipment     → spawns the Elite NM, remembers the traded item
Elite NM  (spawned at runtime via zone:insertDynamicEntity, cloning E.template[family])
   └─ on death → brown casket (Treasure_Casket entity, model E.chestModelId)
         └─ on claim → player gets the traded item back, AUGMENTED
                       + a chat echo listing every augment rolled
```

**Key design properties:**
- **No SQL / no new DB rows for the NM.** It is cloned from an existing same-family mob group
  at runtime (the `/fafnir`/Garrison mechanism). Adding a zone = one row in `E.zone` + a
  template in `E.template`, then re-run deploy. No restart to add zones beyond the first load.
- **Engine never contains zone numbers.** All tuning is in `elite_training_data.lua`.
- **Augment value is per-item, rolled at reward time** and stored in the item's exdata (the
  same way the Abyssea "Sturdy Pyxis" stores a random augment value), which is how one
  augment id scales from +1 at Introduction to +9 at Chapter 7.
- **The reward is echoed to chat** because the in-menu augment preview is unsolved (see the
  README's PSA). The item itself is always correct.

---

## 6. How to use it (the player)

1. At any Fields of Valor **Field Manual**, buy the **Elite Training** rank you want with
   tabs (Introduction through Chapter 7; higher chapters cost more tabs and allow higher
   item levels + stronger augments).
2. Go to that zone's **Field Parchment** and **trade it the gear you want augmented** — one
   weapon or armor piece at or below the zone's item-level cap. You may add gil and/or
   Beastmen's Seals in the same trade for extra rewards.
3. A tier-scaled **Elite NM** spawns, claimed to you, under a time limit
   (`E.rules.timeLimit`, default 30 min) and a distance limit from the book.
4. Kill it. A **brown casket** appears. Open it and choose **"Take this item?"** — your gear
   returns augmented, and your chat log lists the augments.
5. Redeeming **consumes the rank** (`keepRegimeOnRedeem = false`) — buy it again at the book
   for another pop. There is also a per-parchment cooldown (`E.rules.cooldownHours`).

**Playstyle modes:** a *Normal* roll gives small, retail-feel augments from the safe pools; a
*Random Playstyle* roll pulls from the full pool (including trait% augments like Double
Attack and a small chance of a 4th augment or a cursed negative one). See `notes.md`.

---

## 7. Tuning (where to change things)

Everything is in `elite_training_data.lua`:

| Want to change… | Edit… |
|---|---|
| Which zones / NMs / tiers exist | `E.zone` |
| What a family's NM looks like (its clone source) | `E.template` |
| NM level per tier | `E.tierLevel` |
| Which augments can roll, and their text | `E.pool` (+ `E.NORMAL_POOLS` / `E.RANDOM_POOLS`) |
| Augment magnitude per tier | `E.scale` / `E.normalCap` |
| Time limit, cooldown, augment counts, reward ratios, chest lifetime | `E.rules` |
| Trade caps (gil / seals) | `E.gilCapFor` / `E.sealCapFor` |

After editing a `.lua` file, restart the server (Lua modules load at boot). After a launcher
update, re-run the deploy script (§3).

For a complete breakdown of **every augment, the per-chapter magnitude tables, and the stat/display
math** (including the Damage-Taken multiplier behaviour), see
**[`docs/augment-reference.md`](docs/augment-reference.md)** (HTML copy beside it). Note the magnitudes
ship **tuned a bit above retail** and are fully configurable in `elite_training_data.lua`.
