class_name SkillRuntime
extends RefCounted

const T = CombatSkill.Trigger
var entries: Array[Dictionary] = []
var _dispatching := false

func install(actor: Node, skills: Array[CombatSkill], source: StringName = &"base") -> void:
	for skill in skills:
		var index := entries.size()
		entries.append({"source": source, "stat_source": StringName("skill_%s_%d" % [source, index]), "skill": skill, "cooldown": 0.0, "clock": maxf(0.1, skill.interval)})
		if skill.trigger == T.PASSIVE:
			_attempt(actor, actor, entries[index])

func advance(actor: Node, delta: float) -> void:
	for entry in entries:
		entry.cooldown = maxf(0, entry.cooldown - delta)
		var skill: CombatSkill = entry.skill
		if skill.trigger == T.PERIODIC:
			entry.clock -= delta
			if entry.clock <= 0:
				entry.clock += maxf(0.1, skill.interval)
				_attempt(actor, actor, entry)
		elif skill.trigger == T.HEALTH:
			_attempt(actor, actor, entry)

func dispatch(actor: Node, trigger: int, other: Node = null, origin: AttackSnapshot = null) -> void:
	if _dispatching or actor.health <= 0:
		return
	_dispatching = true
	for entry in entries:
		if entry.skill.trigger == trigger:
			_attempt(actor, other, entry, origin)
	_dispatching = false

func _attempt(actor: Node, other: Node, entry: Dictionary, origin: AttackSnapshot = null) -> void:
	var skill: CombatSkill = entry.skill
	var target := actor if skill.target == CombatSkill.Target.SELF else other
	if not is_instance_valid(target) or target.health <= 0 or entry.cooldown > 0:
		return
	if actor.health > actor.max_health * skill.hp_fraction or CombatRng.rng.randf() * 100 >= skill.chance:
		return
	entry.cooldown = maxf(0, skill.cooldown)
	if skill.trigger == T.PASSIVE:
		actor.combat.stats.set_source(entry.stat_source, skill.stat_modifiers)
	_execute(actor, target, skill, origin)

func _execute(actor: Node, target: Node, skill: CombatSkill, origin: AttackSnapshot) -> void:
	if skill.status_kind < 0:
		return
	var tick: AttackSnapshot
	if skill.status_kind in [StatusEffects.Kind.BURN, StatusEffects.Kind.POISON]:
		tick = AttackSnapshot.capture(actor, actor.combat, skill.periodic_element, skill.periodic_damage)
		if origin != null and skill.trigger in [T.ATTACK, T.HIT, T.CRITICAL, T.KILL]:
			tick.weapon_id = origin.weapon_id
			tick.player_credit = origin.player_credit
			tick.credit_run_id = origin.credit_run_id
		tick.procs_allowed = false
	target.combat.status.apply(skill.status_kind, skill.strength, skill.duration, tick)

func remove_source(actor: Node, source: StringName) -> void:
	for entry in entries.duplicate():
		if entry.source == source:
			actor.combat.stats.set_source(entry.stat_source, {})
			entries.erase(entry)
