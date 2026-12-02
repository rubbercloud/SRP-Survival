# Contributing to P1: Priority One

Thanks for helping out! This is a community game and we want adding content to be
*easy*. Most contributions are **data files** — no engine code required.

By contributing, you agree your code is released under the [MIT License](LICENSE).
Asset contributions must come with a clear, compatible license (see
[assets/CREDITS.md](assets/CREDITS.md)).

---

## The golden rule

> **Litmus test:** can I add a new data-only enemy/character/weapon/upgrade
> *without editing any existing file*? For data-only content, the answer must
> stay **yes**.

If your change forces edits to core scripts to add a *value* (not a new
mechanic), that's a bug in the architecture — open an issue.

---

## Add a new enemy (data-only, ~2 minutes)

Reuse an existing behavior (`CHASE`, `DUPLICATE`, `GROW`, `HUNT`, `BOSS`):

1. Copy an existing file in `data/enemies/`, e.g. `popup.tres`.
2. Change `id`, `display_name`, stats and `behavior`.
3. Save. `ContentRegistry` discovers it automatically; `spawn_weight` controls
   how often it appears.

Example — **Merge Conflict** (splits over time) reuses `DUPLICATE`:
just set `behavior = 1` and tune `duplicate_after`.

> The `behavior`/`fire_pattern`/`effect` fields are integers in `.tres` files
> (enum index). See the enum order in the matching `scripts/data/*.gd`.

## Add a new run card / permanent upgrade (data-only)

1. Copy a file in `data/upgrades/`.
2. Set `layer` (`0` = run card, `1` = permanent) and `effect`.
3. For run cards, give it a punchy `display_name` + `description`.
4. For permanent upgrades, set `cost` and `max_level`.

If your effect is a *new kind* of modifier, add one branch to
`scripts/systems/upgrade_service.gd` (and an `Effect` enum value).

## Add a new character

1. Copy `data/characters/sysadmin.tres`.
2. Set stats + `starting_weapon_id` (must match a weapon in `data/weapons/`).
3. Set `unlocked_by_default = false` if it should be a shop unlock.

**Junior Dev** and **Help Desk** from the GDD roadmap are great template PRs.

## Add a new mechanic (needs code)

- **New enemy behavior:** add a value to `EnemyData.Behavior` and a branch in
  `enemy.gd::_apply_behavior()`. Keep branches small and self-contained.
- **New weapon pattern:** add to `WeaponData.FirePattern` and implement it in
  `weapon_system.gd::_fire()`.

---

## Code style

- GDScript, typed where reasonable (`var x: float = 0.0`).
- Comments explain *why*, not *what*. Match the surrounding style.
- Keep the design pillars in mind (see [docs/GDD.md](docs/GDD.md) §2) — especially
  **everything is passive** and **content is data, not code**.

## Pull requests

- One focused change per PR.
- Mention which design pillar / GDD section your change supports.
- New content: include a screenshot or short clip if it's visual.

Welcome aboard, Player 1. 🟢
