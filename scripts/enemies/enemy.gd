## A single enemy. Its stats AND its behavior come from EnemyData, so a brand
## new enemy that reuses a behavior is purely a data file (GDD §6, §11).
##
## The behaviors live here as small, self-contained branches. Adding a NEW
## behavior = add an enum value in EnemyData + a branch in _apply_behavior().
class_name Enemy
extends CharacterBody2D

signal died(enemy: Enemy)

const XpPickupScene := preload("res://scenes/enemies/xp_pickup.tscn")
const EnemyProjectileScene := preload("res://scenes/enemies/enemy_projectile.tscn")

## Hard cap so the GROW behavior (Memory Leak) can't grow to infinity.
const MAX_GROWTH := 3.0
## Safety cap so DUPLICATE (Ticket) can't exponentially fill the screen.
const MAX_ENEMIES := 150

var data: EnemyData
var health: float
var current_speed: float
var _age: float = 0.0
var _growth: float = 1.0
## Difficulty multiplier applied at spawn time by the wave director: scales
## health, contact damage and projectile damage so late-run enemies stay scary.
var _stat_scale: float = 1.0
var _attack_timer: float = 0.0
var _player: Node2D
var _touching_player: bool = false

@onready var _sprite: Node2D = $Visual

var combat := CombatState.new()
var _contact_remaining := 0.0

func setup(enemy_data: EnemyData, player: Node2D, stat_scale: float = 1.0) -> void:
	data = enemy_data
	_player = player
	_stat_scale = stat_scale
	health = enemy_data.max_health * stat_scale
	combat.element = enemy_data.element
	current_speed = enemy_data.move_speed
	_attack_timer = enemy_data.attack_cooldown  # ranged: don't fire on spawn

func _physics_process(delta: float) -> void:
	if health <= 0 or not is_instance_valid(_player):
		return
	_age += delta
	# Default movement: chase the player. Behaviors may override velocity below.
	var to_player := _player.global_position - global_position
	velocity = to_player.normalized() * current_speed
	_apply_behavior(delta, to_player)
	move_and_slide()
	combat.advance(delta)
	_contact_remaining = maxf(0, _contact_remaining - delta)
	if _touching_player and _contact_remaining <= 0 and data.contact_damage > 0:
		_contact_remaining = data.contact_interval
		DamageSystem.resolve(_capture_attack(data.contact_damage * _growth * _stat_scale), _player)

func _capture_attack(damage: float) -> AttackSnapshot:
	var attack := AttackSnapshot.capture(self, combat, combat.element, damage)
	DamageSystem.attacked.emit(attack)
	return attack

## Dispatches to the behavior selected in data. Each branch is intentionally
## small; complex bosses get their own scene that extends this.
func _apply_behavior(delta: float, to_player: Vector2) -> void:
	match data.behavior:
		EnemyData.Behavior.CHASE:
			pass  # Plain pursuit; movement handled in _physics_process.
		EnemyData.Behavior.DUPLICATE:
			if _age >= data.duplicate_after:
				_age = 0.0  # reset so it duplicates periodically, not every frame
				_try_duplicate()
		EnemyData.Behavior.GROW:
			# Grow with age toward a hard cap (not compounding every frame).
			_growth = clampf(1.0 + data.growth_per_second * _age, 1.0, MAX_GROWTH)
			_sprite.scale = Vector2(_growth, _growth)
		EnemyData.Behavior.HUNT:
			current_speed = min(data.hunt_max_speed,
				current_speed + data.hunt_acceleration * delta)
		EnemyData.Behavior.BOSS:
			_boss_phase(delta)
		EnemyData.Behavior.RANGED:
			_ranged_behavior(delta, to_player)

## RANGED: hold at firing distance, kite away if the player closes in, and
## shoot on a cooldown. Glass cannon — pair this with low health in the data.
func _ranged_behavior(delta: float, to_player: Vector2) -> void:
	var dist := to_player.length()
	var dir := to_player.normalized()
	if dist < data.attack_range * 0.6:
		velocity = -dir * current_speed   # too close: back away
	elif dist <= data.attack_range:
		velocity = Vector2.ZERO           # in range: hold position and shoot
	# else: keep the default chase velocity to close the gap
	_attack_timer -= delta
	if dist <= data.attack_range and _attack_timer <= 0.0:
		_fire_at_player(dir)
		_attack_timer = data.attack_cooldown

func _fire_at_player(dir: Vector2) -> void:
	var p := EnemyProjectileScene.instantiate()
	p.setup(dir, data.projectile_speed, _capture_attack(data.projectile_damage * _stat_scale),
		data.attack_range * 1.4)
	get_tree().current_scene.add_child(p)
	p.global_position = global_position

func _boss_phase(_delta: float) -> void:
	# TODO(contributors): Ransomware phases (lock part of the screen, etc.).
	# MVP keeps it as a high-health chaser so the loop is complete.
	pass

func apply_health_damage(amount: float) -> void:
	if health <= 0:
		return
	health = maxf(0, health - amount)
	if health <= 0.0:
		_die()

func _die() -> void:
	for i in maxi(1, data.xp_value):
		_drop_xp()
	if data.currency_value > 0:
		MetaProgress.add_currency(data.currency_value)
	RunState.register_kill()
	died.emit(self)
	queue_free()

func _drop_xp() -> void:
	var pickup := XpPickupScene.instantiate()
	pickup.global_position = global_position + Vector2(
		randf_range(-12, 12), randf_range(-12, 12))
	pickup.value = 1
	get_tree().current_scene.add_child.call_deferred(pickup)

func _try_duplicate() -> void:
	if get_tree().get_nodes_in_group("enemies").size() >= MAX_ENEMIES:
		return
	var scene := load("res://scenes/enemies/enemy.tscn") as PackedScene
	var copy := scene.instantiate()
	copy.position = CombatArena.contain(global_position + Vector2(
		randf_range(-24, 24), randf_range(-24, 24)), 16)
	get_tree().current_scene.add_child(copy)
	copy.setup(data, _player, _stat_scale)

## Player contact tracking (connected from the HitBox in the scene).
func _on_hit_box_body_entered(body: Node) -> void:
	if body is Player:
		_touching_player = true

func _on_hit_box_body_exited(body: Node) -> void:
	if body is Player:
		_touching_player = false
