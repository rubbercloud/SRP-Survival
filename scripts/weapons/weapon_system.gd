extends Node2D

const ProjectileScene := preload("res://scenes/player/projectile.tscn")
const S = CombatStats.Stat
const W = WeaponData.AttackType
const COLORS := [Color.ORANGE, Color.AQUA, Color.GOLD, Color.VIOLET,
	Color.SKY_BLUE, Color.RED, Color.GREEN_YELLOW, Color.PINK]
const TRAIT_STATS := [[S.ATTACK_SPEED], [S.MELEE], [S.CRIT], [S.RANGED],
	[S.ELEMENT], [S.ENGINEERING], [S.ARMOR, S.MAX_HP], [S.REGEN, S.LIFESTEAL], [S.LUCK], [S.HARVEST]]
const TRAIT_VALUES := [
	[[5,8,12,16,20]], [[1,2,3,4,5]], [[3,5,8,11,15]], [[1,2,3,4,5]],
	[[1,2,3,4,5]], [[1,2,3,5,7]], [[1,2,3,4,5],[2,3,4,6,8]],
	[[1,2,3,4,5],[1,2,3,4,5]], [[5,10,15,20,25]], [[3,6,9,12,15]],
]

class Slot:
	var data: WeaponData
	var cooldown := 0.0
	var paid := 0
	var interval := 0.0
	var offset := Vector2.ZERO
	var from := Vector2.ZERO
	var arrangement_time := 0.0
	var hits := {}
	var entities: Array[Dictionary] = []

var slots: Array[Slot] = []
var weapon: WeaponData:
	get: return slots[0].data if not slots.is_empty() else null
var _cooldown: float:
	get: return slots[0].cooldown if not slots.is_empty() else 0.0
var damage_flat := 0.0
var range_mult := 1.0
var bonus_count := 0
var combat_time := 0.0
var flashes: Array[Dictionary] = []

func equip(data: WeaponData) -> void:
	if slots.is_empty():
		add_weapon(data)
	else:
		replace_weapon(0, data)

func add_weapon(data: WeaponData) -> bool:
	if slots.size() >= 6 or data == null:
		return false
	var slot := Slot.new()
	slot.data = data
	slots.append(slot)
	_update_traits()
	return true

func replace_weapon(index: int, data: WeaponData) -> bool:
	if data == null or index < 0 or index >= slots.size():
		return false
	var slot := Slot.new()
	slot.data = data
	slot.offset = slots[index].offset
	_clear_entities(slots[index])
	slots[index] = slot
	_update_traits()
	return true

func remove_weapon(index: int) -> bool:
	if index < 0 or index >= slots.size():
		return false
	_clear_entities(slots[index])
	slots.remove_at(index)
	_update_traits()
	return true

func _clear_entities(slot: Slot) -> void:
	for entity in slot.entities:
		_remove_entity(entity)
	slot.entities.clear()

func _remove_entity(entity: Dictionary) -> void:
	if is_instance_valid(entity.summon):
		entity.summon.queue_free()

func _update_traits() -> void:
	for i in slots.size():
		var slot := slots[i]
		var goal := Vector2.UP.rotated(TAU * i / slots.size()) * 48
		slot.offset = goal
		slot.from = goal
		slot.arrangement_time = 0.2
	queue_redraw()
	var counts := {}
	for slot in slots:
		var unique := {}
		for trait_id in slot.data.traits:
			unique[trait_id] = true
		for trait_id: int in unique:
			counts[trait_id] = counts.get(trait_id, 0) + 1
	var modifiers := {}
	for trait_id: int in counts:
		var count: int = counts[trait_id]
		if count < 2 or trait_id < 1 or trait_id > TRAIT_STATS.size():
			continue
		var stats: Array = TRAIT_STATS[trait_id - 1]
		for i in stats.size():
			var stat: int = stats[i]
			modifiers[stat] = modifiers.get(stat, 0) + TRAIT_VALUES[trait_id - 1][i][count - 2]
	var owner_node := get_parent()
	owner_node.combat.stats.set_source(&"weapon_sets", modifiers)
	owner_node.health = minf(owner_node.health, owner_node.max_health)
	owner_node.health_changed.emit(owner_node.health, owner_node.max_health)

func _range(data: WeaponData) -> float:
	return get_parent().combat.stats.attack_range(data.range * range_mult, data.range_coefficient, data.minimum_range)

func _physics_process(delta: float) -> void:
	if get_tree().current_scene.has_method("_resolve_outcome") and not RunState.battle_active:
		return
	combat_time += delta
	var actor := get_parent()
	if actor.health <= 0:
		for slot in slots:
			_clear_entities(slot)
		return
	for flash in flashes.duplicate():
		flash.left -= delta
		if flash.left <= 0:
			flashes.erase(flash)
	for i in slots.size():
		var slot := slots[i]
		var goal := Vector2.UP.rotated(TAU * i / slots.size()) * 48
		slot.arrangement_time = minf(0.2, slot.arrangement_time + delta)
		slot.offset = slot.from.lerp(goal, slot.arrangement_time / 0.2)
		_update_entities(slot, delta)
		var interval: float = actor.combat.stats.attack_interval(1.0 / maxf(0.01, slot.data.fire_rate), slot.data.minimum_interval)
		if slot.interval > 0 and interval != slot.interval:
			slot.cooldown *= interval / slot.interval
		slot.interval = interval
		slot.cooldown = maxf(0, slot.cooldown - delta)
		if slot.cooldown <= 0 and not actor.combat.status.disabled() and _fire(slot):
			slot.cooldown = interval
	queue_redraw()

func _nearest(origin: Vector2, radius: float, excluded: Dictionary = {}) -> Node2D:
	var best: Node2D
	var distance := INF
	for target in CombatGrid.nearby(origin, radius):
		var candidate := origin.distance_squared_to(target.global_position)
		if not excluded.has(target.get_instance_id()) and candidate < distance:
			best = target
			distance = candidate
	return best

func _snapshot(data: WeaponData) -> AttackSnapshot:
	var actor := get_parent()
	var damage := data.damage + damage_flat
	if data.attack_type in [W.TRAP, W.SUMMON]:
		damage += data.engineering_coefficient * actor.combat.stats.value(S.ENGINEERING)
	return AttackSnapshot.capture(actor, actor.combat, data.element, damage, data.attack_coefficients, data,
		data.attack_type not in [W.TRAP, W.SUMMON] or data.use_common_stats_for_engineering)

func _fire(slot: Slot) -> bool:
	var data := slot.data
	var reach := _range(data)
	if data.attack_type == W.MELEE and data.range == 400.0:
		reach = get_parent().combat.stats.attack_range(100, 0.5, data.minimum_range)
	var target := _nearest(global_position, reach)
	if target == null:
		return false
	var aim := target.global_position
	var attack := _snapshot(data)
	DamageSystem.attacked.emit(attack)
	flashes.append({"kind": data.attack_type, "position": aim, "left": 0.16})
	match data.attack_type:
		W.MELEE:
			var forward := global_position.direction_to(aim)
			for candidate in CombatGrid.nearby(global_position, reach):
				var heading := global_position.direction_to(candidate.global_position)
				if heading.is_zero_approx() or absf(forward.angle_to(heading)) <= deg_to_rad(data.cone_angle * 0.5):
					DamageSystem.resolve(attack, candidate)
		W.PROJECTILE:
			for i in maxi(1, data.count + bonus_count):
				var projectile := CombatPool.acquire("projectile", ProjectileScene) as Projectile
				projectile.pooled = true
				projectile.setup(global_position.direction_to(aim), data.projectile_speed, attack, reach)
				projectile.configure(data, target)
				CombatArena.attach(get_tree(), projectile)
				projectile.global_position = global_position
		W.AREA:
			_damage_area(attack, aim, data.radius if data.radius > 0 else 100)
		W.CHAIN:
			var visited := {}
			for i in data.chain_jumps + 1:
				if target == null:
					break
				aim = target.global_position
				visited[target.get_instance_id()] = true
				DamageSystem.resolve(attack, target)
				target = _nearest(aim, reach, visited)
		W.EXPLOSION:
			DamageSystem.resolve(attack, target)
			_damage_area(attack, aim, data.radius if data.radius > 0 else 80)
		W.ORBIT, W.TRAP, W.SUMMON:
			var limit := 1 if data.attack_type == W.ORBIT else maxi(1, data.entity_limit)
			if slot.entities.size() >= limit:
				_remove_entity(slot.entities.pop_front())
			var lifetime := data.lifetime
			if lifetime <= 0:
				lifetime = 15.0 if data.attack_type == W.TRAP else (20.0 if data.attack_type == W.SUMMON else slot.interval)
			var summon: WeaponSummon
			if data.attack_type == W.SUMMON:
				summon = WeaponSummon.new()
				summon.setup(data.element, data.summon_hp)
				add_child(summon)
				summon.global_position = global_position
			slot.entities.append({"summon": summon, "position": aim if data.attack_type == W.TRAP else global_position,
				"left": lifetime, "timer": 0.0, "attack": attack, "angle": 0.0})
	return true

func _damage_area(attack: AttackSnapshot, point: Vector2, radius: float) -> void:
	for target in CombatGrid.nearby(point, radius):
		DamageSystem.resolve(attack, target)

func _update_entities(slot: Slot, delta: float) -> void:
	var data := slot.data
	for entity in slot.entities.duplicate():
		entity.left -= delta
		if entity.left <= 0 or (data.attack_type == W.SUMMON and not is_instance_valid(entity.summon)):
			_remove_entity(entity)
			slot.entities.erase(entity)
			continue
		if data.attack_type == W.ORBIT:
			entity.angle += TAU * delta
			var orbit_radius := data.radius if data.radius > 0 else 80.0
			entity.position = global_position + Vector2.UP.rotated(entity.angle) * orbit_radius
			for target in CombatGrid.nearby(global_position, orbit_radius):
				var id := target.get_instance_id()
				if combat_time >= slot.hits.get(id, 0):
					slot.hits[id] = combat_time + data.rehit_interval
					DamageSystem.resolve(entity.attack, target)
			continue
		var target := _nearest(entity.position, _range(data))
		if data.attack_type == W.SUMMON and target != null:
			entity.position = entity.position.move_toward(target.global_position, data.summon_speed * delta)
			entity.summon.global_position = entity.position
		entity.timer -= delta
		if target != null and entity.timer <= 0:
			var attack := _snapshot(data)
			DamageSystem.attacked.emit(attack)
			DamageSystem.resolve(attack, target)
			entity.timer = slot.interval

func _draw() -> void:
	for slot in slots:
		var color: Color = COLORS[slot.data.attack_type]
		var size: float = 20 * slot.data.character_scale if slot.data.appearance == WeaponData.Appearance.CHARACTER else 10.0
		if slot.data.tier > 1 and MetaProgress.settings.get("aura", true):
			draw_circle(slot.offset, size + slot.data.tier * 2, color, false, 1)
		var sprite := slot.data.display_combat_sprite()
		if sprite:
			var half_extent := Vector2.ONE * size
			if slot.data.id == &"wp001" and slot.data.combat_sprite == null:
				# CH001 idle and WP001 occupy 247px and 240px of their respective canvases.
				half_extent = Vector2.ONE * Player.CH001_VISIBLE_HEIGHT * slot.data.character_scale * 128.0 / 240.0
			draw_texture_rect(sprite, Rect2(slot.offset - half_extent, half_extent * 2), false)
		elif slot.data.icon:
			draw_texture_rect(slot.data.icon, Rect2(slot.offset - Vector2.ONE * size, Vector2.ONE * size * 2), false)
		elif slot.data.appearance in [WeaponData.Appearance.WEAPON, WeaponData.Appearance.OBJECT]:
			draw_rect(Rect2(slot.offset - Vector2.ONE * size, Vector2.ONE * size * 2), color, slot.data.appearance == WeaponData.Appearance.OBJECT, 2)
		else:
			draw_circle(slot.offset, size, color, slot.data.appearance == WeaponData.Appearance.CHARACTER, 2)
		for entity in slot.entities:
			draw_circle(to_local(entity.position), 8, color, false, 2)
	for flash in flashes:
		draw_arc(to_local(flash.position), 18 + flash.kind * 3, 0, TAU, 24, COLORS[flash.kind], 2)

func clear_wave() -> void:
	for slot in slots:
		_clear_entities(slot)
		slot.hits.clear()
		slot.cooldown = 0
	flashes.clear()
	queue_redraw()
	for node in get_tree().get_nodes_in_group("combat_projectiles"):
		if node is Projectile:
			node._retire()
		else:
			node.queue_free()
