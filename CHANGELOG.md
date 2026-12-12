# Changelog

All notable changes to **Fields of Valor - Elite Training** are recorded here.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project aims to follow [Semantic Versioning](https://semver.org/spec/v2.0.0.html).
Dates are ISO (YYYY-MM-DD).

## [Unreleased]

### Known issues
- **Weapon-damage augments can roll on grips (and similar) where they do nothing.** The weapon-DMG
  category is allowed on any weapon-slot item, but a grip has no base damage, so a "DMG+8" roll on one
  is inert. Intended behavior is to keep DMG augments but default them off for these cases. Deferred --
  will address later.
- **Junk / non-equipment items don't display augments.** Items whose flags lack the equipment bit
  `0x20` (e.g. Rusty Greatsword, flags `2052`) accept the augment data but the client renders nothing,
  so the item looks un-augmented. Real gear (flags `2084`) is unaffected. A future guard may reject such
  items at the trade.
- **Random Playstyle mode is not yet selectable in-game.** The cursed-augment roll is gated to the
  randomized game mode; wiring up that mode's in-game selection is still in development. (Cursed
  augments can be exercised for testing via the `E.FORCE_CURSED` toggle in `elite_training_data.lua`.)

## [1.0.4] - 2026-12-12

### Added
- **Magic Accuracy and Magic Attack Bonus are now possible augments.** Both join the sub-stat category
  (alongside Accuracy+, Attack+, Evasion+) and scale with zone tier the same way. They reuse this build's
  existing, server-wired augment ids -- Magic Accuracy = augment id 35 (mod 30), Magic Atk. Bonus =
  augment id 133 (mod 28, player/non-pet variant) -- so no core `augments.sql` change was needed, and
  the effect behaves identically to the physical sub-stats already shipping. Fills a gap for hybrid /
  melee-mage builds (both stats existed on retail Fields of Valor and Abyssea augmented gear).

## [1.0.3] - 2026-12-12

Fixes cursed (negative) augments, which were turning a drawback into a large **buff**.

### Fixed
- **Cursed augments gave a huge positive bonus instead of a penalty (e.g. "VIT-2" became VIT+31).**
  The cursed pool took a stat's **plus** augment id (STR+ = 512, DEX+ = 513, VIT+ = 514) and tried to
  subtract by storing a **negative** potency. The augment potency field is a **5-bit unsigned** integer,
  so a negative value wraps around (`-2` -> `30`, shown as `+31`) -- and because the id was the *plus*
  variant, the server applied a big positive bonus. Reported in-game as "VIT -4294967294" readouts that
  resolved to VIT+31.
  **Fix:** use the dedicated **stat-DOWN augment ids** (STR- = 519, DEX- = 520, VIT- = 521; DMG- = 46)
  with a **positive magnitude**. Each down id's `augments.sql` row carries `value = -1`, so the server
  applies the mod as a real penalty, and the client renders it as "VIT -2". This mirrors the pattern the
  `defensive` (damage-taken %) augments already used successfully. Also removed the raw-negative shortcut
  in `packAug` that produced the wrap; the existing `power < 0` clamp remains as a backstop so any stray
  negative pins to magnitude 1 rather than wrapping. Verified in-game: a bronze cap rolled a real
  **VIT -2**.

### Added
- **`E.FORCE_CURSED` testing toggle** (`elite_training_data.lua`, default `false`). When `true`, every
  roll is forced cursed and the normal mode gate is bypassed, so cursed augments can be verified without
  waiting on the natural 8% chance or needing the randomized mode. Leave it `false` for normal play.

## [1.0.2] - 2026-12-12

Reliability release. Fixes the headline bug where a **second (and later) Elite Training redeem in the
same zone silently failed** -- the NM died, the traded gear was consumed, and no reward casket appeared.
Two independent defects both contributed; both are fixed. Verified in-game with repeated back-to-back
pops delivering augmented gear every time.

### Fixed
- **Repeat redeem lost the reward (defect 1 of 2 -- leaked casket timer).** The reward casket reuses the
  zone's native `Treasure_Casket` entities. On spawn it queued a ~300s "expire if unopened" timer that,
  when it fired, wiped the casket (`[elite]aug -> 0` + `resetLocalVars`). On claim/despawn the code reset
  the casket's vars but **never cleared its timer queue** (the native `removeChest` does). Because the NM
  always dies at the same parchment spot, the next pop reused the **same casket entity** -- and the
  previous pop's still-queued 300s timer would fire mid-fight on the *new* reward and wipe its
  `[elite]aug`. With the flag cleared, the claim fell through to the stock casket handler, which hands
  back the plain traded item -- so the examine echo showed augments but the delivered gear was bare (and
  on a later variant, no brown casket at all). **Fix:** call `clearTimerQueue()` when a casket slot is
  reused *and* on claim (matching the native pattern), plus stamp each spawn with an incrementing
  `[elite]gen` and guard the expiry timer on it, so a stale timer from a prior generation no-ops instead
  of wiping a live reward.
- **Repeat redeem lost the reward (defect 2 of 2 -- unreliable death hook).** The NM's reward handler was
  attached via the `onMobDeath` **field** of `insertDynamicEntity`. That field fires for the *first*
  dynamically-spawned NM in a zone but is **silently skipped on a reused entity slot** -- confirmed by
  trace: on the second pop the mob died and the native `spawn_casket` mixin's own `DEATH` listener fired,
  but our field callback never ran, so the reward path was never reached. **Fix:** attach the reward
  handler the way the mixin does -- `nm:addListener('DEATH', 'ELITE_REWARD_<n>', ...)` with a unique name
  per pop -- which fires reliably on every pop regardless of entity-slot reuse.

### Changed
- **Dropped the `resist` augment category** (ids 176-180) from both the Normal and Random pools as a
  precaution. Its augment-id <-> client-display mapping is unverified on this build: `notes.md` already
  documents that ids 181+ are scrambled against the real client DAT, and there is no in-game confirmation
  that even 176-180 render on augment-capable gear. The remaining categories are confirmed rendering
  in-game. Resist can be restored once a real-gear test confirms the ids display (the Windower
  `augments.lua` mirror disagrees with this client's DAT and must not be trusted for it).

## [1.0.1] - 2026-12-05

### Documentation
- Added a full **augment reference** (`docs/augment-reference.md` and `.html`): every
  augment category, its augment ids, and the value each tier rolls.

## [1.0.0] - 2026-12-05

Initial public release. End-to-end verified in-game on XI Forever Offline: trade gear ->
fight the Elite NM -> open the brown casket -> gear returns augmented with a chat echo.

### Added
- **Two-step Elite Training loop.** Accept an Elite regime at the normal Field Manual
  (a new option beside the stock Fields of Valor regimes), then redeem it at that zone's
  **Field Parchment** - turning the previously inert parchment NPC into the feature's hub.
- **Dynamically-spawned, tier-scaled Elite NMs** across all 30 Fields of Valor zones.
  Spawned at runtime (no SQL rows, no server restart) by cloning a same-family mob group.
- **Trade-to-spawn rewards.** Trade a single weapon or armor piece (optionally with gil
  and/or Beastmen's Seals) to the parchment; defeat the NM, open the brown Treasure Casket,
  and your traded piece is returned **augmented**, with the exact augments echoed to chat.
- **Six augment categories**, including a custom **Trait** category (Double / Triple /
  Quad Attack, Quick Magic). Two modes: **Normal** (small, positive-only augments) and
  **Random Playstyle** (the full pool, scaled Intro -> Chapter 7, with rare cursed/4th-augment rolls).
- **`deploy_elite.py` installer** - idempotent, with `--check` and `--undo`. Writes the
  `Field_Parchment.lua` handler into all 30 zones, registers them, and patches the parchment
  NPC render flags so the trade window will accept gil.
- **Offline self-test** (`elite_training.selftest.py`): 20,000+ assertions proving the
  engine and data load and roll correctly without a running server.
- **Era-faithful level-75 tuning.** Tabs (valor points) are the throttle - no time cooldown gate.

### Fixed
- **Augment display off-by-one.** The client renders packed augment power as value+1; stored
  power is now packed as `value-1` so the item shows exactly the rolled value, and the chat
  echo matches the item.
- **Resist augment mismatch.** Resist augments are limited to the five ids that agree across
  the client and the server's augment data (Sleep / Poison / Paralyze / Blind / Silence),
  eliminating "echo says X, item shows Y" mismatches - with zero edits to core server files.
- **Gil rejected by the parchment.** Added the standard interactive-NPC render fields
  (`entity_flags`, `name_prefix`) to each parchment so gil enters the trade window normally,
  with no menu workaround.
- **Beastmen's Seals never consumed.** Stacked items are not taken by a plain trade confirm;
  the full traded quantity is now confirmed before completing the trade (a partial count was
  a silent no-op).
- **Silent over-cap seal refund.** Over-cap seal trades are now rejected with a clear message
  instead of being silently partially refunded, so the deduction is always visible.
- **Traded gear duplication.** A data-driven NPC `onTrade` must not return a truthy value -
  doing so made the engine hand the traded items back, undoing the consume and duplicating gear.
- **Double casket on Elite kills.** The shared casket spawn path is now guarded by the Elite
  NM's local var, so an Elite kill no longer also drops a second random ambient casket.
- **Elite NM full HP.** Removed a leftover low-HP test hook so NMs ship at full health.
- **Reward delivery reliability.** Gil and seal rewards pay out directly on NM death; only gear
  uses the casket (which needs the augment preview). Failed or timed-out fights refund the
  traded gear, gil, and seals.

[Unreleased]: https://github.com/mrdanielzane/xifo-elite-training/compare/v1.0.4...HEAD
[1.0.4]: https://github.com/mrdanielzane/xifo-elite-training/releases/tag/v1.0.4
[1.0.3]: https://github.com/mrdanielzane/xifo-elite-training/releases/tag/v1.0.3
[1.0.2]: https://github.com/mrdanielzane/xifo-elite-training/releases/tag/v1.0.2
[1.0.1]: https://github.com/mrdanielzane/xifo-elite-training/releases/tag/v1.0.1
[1.0.0]: https://github.com/mrdanielzane/xifo-elite-training/releases/tag/v1.0.0
