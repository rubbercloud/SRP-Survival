# P1: Priority One

> A casual mobile *survivor* set in the everyday chaos of IT/support. Move with
> one finger while waves of tickets, pop-ups and bugs try to take you down; your
> tools attack on their own and you build a loadout until the screen is glorious
> chaos.

**P1** = a *Priority 1* incident for anyone who lives in tickets, and *Player 1*
for the gamer.

- **Engine:** [Godot 4.3+](https://godotengine.org) (exports to Android without friction)
- **License:** [MIT](LICENSE) (code) — assets carry their own licenses, see [assets/CREDITS.md](assets/CREDITS.md)
- **Status:** MVP scaffold — a complete, playable vertical slice you can build on.

This project is **community-driven** and **moddable by design**: adding a
character, enemy, weapon or upgrade should be a matter of adding a *data file*,
not editing the engine.

---

## Run it

1. Install Godot 4.3 or newer (standard build, no C# needed).
2. Open `project.godot` in the Godot editor.
3. Press **F5** (or the Play button). The game boots into the main menu
   (`scenes/ui/main_menu.tscn`) → Play → pick a character → run.

**Controls:** drag anywhere on screen to steer (virtual joystick). On desktop
you can also use **WASD**. Everything else — aiming, firing, passives — is
automatic. There is no attack button (design pillar #1).

---

## What's in the MVP

- ✅ 1 playable character (**Sysadmin**) with architecture ready for many.
- ✅ 6 enemies including a boss (**Pop-up, Ticket, Memory Leak, Deadline, Legacy Code, Ransomware**).
- ✅ Both upgrade layers: run cards (Layer A) + permanent shop upgrades (Layer B).
- ✅ Full run loop (move → waves → level up → pick card → die) and meta loop (currency between runs).
- ✅ Mobile-first portrait controls.

See the full design in [docs/GDD.md](docs/GDD.md).

---

## Project layout

```
priority-one/
├── project.godot          # Godot project + autoloads + input + mobile config
├── data/                  # ← all game content lives here as .tres data files
│   ├── characters/        #   add a file = add a character
│   ├── enemies/           #   add a file = add an enemy
│   ├── weapons/
│   └── upgrades/
├── scripts/
│   ├── data/              # Resource definitions (CharacterData, EnemyData, ...)
│   ├── systems/           # autoloads: ContentRegistry, MetaProgress, RunState, ...
│   ├── player/  enemies/  weapons/  ui/  game/
├── scenes/                # player, enemies, ui, main game scene
└── assets/                # sprites, audio, fonts (+ CREDITS.md)
```

The three autoloads are the backbone:

- **ContentRegistry** — scans `data/` at startup and indexes every content file.
- **MetaProgress** — currency, permanent upgrades, unlocks (persisted to disk).
- **RunState** — the state of the current run (level, XP, timer, picked cards).

---

## Contributing

We want adding content to be *trivial*. The litmus test: *can I add a new
data-only enemy without editing any existing file?* The answer must be **yes**.

Read [CONTRIBUTING.md](CONTRIBUTING.md) and [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)
to get started. Good first contributions:

- A new enemy that reuses an existing behavior (e.g. **Merge Conflict** → DUPLICATE).
- A new run card (a stat tweak in `data/upgrades/`).
- A new character (e.g. **Junior Dev**, **Help Desk** — documented as templates).

All code contributions are MIT-licensed.

## Contact

Questions, ideas or want to collaborate? Open an issue, or reach out at
**contact@juanses.dev**.
