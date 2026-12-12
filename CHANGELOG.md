# Changelog

All notable changes to **Fields of Valor - Elite Training** are recorded here.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project aims to follow [Semantic Versioning](https://semver.org/spec/v2.0.0.html).
Dates are ISO (YYYY-MM-DD).

## [Unreleased]

Nothing yet. New fixes land here before the next tagged release.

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

[Unreleased]: https://github.com/mrdanielzane/xifo-elite-training/compare/v1.0.1...HEAD
[1.0.1]: https://github.com/mrdanielzane/xifo-elite-training/releases/tag/v1.0.1
[1.0.0]: https://github.com/mrdanielzane/xifo-elite-training/releases/tag/v1.0.0
