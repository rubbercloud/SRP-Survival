## Defines an enemy entirely as data.
##
## To add an enemy that reuses an existing behavior: create a new .tres in
## res://data/enemies/ and tweak the numbers + behavior_id. Zero code.
## To add a NEW behavior: add a value to Behavior and implement it in the
## enemy scene's behavior component, then reference it here.
class_name EnemyData
extends Resource

## Movement / threat archetypes. Each maps to a reusable behavior component.
enum Behavior {
	CHASE,      ## Walks straight at the player (Pop-up, Legacy Code).
	DUPLICATE,  ## Chases; if alive too long, spawns a copy of itself (Ticket).
	GROW,       ## Chases; gets bigger/stronger the longer it lives (Memory Leak).
	HUNT,       ## Chases and accelerates over time (Deadline).
	BOSS,       ## Phase-based boss logic (Ransomware).
	RANGED,     ## Keeps its distance and shoots projectiles (Phishing). Glass cannon.
}

## --- Archetype guideline (for balancing, GDD §6) ---
## RANGED  -> has range + damage, so give it LOW health (glass cannon).
## Bruiser -> melee with high contact_damage, MEDIUM health (MOBA fighter).
## Tank    -> LOW contact_damage but HIGH health (lots of stamina).
## Filler  -> low everything, arrives in swarms.

@export var element: CombatElements.Element = CombatElements.Element.UNSET

@export var id: StringName = &""
@export var display_name: String = "Unnamed"

## Which reusable behavior drives this enemy. Data-only enemies just pick one.
@export var behavior: Behavior = Behavior.CHASE

@export var max_health: float = 10.0
@export var move_speed: float = 60.0

## Touch damage dealt to the player per contact hit.
@export var contact_damage: float = 5.0
@export var contact_interval := 0.5

## Experience dropped on death.
@export var xp_value: int = 1

## Currency (meta) contribution on death. Most fillers give 0.
@export var currency_value: int = 0

@export var sprite: Texture2D

## Relative spawn weight inside a wave. Higher = more common. Bosses use 0
## and are spawned explicitly by the wave director.
@export var spawn_weight: float = 1.0

## --- Behavior-specific tuning (ignored by behaviors that don't use them) ---

## DUPLICATE: seconds alive before it splits.
@export var duplicate_after: float = 4.0

## GROW: health/damage multiplier gained per second alive.
@export var growth_per_second: float = 0.15

## HUNT: extra speed gained per second, up to hunt_max_speed.
@export var hunt_acceleration: float = 12.0
@export var hunt_max_speed: float = 320.0

## RANGED: distance at which it stops to shoot. It kites if you get closer
## than ~60% of this.
@export var attack_range: float = 280.0
## RANGED: damage per projectile fired at the player.
@export var projectile_damage: float = 6.0
## RANGED: seconds between shots.
@export var attack_cooldown: float = 1.5
## RANGED: speed of the enemy's projectile in px/s.
@export var projectile_speed: float = 320.0
