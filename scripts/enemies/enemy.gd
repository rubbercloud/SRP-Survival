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

var ai := EnemyAI.new()
var body_radius := 12.0
var max_health: float
var offspring := false
var rewards := true
var lifetime := INF
var _spawned_count := 0
var _summons: Dictionary = {}
var _knockback := Vector2.ZERO
var _returning := false
var data: EnemyData
var health: float
var current_speed: float
var _age: float = 0.0
var _growth: float = 1.0
## Difficulty multiplier applied at spawn time by the wave director: scales
## health, contact damage and projectile damage so late-run enemies stay scary.
var _stat_scale: float = 1.0
var damage_scale := 1.0
var _attack_timer: float = 0.0
var _player: Node2D
var _touching_player: bool = false

@onready var _sprite: Node2D = $Visual

var combat := CombatState.new()
var _contact_remaining := 0.0

func setup(enemy_data: EnemyData, player: Node2D, stat_scale: float = 1.0) -> void:
	data = enemy_data.resolved()
	combat = CombatState.new()
	ai = EnemyAI.new()
	ai.set_actions(data.actions)
	ai.decision_clock = fmod(get_instance_id() * 0.013, 0.1)
	_age = 0
	_growth = 1
	_spawned_count = 0
	_summons.clear()
	_returning = false
	_touching_player = false
	_contact_remaining = 0
	_knockback = Vector2.ZERO
	_sprite.scale = Vector2.ONE
	var profile: Array = EnemyData.PROFILES[data.tier]
	body_radius = profile[7]
	combat.stats.set_source(&"tier", {CombatStats.Stat.ARMOR: profile[4]})
	combat.status.resistance = profile[6]
	combat.status.resistances = data.status_resistance
	combat.status.immunities = data.status_immunities
	combat.resistance = data.resistance.duplicate()
	combat.immunities = data.immunities.duplicate()
	for collider in [$CollisionShape2D, $HitBox/CollisionShape2D]:
		var shape := CircleShape2D.new()
		shape.radius = body_radius
		collider.shape = shape
	_player = player
	_stat_scale = stat_scale
	damage_scale = stat_scale
	max_health = data.max_health * stat_scale
	health = max_health
	combat.element = enemy_data.element
	combat.skills.install(self, enemy_data.skills)
	CombatGrid.track(self)
	current_speed = data.move_speed
	_attack_timer = enemy_data.attack_cooldown  # ranged: don't fire on spawn

func _physics_process(delta: float) -> void:
	if health <= 0 or not is_instance_valid(_player):
		return
	lifetime -= delta
	if lifetime <= 0:
		retire()
		return
	combat.advance(delta, self)
	if health <= 0 or combat.status.disabled():
		return
	_age += delta
	# Default movement: chase the player. Behaviors may override velocity below.
	var to_player := _player.global_position - global_position
	velocity = to_player.normalized() * current_speed
	if data.actions.is_empty() and data.phases.is_empty():
		_apply_behavior(delta, to_player)
	else:
		ai.advance(self, _player, delta)
	for other in CombatGrid.nearby(global_position, body_radius + 48):
		if other != self:
			var gap := global_position - other.global_position
			var desired: float = body_radius + other.body_radius
			if gap.length() < desired:
				velocity += gap.normalized() * (desired - gap.length()) * 3
	velocity *= maxf(0.2, 1 + combat.stats.value(CombatStats.Stat.MOVE) / 100)
	velocity += _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, 1000 * delta)
	move_and_slide()
	position = CombatArena.contain(position, body_radius)
	queue_redraw()
	CombatGrid.track(self)
	_contact_remaining = maxf(0, _contact_remaining - delta)
	if _touching_player and _contact_remaining <= 0 and data.contact_damage > 0:
		_contact_remaining = data.contact_interval
		DamageSystem.resolve(_capture_attack(data.contact_damage * _growth * damage_scale), _player)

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
			pass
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
	p.setup(dir, data.projectile_speed, _capture_attack(data.projectile_damage * damage_scale),
		data.attack_range * 1.4)
	get_tree().current_scene.add_child(p)
	p.global_position = global_position

func apply_health_damage(amount: float) -> void:
	if health <= 0:
		return
	health = maxf(0, health - amount)
	if health <= 0.0:
		_die()

func _die() -> void:
	CombatGrid.remove(self)
	combat.status.entries.clear()
	if rewards:
		if data.xp_value > 0:
			_drop_xp()
		if RunState.battle_active:
			var profile: Array = EnemyData.PROFILES[data.tier]
			var amount := data.currency_value if data.currency_value > 0 else CombatRng.rng.randi_range(profile[9], profile[10])
			_drop_pickup("currency", amount)
		RunState.register_kill(data)
	died.emit(self)
	retire()

func retire() -> void:
	if _returning:
		return
	_returning = true
	if ai != null and ai.phase >= 0:
		ai.events.clear()
	health = 0
	CombatGrid.remove(self)
	combat.status.entries.clear()
	if pooled:
		CombatPool.release.call_deferred("enemy", self)
	else:
		queue_free()

var pooled := false

func _drop_xp() -> void:
	_drop_pickup("xp", data.xp_value)

func _drop_pickup(kind: String, amount: int) -> void:
	var pickup := CombatPool.acquire(kind, XpPickupScene) as XpPickup
	pickup.kind = kind
	pickup.modulate = Color.GOLD if kind == "currency" else Color.WHITE
	pickup.queue_redraw()
	pickup.pooled = true
	pickup.global_position = global_position + Vector2(
		CombatRng.rng.randf_range(-12, 12), CombatRng.rng.randf_range(-12, 12))
	pickup.reset_for_spawn(amount)
	var scene := get_tree().current_scene
	if scene.has_method("attach_pickup"):
		scene.pending_pickups.append(pickup)
		scene.attach_pickup.call_deferred(pickup)
	else:
		scene.add_child.call_deferred(pickup)

func _try_duplicate() -> void:
	spawn_offspring(data.id, true)

func spawn_offspring(id: StringName, split: bool) -> void:
	if offspring:
		return
	var child_data := ContentRegistry.get_enemy(id)
	if child_data == null:
		return
	var scene := load("res://scenes/enemies/enemy.tscn") as PackedScene
	for summon in _summons.keys():
		if not CombatGrid.membership.has(summon) or summon.combat != _summons[summon].get_ref():
			_summons.erase(summon)
	if not split and _summons.size() >= 3:
		return
	var count := 2 if split else 1
	for i in count:
		if _spawned_count >= data.offspring_total_limit or CombatGrid.membership.size() >= 299:
			return
		var child := CombatPool.acquire("enemy", scene) as Enemy
		child.position = CombatArena.contain(global_position + Vector2(24, 0).rotated(CombatRng.rng.randf() * TAU), body_radius)
		child.pooled = true
		child.offspring = true
		child.rewards = data.offspring_rewards
		child.lifetime = INF if split else 12.0
		get_tree().current_scene.add_child(child)
		child.setup(child_data, _player, _stat_scale)
		child.damage_scale = damage_scale
		_spawned_count += 1
		if not split:
			_summons[child] = weakref(child.combat)

func note_phase_event(event_id: StringName) -> void:
	ai.events[event_id] = true

func knock_back(impulse: Vector2) -> void:
	_knockback += impulse * (1.0 - EnemyData.PROFILES[data.tier][5] / 100.0)

func _draw() -> void:
	if data != null and health > 0 and max_health > 0:
		var boss := data.tier >= EnemyData.Tier.MID_BOSS
		Art04.health_marker(self, health / max_health, Vector2(0, -body_radius - 17),
			72 if boss else 34, Color("#e6a94d") if boss else Color("#df5474"))
	if ai.state == EnemyAI.State.TELEGRAPH:
		draw_arc(to_local(ai.aim), ai.current.radius, 0, TAU, 32, Color.ORANGE_RED, 2)
	var index := 0
	for entry in combat.status.entries:
		draw_circle(Vector2(index * 7 - 14, -body_radius - 8), 3, Color.from_hsv(entry.kind / 10.0, 0.75, 1))
		index += 1

## Player contact tracking (connected from the HitBox in the scene).
func _on_hit_box_body_entered(body: Node) -> void:
	if body is Player:
		_touching_player = true

func _on_hit_box_body_exited(body: Node) -> void:
	if body is Player:
		_touching_player = false

func heal(amount: float) -> void:
	if health > 0:
		health = minf(max_health, health + amount)

func _exit_tree() -> void:
	CombatGrid.remove(self)
