## The player avatar. Movement is the ONLY player input (design pillar #1).
## Everything else — weapons, passives — happens automatically.
class_name Player
extends CharacterBody2D

signal health_changed(current: float, maximum: float)
signal died
signal healed(amount: float)

const CH001_IDLE := preload("res://assets/characters/ch001/ch001_sprite.png")
const CH001_MOVE := preload("res://assets/characters/ch001/ch001_move.png")
const CH001_VISIBLE_HEIGHT := 48.0
# Per-frame nontransparent vertical bounds in the approved sprite sheet.
const CH001_MOVE_BOUNDS := [Vector2(4, 252), Vector2(4, 244), Vector2(5, 252), Vector2(6, 246)]

@export var pickup_radius: float = 48.0

var data: CharacterData
var combat := CombatState.new()
var max_health: float:
	get: return combat.stats.value(CombatStats.Stat.MAX_HP)
var health := 20.0
var _regen_elapsed := 0.0
@onready var collision_radius: float = $CollisionShape2D.shape.radius

## Provided by the input layer (virtual joystick on mobile, WASD on desktop).
## A normalized direction vector; zero means "stand still".
var input_direction: Vector2 = Vector2.ZERO
var read_movement_input: Callable

@onready var weapon_system: Node = $WeaponSystem
@onready var magnet: Area2D = $Magnet

func setup(character: CharacterData) -> void:
	data = character
	$Visual.visible = character.id != &"sysadmin"
	queue_redraw()
	combat.element = character.element
	combat.hit_immunity_duration = 0.5
	combat.stats.set_source(&"character", {
		CombatStats.Stat.MAX_HP: character.max_health - 20.0,
		CombatStats.Stat.MOVE: (character.move_speed / 200.0 - 1.0) * 100.0,
	})
	# Apply permanent (Layer B) stat bonuses before the run starts.

	combat.skills.install(self, character.skills)
	health = max_health
	health_changed.emit(health, max_health)
	if magnet != null:
		_set_magnet_radius(pickup_radius)
	if weapon_system != null and weapon_system.has_method("equip"):
		weapon_system.equip(ContentRegistry.get_weapon(character.starting_weapon_id))

func _physics_process(delta: float) -> void:
	if read_movement_input.is_valid():
		input_direction = read_movement_input.call()
	velocity = Vector2.ZERO if combat.status.disabled() else input_direction.limit_length(1.0) * combat.stats.move_speed()
	move_and_slide()
	position = CombatArena.contain(position, collision_radius)
	combat.advance(delta, self)
	advance_regen(delta)
	queue_redraw()

func advance_regen(delta: float) -> void:
	var interval := combat.stats.regen_interval()
	if interval == INF or health >= max_health or health <= 0:
		_regen_elapsed = 0
		return
	_regen_elapsed += delta
	while _regen_elapsed >= interval and health < max_health:
		_regen_elapsed -= interval
		heal(1)

func apply_health_damage(amount: float) -> void:
	if health <= 0.0:
		return
	health = max(0.0, health - amount)
	health_changed.emit(health, max_health)
	if health <= 0.0:
		combat.status.entries.clear()
		died.emit()

func heal(amount: float) -> void:
	var previous := health
	health = min(max_health, health + amount)
	health_changed.emit(health, max_health)
	if health > previous:
		healed.emit(health - previous)

func add_max_health(amount: float, heal_too: bool = true) -> void:
	var previous := max_health
	combat.stats.add_modifier(&"run_card", CombatStats.Stat.MAX_HP, amount)
	if heal_too:
		health += maxf(0, max_health - previous)
	health = minf(health, max_health)
	health_changed.emit(health, max_health)

func _set_magnet_radius(r: float) -> void:
	pickup_radius = r
	var shape := magnet.get_node_or_null("CollisionShape2D")
	if shape != null and shape.shape is CircleShape2D:
		shape.shape.radius = r

func _draw() -> void:
	if data != null and data.id == &"sysadmin":
		if velocity.length_squared() > 0:
			var frame := int(RunState.elapsed * 8) % 4
			draw_texture_rect_region(CH001_MOVE, _sprite_rect(CH001_MOVE_BOUNDS[frame]), Rect2(frame * 256, 0, 256, 256))
		else:
			draw_texture_rect(CH001_IDLE, _sprite_rect(Vector2(5, 252)), false)
	Art05.draw_status(self, combat.status.entries, -58)

func _sprite_rect(bounds: Vector2) -> Rect2:
	var scale_factor := CH001_VISIBLE_HEIGHT / (bounds.y - bounds.x)
	var side := 256.0 * scale_factor
	return Rect2(-side * 0.5, 24.0 - bounds.y * scale_factor, side, side)
