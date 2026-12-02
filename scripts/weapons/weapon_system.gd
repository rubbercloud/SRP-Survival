## Drives the player's automatic weapons (design pillar #1: passive combat).
##
## For the MVP this implements the NEAREST fire pattern (the Sysadmin's Script).
## Other patterns (ORBIT, TARGET, BOUNCE, AREA) are stubbed with a TODO so
## contributors have a clear place to add them — see GDD §7 weapon list.
extends Node2D

const ProjectileScene := preload("res://scenes/player/projectile.tscn")

var weapon: WeaponData

## Modifiers accumulated from upgrades. Run cards add to these; the final stat
## is computed in the getters below so all bonuses stack predictably.
var damage_mult: float = 1.0      ## Multiplicative (run %).
var damage_flat: float = 0.0      ## Additive (run flat).
var base_damage_mult: float = 1.0 ## Permanent base-damage bonus (Layer B).
var fire_rate_mult: float = 1.0
var range_mult: float = 1.0
var bonus_count: int = 0

var _cooldown: float = 0.0

func equip(w: WeaponData) -> void:
	if w == null:
		push_warning("[WeaponSystem] equip(null): no weapon data found. "
			+ "Check the character's starting_weapon_id matches a weapon .tres id.")
		return
	weapon = w
	_cooldown = 0.0
	print("[WeaponSystem] Equipped '%s' (dmg %.1f, rate %.1f, range %.0f)"
		% [w.id, w.damage, w.fire_rate, w.range])

func current_damage() -> float:
	return (weapon.damage + damage_flat) * damage_mult * base_damage_mult

func current_fire_rate() -> float:
	return weapon.fire_rate * fire_rate_mult

func current_range() -> float:
	return weapon.range * range_mult

func current_count() -> int:
	return weapon.count + bonus_count

func _physics_process(delta: float) -> void:
	if weapon == null:
		return
	_cooldown -= delta
	if _cooldown <= 0.0:
		_fire()
		_cooldown = 1.0 / max(0.01, current_fire_rate())

func _fire() -> void:
	match weapon.fire_pattern:
		WeaponData.FirePattern.NEAREST:
			_fire_nearest()
		_:
			# TODO(contributors): implement ORBIT / TARGET / BOUNCE / AREA.
			_fire_nearest()

func _fire_nearest() -> void:
	var targets := _nearest_enemies(current_count())
	if targets.is_empty():
		return
	for i in current_count():
		var target: Node2D = targets[i % targets.size()]
		var dir := (target.global_position - global_position).normalized()
		_spawn_projectile(dir)

func _spawn_projectile(direction: Vector2) -> void:
	var p := ProjectileScene.instantiate()
	p.setup(direction, weapon.projectile_speed, current_damage(), current_range())
	# Add to the run scene first, THEN place it: global_position only works
	# reliably once the node is inside the tree.
	get_tree().current_scene.add_child(p)
	p.global_position = global_position

func _nearest_enemies(n: int) -> Array:
	var enemies := get_tree().get_nodes_in_group("enemies")
	enemies = enemies.filter(func(e): return is_instance_valid(e))
	enemies.sort_custom(func(a, b):
		return global_position.distance_squared_to(a.global_position) \
			< global_position.distance_squared_to(b.global_position))
	var r := current_range()
	if r > 0.0:
		enemies = enemies.filter(func(e):
			return global_position.distance_to(e.global_position) <= r)
	return enemies.slice(0, n)
