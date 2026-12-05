# Elite Training — Notes & Reference

Deeper reference material for maintainers. Pairs with `index.md` (install/operation) and
`README.md` (reasoning/difficulties/PSA).

---

## 1. The augment id ↔ client-display mapping (read this before touching resists)

An augment stored in an item's exdata is an **id + a value**. Three things must agree for the
augment to be correct:

1. **The client display** — what text the game renders when you examine the item. This is
   fixed in the client's DAT files and is the player's source of truth.
2. **The server effect** — the mod the server applies, looked up by augment id in
   `server/sql/augments.sql` (`augment id → mod → stat`).
3. **Our echo label** — the text this mod prints to chat (`label` in `E.pool`).

On XI Forever Offline, the client DAT and `augments.sql` **disagree** for the resist block
from id 181 onward. The authoritative client mapping (pulled from **Windower's
`Resources/resources_data/augments.lua`**, extracted from the client DATs) is:

| id | **Client displays** | This build's `augments.sql` effect | Agree? |
|----|---------------------|-------------------------------------|:------:|
| 176 | Resist Sleep | Sleep (mod 240) | ✅ |
| 177 | Resist Poison | Poison (mod 241) | ✅ |
| 178 | Resist Paralyze | Paralyze (mod 242) | ✅ |
| 179 | Resist Blind | Blind (mod 243) | ✅ |
| 180 | Resist Silence | Silence (mod 244) | ✅ |
| 181 | **Resist Petrify** | Virus (mod 245) | ❌ |
| 182 | **Resist Virus** | Petrify (mod 246) | ❌ |
| 183 | **Resist Curse** | Bind (mod 247) | ❌ |
| 184 | **Resist Stun** | Curse (mod 248) | ❌ |
| 185 | **Resist Bind** | Gravity (mod 249) | ❌ |
| 186 | **Resist Gravity** | Slow (mod 250) | ❌ |
| 187 | **Resist Slow** | Stun (mod 251) | ❌ |
| 188 | Resist Charm | — | — |

Note it is **not a clean offset** — 181/182 are swapped and 183+ are scrambled. So "just
subtract one" would be wrong.

### What we ship
The resist pool in `E.pool.resist` contains **only ids 176–180**, the five that are
consistent across all three sources. Display, effect, and echo always agree, and **no core
server file is touched**, so the mod stays portable to other servers.

### How to enable the full resist set (optional, requires a core edit)
If you want Petrify/Virus/Curse/Stun/Bind/Gravity/Slow as well, make effect match the client
by correcting the mod on each id in **`server/sql/augments.sql`** (and re-import + restart):

| id (client stat) | change mod to | (the stat that mod produces) |
|---|---|---|
| 181 Petrify | 246 | PETRIFYRES |
| 182 Virus | 245 | VIRUSRES |
| 183 Curse | 248 | CURSERES |
| 184 Stun | 251 | STUNRES |
| 185 Bind | 247 | BINDRES |
| 186 Gravity | 249 | GRAVITYRES |
| 187 Slow | 250 | SLOWRES |

Then add those ids to `E.pool.resist` with labels matching the client column above. We did
**not** ship this because editing `augments.sql` is a global, core-data change (it affects
every augmented item on the server, not just ours) and requires a DB re-import + restart —
which conflicts with the mod's no-SQL / portable design goal. On *your own* server it is a
perfectly reasonable one-time fix.

> **Rule of thumb:** before adding any augment id to a pool, confirm all three sources agree
> for that id on your build. The Windower augments resource is the client truth; your
> `augments.sql` is the server effect. If they disagree, either skip the id or fix the sql.

---

## 2. The NM spawn templates and the "it's the wrong monster" caveat

The Elite NM is **not seeded in the database.** It is spawned at runtime with
`zone:insertDynamicEntity`, cloning an existing same-family mob group named in
`E.template[family]` (a `{zone, group}` pair). This is why no SQL or restart is needed to add
a zone.

**Caveat — family fallbacks.** XI Forever Offline is an AI-bot server; its early classic
overworld has few standard mobs in the DB, so most templates are drawn from Aht-Urhgan-era
zones that share the family model (still 75-cap content). **Seven classic families have no
group anywhere in the DB** and fall back to a same-*type* template. These are marked
`[TYPE-FALLBACK ...]` in `E.template`:

- `Dhalmels` → Greater Manticore (Beast)
- `Fly` → Hunting Wasp (Vermin)
- `Coeurl` → Wajaom Tiger (Beast)
- `Golems` → Killing Weapon (Arcana)
- `Morbols` → Dinky Funguar (Plantoid)
- `MagicPot` → Killing Weapon (Arcana)
- `Dolls` → Killing Weapon (Arcana)

A fallback NM **fights and rewards correctly** but **looks wrong** (e.g. the Ru'Aun Gardens
NM *Eraser* is a **Doll** on retail — verified against FFXIclopedia — but spawns here as an
animated weapon because no Doll group exists in the DB), and may be tuned differently from
the retail NM (the stock Killing Weapon is tankier than the retail Eraser). To fix a fallback
cosmetically, either add a real group of that family to the DB (SQL + restart) and point the
template at it, or swap the `{zone, group}` to a better-matching group that already exists.
**Verify each clone's look and moveset on its first live pop.**

`E.tierLevel` sets the NM level per tier (a little above that tier's item cap so the fight
has teeth). Tier 7 NMs are level 78.

---

## 3. Engine gotchas worth remembering

These cost us real debugging time; preserve them if you refactor the engine.

- **`onTrade` must not return a value.** A truthy return from the parchment's `onTrade` makes
  the engine treat the trade as *rejected* and hand the items back — which silently undoes
  `player:confirmTrade()` and **duplicates the traded gear.** Call the handler bare. (This is
  documented inline in the generated `Field_Parchment.lua`.)
- **`player:confirmTrade()` only consumes confirmed items.** You must call
  `trade:confirmItem(id, qty)` (or `confirmSlot`) for every item you intend to consume
  *before* `confirmTrade()`, or it survives the trade and you get a dupe. Gil is handled by
  `confirmTrade` itself (it is not a slot item).
- **The casket reward drives `Treasure_Casket` entities directly** — it does **not** use
  `xi.caskets.spawnCasket`. The module overrides `xi.caskets.spawnCasket` to skip mobs tagged
  `[elite]nm == 1`, so the native death-spawn mixin can't drop an extra ambient casket on the
  Elite NM. Ambient caskets on *other* mobs are unaffected.
- **Augment value packing.** `defensive` augments store a positive magnitude but the augment
  id encodes the "−%" direction; two of them (`mult = 200`) land on even percentages only, so
  the packer scales the power accordingly. `negativePool` entries carry an explicit signed
  value. If you add augments, mirror the band/`neg`/`pct`/`mult` conventions in `E.pool`.
- **Gil trade slot** depends on `entity_flags: 27` + `name_prefix: 32` on the parchment
  entity in `npcs.yaml` (deploy Step 2.4). A launcher update wipes this — re-run deploy.

---

## 4. The unsolved augment-preview (summary; full PSA in README)

The brown casket's **"Take this item?"** menu shows the base item, not its augments, because
the generic treasure-casket event never performs the two-step client item-update that renders
augments in a confirmation menu. We believe retail FoV Elite chests fired a **specific event
(CSID)** that does this render. We removed the dead experiment (an `onEventUpdate` handler we
could not make fire) and ship the **chat echo** instead, which is reliable. If you can supply
the CSID or a packet capture, the preview can be restored — see the README PSA.

---

## 5. Uninstalling cleanly

`python modules/custom/lua/deploy_elite.py --undo` removes the generated
`Field_Parchment.lua` scripts, reverts the `npcs.yaml` entity patch, and drops the two Lua
files from `init.txt`. It does **not** touch the database — the character variables this mod
sets (regime ranks, per-zone active/cooldown flags, and any reward state) remain. To clear
them for all characters:

```sql
DELETE FROM char_vars WHERE varname LIKE '[elite]%';
```

(Run against your server's DB while it is stopped, or reload char vars afterward. The
bracketed prefix is literal — all of this mod's char vars start with `[elite]`.) Then restart
the server so the removed `init.txt` entries take effect.

## 6. Recommended hardening (not yet shipped)

Known-good ideas from review, left for a future version so nothing untested ships:

- **Gear escrow + refund sweep.** Persist the consumed item in a per-character var at trade
  time and refund it from an `xi.player.onGameIn` hook if the reward was never claimed. This
  closes the crash/disconnect/chest-expiry data-loss window (README → Limitations).
- **Load-time portability self-check.** At module load, verify augment ids 176–180 map to
  their expected mods in the live augment table and auto-disable the resist band (with a log
  warning) if they do not — so a server with a different `augments.sql` degrades safely
  instead of showing wrong resists. Extend to any non-resist augment id you depend on.
- **Multiplayer guards.** Parchment lock while an NM is up, reward bound to the trader, and a
  firm per-day cap, before using the gil-return path on a populated server.

## 7. Quick file/field index

| Thing | Where |
|---|---|
| Zone → tier / NM / family / item-cap | `elite_training_data.lua` → `E.zone` |
| Family → clone source `{zone, group}` | `E.template` |
| Augment pool (ids, mods, labels, bands) | `E.pool` + `E.negativePool` |
| Which pools each mode uses | `E.NORMAL_POOLS`, `E.RANDOM_POOLS` |
| Magnitude per tier | `E.scale`, `E.normalCap` |
| Rules (timers, counts, ratios, consume-on-redeem) | `E.rules` |
| Trade caps | `E.gilCapFor`, `E.sealCapFor` |
| Reward chest model | `E.chestModelId` |
| Trade/spawn/reward engine | `elite_training.lua` |
| Per-zone NPC script (generated) | `scripts/zones/<Zone>/npcs/Field_Parchment.lua` |
| Installer | `deploy_elite.py` (`--check`, `--undo`) |
| Determinism test | `elite_training.selftest.py` |
| **Full augment reference** (every augment, per-chapter scaling, stat/display math) | `docs/augment-reference.md` / `.html` |
