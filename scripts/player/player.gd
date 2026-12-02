## The player avatar. Movement is the ONLY player input (design pillar #1).
## Everything else — weapons, passives — happens automatically.
class_name Player
extends CharacterBody2D

signal health_changed(current: float, maximum: float)
signal died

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
	combat.element = character.element
	combat.hit_immunity_duration = 0.5
	combat.stats.set_source(&"character", {
		CombatStats.Stat.MAX_HP: character.max_health - 20.0,
		CombatStats.Stat.MOVE: (character.move_speed / 200.0 - 1.0) * 100.0,
	})
	# Apply permanent (Layer B) stat bonuses before the run starts.
	UpgradeService.apply_permanent_stats(self)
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
	health = min(max_health, health + amount)
	health_changed.emit(health, max_health)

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
	var shown := {}
	for entry in combat.status.entries:
		if not shown.has(entry.kind):
			draw_circle(Vector2(shown.size() * 7 - 14, -24), 3, Color.from_hsv(entry.kind / 10.0, 0.75, 1))
			shown[entry.kind] = true
