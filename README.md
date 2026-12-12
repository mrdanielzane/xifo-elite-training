# Fields of Valor — Elite Training

A custom endgame augment-grind for **XI Forever Offline** (and any LandSandBoat / era-75
private server). It turns the inert **Field Parchment** NPC that already sits in every
Fields of Valor zone into a repeatable boss-fight that augments your own gear.

> **Status: in active development.** The core loop (trade gear → fight the Elite NM → claim the
> brown casket → gear returns augmented with a chat echo), repeatable redeems, and cursed augments
> are all verified working in-game on XI Forever Offline — but this mod is **still being developed**
> and may have rough edges.
>
> **⚠️ USE AT YOUR OWN RISK — you can lose the item you trade.** The gear you hand to the Field
> Parchment is consumed the moment the fight begins. If you die, the server restarts mid-fight, your
> bags are full when the reward is handed back, or you hit a bug, **that item can be lost and not
> returned.** Do not trade anything you are not willing to lose.

---

## What it does (the player's view)

1. You read a **Field Manual** (the normal Fields of Valor book) and accept an **Elite
   Training** regime — a new option added alongside the stock regimes.
2. You walk to that zone's **Field Parchment** and **trade it a weapon or armor piece**,
   optionally with **gil** and/or **Beastmen's Seals**.
3. The parchment spawns a **tier-scaled Elite notorious monster**, claimed to you.
4. Kill it, then open the **brown casket** it leaves. Your traded gear is returned to you
   **augmented** — a set of stat bonuses scaled to the zone's tier — and the game echoes
   the exact augments you received into your chat log.

Higher-tier zones (Sky, sea, Limbus-era areas) give stronger augments. The system never
touches a player's gear except the single piece they chose to trade.

> **Note on balance:** the augment magnitudes are intentionally **tuned a bit above retail** so the
> reward feels worth the fight on a modern private server. All of it is data in
> `lua/elite_training_data.lua` (`E.scale`, `E.normalCap`, `E.rules`) — **other operators can retune it
> to their own taste**, up, down, or back to a retail-ish feel, without touching engine code. The exact
> per-chapter numbers, the full augment list, and the stat math are in
> **[`docs/augment-reference.md`](docs/augment-reference.md)** (there is an HTML copy beside it).

---

## Why we built it the way we did

**1. No SQL, no server restart to add a zone.**
Every Fields of Valor zone already contains a native `Field Parchment` NPC entity in its
`npcs.yaml` — but with no script file behind it, so it does nothing. Rather than inserting
new NPCs (which means new rows in the database and a restart), we **give the existing
entity a script**. The Elite NM is spawned at runtime by **cloning an existing mob group**
(`insertDynamicEntity`) — so no new mob rows, no new spawn points, no restart to add more
zones. Adding a zone is a line of data plus a re-run of the deploy script.

**2. Engine / data / tools are separated (ANT discipline).**
- `elite_training.lua` — the **engine**: the trade handler, the NM spawner, the casket
  reward logic, the augment packer. It contains no zone-specific numbers.
- `elite_training_data.lua` — the **data**: the zone→tier table, the NM family templates,
  the augment pool, and the rules. **You tune the system by editing this file only.**
- `deploy_elite.py` — the **installer**: idempotent, reversible, re-runnable.
- `elite_training.selftest.py` — the **proof**: a deterministic test of the roller and the
  data tables (≈20k checks) that runs offline with no server.

This is deliberate. The engine decides *how*; the data decides *what*. You can re-balance
every augment and every tier without reading a line of engine code.

**3. The augment roll is deterministic and tested, not hand-waved.**
The roller draws from typed pools (weapon damage, main stat, sub stat, resists, defensive,
trait%, flat trait) with tier-scaled magnitude. The selftest exercises it thousands of
times and asserts the scaling curve, the presence of negative (risk) augments, and that no
category can ever roll empty. A balance change that breaks an invariant fails the test
*before* it reaches the server.

**4. The reward is honest.**
Because we could not make the augments render inside the casket's "Take this item?" preview
window (see **Difficulties**), the system **echoes the full augment list into chat** at the
moment you claim it. You always know exactly what you got; you are never guessing.

---

## Install

See **`index.md`** for full, high-detail install instructions written for another AI or a
server operator. The short version:

```
1. Copy the four files from  lua/  into  server/modules/custom/lua/  on the server.
2. From the server root, run:  python modules/custom/lua/deploy_elite.py
3. Restart the server (first install only — re-running deploy later does not need a restart
   unless you changed the two .lua files).
```

**`notes.md`** holds the deeper reference: the config schema, the augment id↔client mapping,
the known deviations, and the re-run-after-update rule.

---

## Difficulties — the honest list

These are the real problems we hit, how we resolved them, and the one we could not.

### 1. Augment preview inside the casket menu — UNSOLVED (see PSA below)
We could not get the augments to display inside the casket's **"Take this item?"** preview
window. On retail, Fields of Valor Elite Training chests show the augmented item (with its
augments) *before* you accept it. Our brown casket hands over the correct augmented item,
but the preview menu shows the base item with no augment lines. We traced this to the
casket event: the generic treasure-casket event never sends the client the two-step
item-update packet that renders augments in a confirmation menu — it appears the retail FoV
Elite chest fired a **different, specific event (CSID)** that does the augment render, and
we have not identified it. We shipped with the chat echo instead, which is reliable. **If
you know the CSID, please help — see the PSA.**

### 2. Augment IDs did not match what the client displays (resists)
Our first resist augments showed the wrong status in-game: an item labeled "Resist Petrify"
rendered on the client as "Resist Virus." The server's `augments.sql` and the retail
**client** disagree about which augment id means which resist from id 181 onward (they are
swapped and scrambled, not a clean offset). We pulled the authoritative id→name table from
**Windower's `Resources/resources_data/augments.lua`** (extracted from the client DATs) and
confirmed only ids **176–180** (Sleep, Poison, Paralyze, Blind, Silence) are consistent
across client, server effect, and our label. We ship the resist band using **only those
five**, so display, effect, and echo always agree — with no change to any core server file.
The remaining resists are documented in `notes.md` for anyone who wants to patch
`augments.sql` and enable the full set.

### 3. The traded gear duplicated itself
Early on, trading a weapon gave you back **both** the original weapon and the augmented
copy. Cause: `player:confirmTrade()` only consumes items that were first confirmed with
`trade:confirmItem(...)`, and our gear path never confirmed the gear. A second, subtler
cause: an `onTrade` handler that **returns a truthy value** makes the engine treat the
whole trade as rejected and hand the items back — silently undoing the consume. Both are
fixed (confirm the gear; call the handler bare with no return).

### 4. The Field Parchment refused gil in its trade window
The native parchment was cloned from the Field Manual, which is a passive book prop and
lacks the render fields (`entity_flags: 27`, `name_prefix: 32`) that every gil-accepting
object-NPC carries. Without them the client greyed out the gil slot (gear and seals still
worked). The deploy script patches those two fields onto the parchment entity in each
zone's `npcs.yaml`, matching the stock values verbatim — without changing the NPC's model
or appearance.

### 5. The Elite NM is an animated weapon, not a "Doll"
The retail Ru'Aun Gardens NM **Eraser** belongs to the **Dolls** family (verified against
FFXIclopedia). Our data correctly tags it `Dolls` — but this server's database contains
**no Doll mob group anywhere**, so the spawner falls back to a same-category Arcana template
(a "Killing Weapon," i.e. an animated weapon). The fight works and is claimed correctly, but
it looks like a floating weapon rather than a doll, and the stock Killing Weapon is tankier
than the retail Eraser. Fixing this cosmetically would require adding a Doll mob group to
the database (SQL + restart), which breaks the no-SQL design goal, so we documented it
instead. Any family that has no group in your DB falls back the same way; see `notes.md`.

---

## Limitations & operator notes — read before multiplayer / public use

This was **designed and tested on a single-player, offline box.** It works well there. If
you run it for other people — especially on a multiplayer server — mind these:

- **No crash-safety escrow for the traded gear (the biggest one).** Your gear is consumed
  the moment you trade it (the NM spawns); the augmented item is only handed back when you
  **claim the reward chest**. Between those two moments the item lives only in the chest's
  in-memory data. So a **server crash, a disconnect, or letting the reward chest expire**
  (`E.rules.chestTimeout`, default 5 min) **loses the traded item with no refund** — there is
  no durable per-character escrow and no refund-on-login sweep. On a single-player box this is
  rare and GM-recoverable; for wider use, adding an escrow + an `onGameIn` refund sweep is the
  top hardening item.
- **Multiplayer is untested and unguarded.** The gil trade returns 2× (a farm if players can
  spam it), the parchment is **not locked** to one player while an NM is up, and the reward is
  held in entity localvars rather than cryptographically bound to the trader. A **per-player,
  per-parchment ~daily cooldown** exists (`E.rules.cooldownHours`), but the other guards do
  not. Treat as **"single-player tested; multiplayer at your own risk"** until those are added
  (per-player escrow, parchment lock, trader-bound reward, per-day cap).
- **Function overrides can collide with other modules.** This module overrides
  `xi.caskets.spawnCasket` (to stop an ambient casket dropping on the Elite NM) and wraps the
  treasure-casket `onEventFinish`. If another custom module overrides the same functions, one
  can silently win. Load order matters; chain to the original if you add your own override.
- **Augment-id portability.** The shipped augment ids (including the five resists 176–180)
  assume your `server/sql/augments.sql` maps those ids the retail-standard way. If your build
  differs, the examine text and the applied effect can disagree. **Verify 176–180 → their mods
  on your build** (or drop the resist band) before relying on it. See `notes.md`.
- **LSB build.** Built and verified against the **XI Forever Offline** era-75 build as of
  **December 2026** (a LandSandBoat derivative). Before installing elsewhere, confirm the FoV
  zone script paths, `xi.caskets.spawnCasket`, and the casket event hooks exist on your build —
  run `deploy_elite.py --check` first (it writes nothing and lists exactly what it would touch).

See `notes.md` for the uninstall steps (including clearing the character variables this adds).

## 📢 PSA — can anyone identify the FoV Elite-chest augment-preview CSID?

**We are looking for the event (CSID) that retail Fields of Valor "Elite Training" treasure
chests use to render an item's augments inside the "Take this item?" confirmation menu.**

What we know:
- A generic treasure-casket event hands the item over fine, but its confirmation menu shows
  the **base item with no augment lines**.
- Rendering augments in a confirmation menu appears to require a **two-step event**: the
  client sends an update request (`onEventUpdate` fires) and the server replies with the
  augmented item data, which the retail generic casket flow never does.
- We believe the retail FoV Elite chest fired a **specific event id** (per-zone in the zone
  DAT) that performs this two-step augment render, rather than the generic casket event.

If you have a **packet capture** of a retail FoV Elite chest, know the **CSID / event
number** it used, or have solved this on another LSB server, please reach out. With that one
number we can replace the chat echo with the proper in-menu augment preview. Thank you!

---

## License

**GPL-3.0** (see `LICENSE`). This mod patches and extends LandSandBoat server scripts, which
are licensed under the GNU General Public License v3.0, so this derivative work is released
under the same license. If you distribute a modified version, keep it GPL-3.0 and pass the
source along.

## Layout

```
xifo-elite-training/
├── README.md                     ← you are here (reasoning, choices, difficulties, PSA)
├── index.md                      ← install + how it works + how to use (for another AI)
├── notes.md                      ← config schema, augment mapping, caveats, uninstall
├── LICENSE                       ← GPL-3.0
├── docs/
│   ├── augment-reference.md       ← every augment, per-chapter scaling, the stat/display math
│   └── augment-reference.html     ← same, as a styled page
└── lua/
    ├── elite_training.lua         ← engine (trade → spawn → reward → augment pack)
    ├── elite_training_data.lua    ← data/config (zones, tiers, NM templates, augment pool, rules)
    ├── deploy_elite.py            ← installer (idempotent; --check / --undo)
    └── elite_training.selftest.py ← offline determinism test (~20k checks)
```
