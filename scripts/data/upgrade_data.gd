## Defines an upgrade — both run cards (Layer A) and permanent shop upgrades
## (Layer B) — entirely as data.
##
## Keep the two layers separate (GDD §7): run cards are the thrill, permanent
## upgrades are the gentle carrot. The `layer` field is what splits them.
class_name UpgradeData
extends Resource

enum Layer {
	RUN,        ## Layer A: chosen on level-up, reset every run. Strong.
	PERMANENT,  ## Layer B: bought with currency between runs. Humble.
}

## What the upgrade actually changes. Effects are applied by UpgradeService so
## new stat modifiers don't require touching the player or weapon code.
enum Effect {
	NEW_WEAPON,        ## Grants a weapon (value_id = WeaponData id).
	WEAPON_DAMAGE,     ## +value to weapon damage (flat or %, see is_percent).
	WEAPON_FIRE_RATE,  ## +value to fire rate.
	WEAPON_COUNT,      ## +value projectiles/orbs.
	WEAPON_RANGE,      ## +value range.
	MOVE_SPEED,        ## +value player speed.
	MAX_HEALTH,        ## +value max health.
	MAGNET_RANGE,      ## +value XP pickup radius.
	REGEN,             ## +value health/second.
	UNLOCK_CHARACTER,  ## (Permanent) unlocks a character (value_id).
	UNLOCK_CARD,       ## (Permanent) adds a run card into the Layer A pool.
	CURRENCY_BONUS,    ## (Permanent) +value% currency earned per run.
	STARTING_XP,       ## (Permanent) start each run with value XP.
}

@export var id: StringName = &""
@export var display_name: String = "Unnamed"
@export_multiline var description: String = ""

@export var layer: Layer = Layer.RUN
@export var effect: Effect = Effect.WEAPON_DAMAGE

## Numeric magnitude of the effect. Interpreted per effect (see is_percent).
@export var value: float = 0.0

## When true, `value` is a percentage (e.g. 0.15 = +15%).
@export var is_percent: bool = false

## Target id for effects that reference other content (NEW_WEAPON,
## UNLOCK_CHARACTER, UNLOCK_CARD).
@export var value_id: StringName = &""

## GATING (run cards only): id of a PERMANENT upgrade that must be owned
## (tier >= 1) for this card to appear in the level-up draft. Empty = always
## available. This is how the shop unlocks gate the card pool: locked content
## (e.g. a new weapon) only shows up once you've bought its unlock.
## Base passives/weapon-stat cards leave this empty. See the upgrade gating rule.
@export var requires_unlock: StringName = &""

## Permanent upgrades: cost in currency. Run cards: ignored.
@export var cost: int = 0

## Permanent upgrades: how many times it can be bought. 0 = unlimited tiers.
@export var max_level: int = 1

@export var icon: Texture2D

func is_run_card() -> bool:
	return layer == Layer.RUN

func is_permanent() -> bool:
	return layer == Layer.PERMANENT
