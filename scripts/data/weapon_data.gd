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
