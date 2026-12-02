# P1: Priority One — Game Design Document (MVP)

> Living document. It describes the MVP scope, not the dream game.
> If you're here to contribute, read this first: it defines what the game is and what does (and does **not**) ship in the first version.

---

## 1. Vision

**P1: Priority One** is a casual mobile *survivor* set in the everyday chaos of IT/support. You move with one finger while waves of tickets, pop-ups, and bugs try to take you down; your tools attack on their own and you build up a loadout until the screen is glorious chaos.

The name is a double meaning: **P1** = a *Priority 1* incident for anyone who lives in tickets, and *Player 1* for the gamer.

It's **open source (MIT)** and designed to be **moddable**: adding characters, enemies, weapons, or upgrades should be a matter of adding data, not touching the game engine.

---

## 2. Design pillars

The rules that don't get broken. Every design decision is checked against these:

1. **Everything is passive.** The player's only action is to move and to pick an upgrade on level-up. Aiming, firing, and passives all happen on their own. Playable with one hand.
2. **Short mobile runs.** A run lasts 3 to 8 minutes. No half-hour sessions.
3. **Content is data, not code.** Characters, enemies, weapons, and upgrades are data files. Adding new content must not require editing core logic.
4. **Interesting decisions are the game.** Positioning (where you move) and card choices are the whole game; they must feel juicy.

---

## 3. Platform and audience

- **Platform:** mobile (Android first; the engine exports cross-platform).
- **Engine:** Godot (open source, exports to Android without friction).
- **Audience:** casual, short sessions; with nods that reward players from the dev/IT world.

---

## 4. Game loops

### Run loop (lives and dies with the run)
You move → waves arrive → your weapons attack automatically → enemies drop experience → you level up → you pick 1 of 3 upgrade cards → repeat until you die.

The addictive curve: you start weak and end the same run broken (in the good way).

### Meta loop (persists between runs)
You die → you earn currency based on your performance → you spend it in the permanent upgrade shop → you start again a little stronger.

This is what makes you hit "one more run" even after dying.

---

## 5. Characters

All characters share the same movement, health, and leveling system. A character is defined only by **data**: health, speed, starting weapon, sprite, and (optional) a special ability.

### MVP — Player 1
| Character | Role | Health | Speed | Starting weapon |
|-----------|------|--------|-------|-----------------|
| **Sysadmin** | Balanced | Medium | Medium | Script (fires at nearest enemy) |

The Sysadmin is the neutral baseline the others are measured against, and the one that best fits the game's name (a P1 *is* their job).

### Roadmap (post-MVP, contribution examples)
| Character | Role | Idea |
|-----------|------|------|
| Junior Dev | Fragile with potential | Low health, but their weapon scales hard with upgrades. |
| Help Desk | Tank | High health, slow, area weapon. |

> These two are documented as a "this is how you add a character" example. Ideally one of them already ships in the repo, fully implemented, as a template for contributors.

---

## 6. Enemies

Each enemy contributes a distinct **behavior**, not just a skin. That's what keeps the waves from feeling repetitive.

### MVP
| Enemy | Archetype | Behavior |
|-------|------|----------|
| **Pop-up** | Filler | Slow, weak, arrives in swarms. |
| **Ticket** | Filler+ | If you're slow to kill it, it duplicates. Punishes slowness. |
| **Angry User** | Bruiser (melee) | Fast, high contact damage, medium health. A MOBA-fighter: hits hard, dies to focus. |
| **Phishing** | Ranged (glass cannon) | Keeps its distance and shoots; tiny health. Forces you to chase it down. |
| **Memory Leak** | Special | Grows and gets stronger the longer it lives. Rewards prioritizing it. |
| **Deadline** | Special | Chases you relentlessly and speeds up. Forces you to move. |
| **Legacy Code** | Tank | Slow, lots of health, low damage. A wall you route around. |
| **Ransomware** | Boss | Locks part of the screen; attacks in phases. |

**Archetype balance rule.** An enemy's threat budget is spread across range,
damage and health — it can't max all three:
- **Ranged** = range + damage → **low health** (glass cannon).
- **Bruiser** = melee + high damage → **medium health** (fighter).
- **Tank** = high health → **low damage** (stamina wall).
- **Filler** = low everything → arrives in numbers.

**Difficulty scaling.** Waves ramp with *both* elapsed time and player level, and
enemy health/damage scale with difficulty — so leveling fast doesn't let you
out-grow the run. Paired with a steeper XP curve (each level costs more), the
early game is punishing and survival is the achievement.

### Roadmap (documented as "this is how you add an enemy" examples)
- **Merge Conflict** — splits into two when hit.
- **DDoS** — spawns waves of smaller pop-ups (spawner).
- **The Outage** — final boss: the whole system collapsing (a real P1).

---

## 7. Upgrades — the two layers

Keeping these two layers separate is what creates depth. **Don't mix them.**

### Layer A — Run cards (chosen on level-up, reset every run)
These are **strong**: they change how you play that run. Three flavors:

- **New weapons:** an orbiting firewall that damages on contact; `kill -9` (heavy damage to one target); a script that bounces between enemies; coffee (an area damage puddle).
- **Weapon upgrades:** + damage, + fire rate, + projectiles, + range.
- **Run passives:** + speed, + max health, larger XP magnet, regeneration.

### Layer B — Permanent upgrades / shop (bought with currency between runs)
These are **humble**: small increments that improve *all* future runs. If they're too strong, they break the balance.

- +% base damage, +% starting health, start with some XP, more currency per run.
- Unlock a new card into the Layer A pool.
- **Unlock characters** (this is where Junior Dev and Help Desk come in).

> Balance rule: run cards are the thrill; permanent upgrades are the carrot. Keep the permanent ones gentle.

---

## 8. Controls

- **Movement:** virtual joystick (drag your thumb anywhere on screen) or move-toward-tap. To be decided in the prototype.
- **Everything else is automatic.** There is no attack button.

---

## 9. MVP scope

### In
- 1 playable character (Sysadmin), with the architecture ready for many.
- 6 enemies (including 1 boss).
- Both upgrade layers, with a small starting set of each.
- Complete run loop + meta loop (move, waves, level up, die, shop, restart).
- Mobile controls.

### NOT in (explicitly out of the MVP)
- Multiple polished, balanced characters.
- Elaborate bosses with multiple phases or complex unique mechanics.
- Story / narrative.
- Advanced audio and art (simple, **consistent** sprites > detailed but mismatched ones).
- Deep progression systems (talent trees, prestige, etc.).

> This list matters as much as the "in" list. It protects the project from growing without ever shipping.

---

## 10. Technology and license

- **Engine:** Godot.
- **Code license:** MIT.
- **Assets:** verify licensing separately from the code. To start, use free packs (e.g. Kenney.nl). Art and code can carry different licenses.
- **Architecture:** data-driven. Characters/enemies/weapons/upgrades are data resources that are auto-discovered, so adding content = adding a file, not editing the engine. (Technical details live in [ARCHITECTURE.md](ARCHITECTURE.md).)

---

## 11. How to contribute (summary)

The goal is to make adding content trivial:

- **New character/enemy with an existing mechanic:** create a new data file and tweak the numbers. Zero code.
- **New mechanic:** add a reusable behavior component and reference it from the data.

Architecture litmus test: *can I add a new enemy without editing any existing file?* For data-only enemies, the answer must be yes.

---

*MVP document. As the game grows, this GDD grows with it.*
