## Defines a weapon entirely as data.
##
## Weapons fire automatically (design pillar #1: everything is passive).
## To add a weapon reusing a fire pattern: create a .tres in res://data/weapons/.
class_name WeaponData
extends Resource

## How the weapon delivers damage. Each maps to a reusable firing strategy.
enum FirePattern {
	NEAREST,  ## Fires a projectile at the nearest enemy (Script).
	ORBIT,    ## A body that orbits the player, damaging on contact (Firewall).
	TARGET,   ## Heavy hit on a single enemy (kill -9).
	BOUNCE,   ## Projectile that chains between enemies.
	AREA,     ## Persistent damage puddle on the ground (Coffee).
}

@export var element: CombatElements.Element = CombatElements.Element.UNSET

@export var id: StringName = &""
@export var display_name: String = "Unnamed"
@export var fire_pattern: FirePattern = FirePattern.NEAREST

## Base damage per hit.
@export var damage: float = 5.0
@export var attack_coefficients := Vector3(0, 1, 0)
@export var crit_chance := 0.0
@export var crit_multiplier := 2.0
@export var minimum_interval := 0.1
@export var minimum_range := 1.0
@export var range_coefficient := 1.0

## Shots per second (or tick rate for ORBIT/AREA).
@export var fire_rate: float = 1.5

## Base range in world units, subject to the per-weapon minimum.
@export var range: float = 400.0

## Projectile speed in px/s (unused by ORBIT/AREA).
@export var projectile_speed: float = 500.0

## Number of projectiles / orbiting bodies / chain jumps.
@export var count: int = 1

@export var icon: Texture2D

enum AttackType { MELEE, PROJECTILE, AREA, CHAIN, ORBIT, EXPLOSION, TRAP, SUMMON }
enum Appearance { WEAPON, CHARACTER, OBJECT, SPIRIT, EFFECT }

@export var attack_type := AttackType.PROJECTILE
@export var appearance := Appearance.WEAPON
@export_range(1, 4) var tier := 1
@export var traits: Array[int] = []
@export var next_tier_id: StringName
@export var evolution_ids: Array[StringName] = []
@export var radius := 0.0
@export var cone_angle := 90.0
@export var homing := 0.0
@export var penetration := 0
@export var penetration_multiplier := 1.0
@export var chain_jumps := 2
@export var rehit_interval := 0.5
@export var lifetime := 0.0
@export var entity_limit := 2
@export var engineering_coefficient := 0.0

@export var character_scale := 0.65
@export var summon_hp := 1.0
@export var summon_speed := 200.0
@export var use_common_stats_for_engineering := true
@export var evolved := false
@export var evolution_recipes: Array[Dictionary] = []
@export var unlock_goals: Dictionary = {}
@export var exclusive_character: StringName

const WP001_SPRITE := preload("res://assets/weapons/wp001/wp001_sprite.png")

@export var combat_sprite: Texture2D

func display_icon() -> Texture2D:
	if icon:
		return icon
	if id == &"wp001":
		return load("res://assets/weapons/wp001/wp001_icon.png")
	return null

func display_combat_sprite() -> Texture2D:
	if combat_sprite:
		return combat_sprite
	if id == &"wp001" and appearance == Appearance.CHARACTER:
		return WP001_SPRITE
	return null
