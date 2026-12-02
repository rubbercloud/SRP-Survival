extends Node

const E = CombatElements.Element
const SE = StatusEffects.Kind
const W = WeaponData.AttackType
const PLAYER = preload("res://scenes/player/player.tscn")
const ENEMY = preload("res://scenes/enemies/enemy.tscn")

var actor: Player
var target: Enemy
var failures := 0

func _ready() -> void:
	call_deferred("_run")

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("DEV 02: " + label)

func _run() -> void:
	actor = PLAYER.instantiate()
	add_child(actor)
	actor.setup(ContentRegistry.get_character(&"sysadmin"))
	actor.set_physics_process(false)
	actor.weapon_system.set_physics_process(false)
	actor.position = Vector2(360, 360)
	target = _enemy()
	_weapons()
	_statuses()
	_skills()
	_enemy_actions()
	_enemies()
	if failures == 0:
		print("DEV 02 PASS: six slots, eight attacks, traits, statuses, skills, enemy actions, boss, pool")
	get_tree().quit.call_deferred(1 if failures else 0)

func _enemy() -> Enemy:
	var node := ENEMY.instantiate() as Enemy
	node.position = Vector2(420, 360)
	add_child(node)
	var data: EnemyData = ContentRegistry.get_enemy(&"popup").duplicate()
	data.max_health = 1000
	node.setup(data, actor)
	node.set_physics_process(false)
	return node

func _weapons() -> void:
	var system = actor.weapon_system
	system.remove_weapon(0)
	var data: WeaponData = ContentRegistry.get_weapon(&"script").duplicate()
	data.traits = [1, 1, 7]
	for i in 6:
		check(system.add_weapon(data), "slot %d" % i)
	check(not system.add_weapon(data), "seventh slot rejected")
	check(actor.combat.stats.value(CombatStats.Stat.ATTACK_SPEED) == 20, "duplicate trait and rank six")
	system.slots[0].cooldown = 2.0
	check(system.slots[1].cooldown == 0.0, "independent cooldown")
	for i in 6:
		system.remove_weapon(0)
	check(actor.combat.stats.value(CombatStats.Stat.MAX_HP) == 20, "set HP removed")
	system.add_weapon(data)
	for kind in 8:
		data.attack_type = kind
		system.replace_weapon(0, data)
		var slot = system.slots[0]
		slot.interval = 1.0
		var before := target.health
		check(system._fire(slot), "attack starts %d" % kind)
		if kind == W.PROJECTILE:
			for node in get_children():
				if node is Projectile:
					node._on_body_entered(target)
		if kind in [W.ORBIT, W.TRAP, W.SUMMON]:
			system._update_entities(slot, 0.1)
		check(target.health < before, "attack damages %d" % kind)

func _statuses() -> void:
	var status := target.combat.status
	status.apply(SE.SHIELD, 5, 4)
	status.apply(SE.SHIELD, 7, 2)
	status.apply(SE.SHIELD, 9, 2)
	check(status.absorb(10) == 0, "shield fully absorbs")
	check(status.entries[0].strength == 5 and status.entries[1].strength == 6, "shortest then oldest shield")
	check(status.absorb(15) == 4, "shield overflow")
	actor.combat.status.apply(SE.WEAK)
	actor.combat.status.apply(SE.WEAK, 10, 5)
	var attack := AttackSnapshot.capture(actor, actor.combat, E.LIGHT, 10)
	actor.combat.status.entries.clear()
	status.apply(SE.VULNERABLE)
	check(is_equal_approx(DamageSystem.resolve(attack, target), 14.4), "snapshot weakness times current vulnerability")
	status.entries.clear()
	status.apply(SE.FREEZE)
	status.apply(SE.FREEZE)
	check(status.entries.size() == 1 and status.disabled(), "freeze refresh")
	status.advance(1, target)
	status.apply(SE.STUN)
	check(status.disabled(), "stun disables")
	status.advance(0.5, target)
	check(not status.disabled(), "stun expires")
	status.apply(SE.SLOW)
	status.apply(SE.HASTE)
	target.combat.advance(0.1, target)
	check(target.combat.stats.value(CombatStats.Stat.MOVE) == -10, "slow and haste")
	target.combat.advance(3, target)
	check(target.combat.stats.value(CombatStats.Stat.MOVE) == 0, "status cache expires")
	status.resistance = 50
	status.apply(SE.POISON, -1, -1, attack)
	check(status.entries[0].left == 2.5, "status resistance")
	status.entries.clear()
	status.resistance = 0
	for i in 6:
		status.apply(SE.POISON, -1, -1, attack)
	check(status.entries.size() == 5, "poison max five")
	status.apply(SE.BURN, -1, -1, attack)
	var before := target.health
	status.advance(0.5, target)
	check(target.health < before, "burn tick")
	status.entries.clear()
	status.apply(SE.REGEN, 2)
	status.apply(SE.REGEN, 2)
	before = target.health
	status.advance(1, target)
	check(target.health == before + 4, "regen stacks")
	status.entries.clear()

func _skills() -> void:
	var skill := CombatSkill.new()
	skill.trigger = CombatSkill.Trigger.HIT
	skill.target = CombatSkill.Target.EVENT_TARGET
	skill.status_kind = SE.BURN
	skill.periodic_damage = 1
	skill.cooldown = 1
	actor.combat.skills.install(actor, [skill])
	var attack := AttackSnapshot.capture(actor, actor.combat, E.LIGHT, 1)
	target.combat.hit_immunity_remaining = 0.5
	DamageSystem.resolve(attack, target)
	check(target.combat.status.entries.is_empty(), "invulnerability blocks hit procs")
	target.combat.hit_immunity_remaining = 0
	DamageSystem.resolve(attack, target)
	check(target.combat.status.entries.size() == 1, "hit applies skill")
	var buff: Dictionary = target.combat.status.entries[0]
	check(not buff.attack.procs_allowed, "periodic skill disables recursive procs")
	target.combat.status.entries.clear()
	DamageSystem.resolve(attack, target)
	check(target.combat.status.entries.is_empty(), "skill cooldown")

func _enemies() -> void:
	for tier in 5:
		var definition := EnemyData.new()
		definition.tier = tier
		definition.use_tier_profile = true
		check(definition.resolved().max_health == [10,30,100,500,2000][tier], "tier profile")
	var phase := BossPhase.new()
	phase.element = E.FIRE
	phase.hp_fraction = 0.5
	phase.required_event = &"test"
	target.data.phases = [phase]
	target.health = 400
	target.note_phase_event(&"test")
	target.ai.advance(target, actor, 0.1)
	check(target.ai.phase == 0 and target.combat.element == E.FIRE and target.health == 400, "boss phase keeps HP")
	check(CombatGrid.nearby(target.position, 2).has(target), "grid cell and precise range")
	var pooled := CombatPool.acquire("enemy", ENEMY) as Enemy
	add_child(pooled)
	CombatPool.release("enemy", pooled)
	check(CombatPool.acquire("enemy", ENEMY) == pooled, "pool returns same node")
	pooled.free()
	var kills := RunState.enemies_killed
	target.apply_health_damage(1000)
	target.apply_health_damage(1000)
	check(RunState.enemies_killed == kills + 1, "death processed once")
	check(not CombatGrid.nearby(target.position, 2).has(target), "dead target immediately removed")

func _enemy_actions() -> void:
	const K = EnemyAction.Kind
	var action_target := _enemy()
	actor.position = Vector2(360, 360)
	var original_position := action_target.position
	for kind in 10:
		var action := EnemyAction.new()
		action.kind = kind
		action.reach = 200
		action.amount = 5
		action.spawn_id = &"popup"
		var loadout: Array[EnemyAction] = [action]
		if kind == K.COMPOSITE:
			var child := EnemyAction.new()
			child.kind = K.DEFEND
			child.amount = 5
			action.children.append(child)
		action_target.ai = EnemyAI.new()
		action_target.ai.set_actions(loadout)
		action_target.position = original_position
		action_target.health = 990
		actor.health = 20
		actor.combat.hit_immunity_remaining = 0
		action_target.ai.advance(action_target, actor, 0.1)
		if kind == K.CHASE:
			check(action_target.ai.state == EnemyAI.State.MOVE, "chase has no attack")
			continue
		check(action_target.ai.state == EnemyAI.State.TELEGRAPH, "telegraph for AI %d" % kind)
		var before := CombatGrid.membership.size()
		action_target.ai.advance(action_target, actor, 0.6)
		if kind in [K.CHARGE, K.LEAP]:
			check(action_target.ai.state == EnemyAI.State.ACTION, "movement action")
			action_target.ai.advance(action_target, actor, 0.3)
		check(action_target.ai.state == EnemyAI.State.RECOVERY, "recovery for AI %d" % kind)
		match kind:
			K.CHARGE, K.LEAP, K.AREA:
				check(actor.health < 20, "telegraphed attack deals damage")
			K.SUPPORT:
				check(action_target.health == 995, "support heals")
			K.SUMMON:
				check(CombatGrid.membership.size() == before + 1, "summon spawns one")
			K.SPLIT:
				check(CombatGrid.membership.size() == before + 2, "split spawns two")
			K.DEFEND, K.COMPOSITE:
				check(action_target.combat.status.strongest(SE.SHIELD) == 5, "defense shield")
			K.RANGED:
				check(get_children().any(func(node): return node is EnemyProjectile), "ranged projectile")
		action_target.combat.status.entries.clear()
	action_target.queue_free()
