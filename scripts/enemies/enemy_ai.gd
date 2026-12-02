class_name EnemyAI
extends RefCounted

const K = EnemyAction.Kind
enum State { MOVE, TELEGRAPH, ACTION, RECOVERY }
var state := State.MOVE
var clock := 0.0
var elapsed := 0.0
var phase := -1
var events := {}
var actions: Array[EnemyAction] = []
var cooldowns := {}
var current: EnemyAction
var aim := Vector2.ZERO
var origin := Vector2.ZERO
var decision_clock := 0.0

func set_actions(next: Array[EnemyAction]) -> void:
	actions.clear()
	for action in next:
		if action.kind == K.COMPOSITE:
			for child in action.children:
				if child is EnemyAction and child.kind != K.COMPOSITE:
					actions.append(child)
		else:
			actions.append(action)
	cooldowns.clear()

func advance(enemy: Enemy, player: Node2D, delta: float) -> void:
	elapsed += delta
	_update_phase(enemy)
	for action in cooldowns:
		cooldowns[action] = maxf(0, cooldowns[action] - delta)
	clock -= delta
	decision_clock -= delta
	match state:
		State.TELEGRAPH:
			enemy.velocity = Vector2.ZERO
			if current.track_target:
				aim = player.global_position
			if clock <= 0:
				origin = enemy.global_position
				if current.kind in [K.CHARGE, K.LEAP]:
					state = State.ACTION
					clock = maxf(0.01, current.travel_time)
				else:
					_execute(enemy, player)
					_recover()
		State.ACTION:
			var progress := 1.0 - clampf(clock / maxf(0.01, current.travel_time), 0, 1)
			enemy.velocity = Vector2.ZERO
			enemy.global_position = CombatArena.contain(origin.lerp(aim, progress), enemy.body_radius)
			if clock <= 0:
				_execute(enemy, player)
				_recover()
		State.RECOVERY:
			enemy.velocity = Vector2.ZERO
			if clock <= 0:
				state = State.MOVE
		State.MOVE:
			if decision_clock > 0:
				return
			decision_clock = 0.1
			for action in actions:
				if action.kind != K.CHASE and cooldowns.get(action, 0) <= 0 and enemy.health <= enemy.max_health * action.hp_fraction and enemy.global_position.distance_to(player.global_position) <= action.reach:
					current = action
					aim = player.global_position
					clock = action.telegraph
					state = State.TELEGRAPH
					break

func _recover() -> void:
	cooldowns[current] = current.cooldown
	clock = current.recovery
	state = State.RECOVERY

func _update_phase(enemy: Enemy) -> void:
	var next := phase + 1
	if next >= enemy.data.phases.size():
		return
	var definition: BossPhase = enemy.data.phases[next]
	if enemy.health > enemy.max_health * definition.hp_fraction or elapsed < definition.elapsed:
		return
	if definition.required_event != &"" and not events.has(definition.required_event):
		return
	phase = next
	state = State.MOVE
	current = null
	if CombatElements.is_valid(definition.element):
		enemy.combat.element = definition.element
	enemy.combat.resistance = definition.resistance.duplicate()
	enemy.combat.immunities = definition.immunities.duplicate()
	set_actions(definition.actions)

func _execute(enemy: Enemy, player: Node2D) -> void:
	match current.kind:
		K.RANGED:
			enemy._fire_at_player(enemy.global_position.direction_to(aim))
		K.CHARGE, K.LEAP, K.AREA:
			if player.global_position.distance_to(aim) <= current.radius:
				var damage := current.amount if current.amount > 0 else enemy.data.contact_damage
				DamageSystem.resolve(enemy._capture_attack(damage * enemy.damage_scale), player)
		K.SUPPORT:
			for ally in CombatGrid.nearby(enemy.global_position, current.radius):
				ally.heal(current.amount)
		K.SUMMON, K.SPLIT:
			enemy.spawn_offspring(current.spawn_id, current.kind == K.SPLIT)
		K.DEFEND:
			enemy.combat.status.apply(StatusEffects.Kind.SHIELD, current.amount)
