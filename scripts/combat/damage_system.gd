extends Node

signal attacked(attack: AttackSnapshot)
signal hit(attack: AttackSnapshot, target: Node)
signal critical_hit(attack: AttackSnapshot, target: Node)
signal health_damaged(attack: AttackSnapshot, target: Node, amount: float)
signal impact_presented(attack: AttackSnapshot, target: Node, amount: float, critical: bool, immune: bool)
signal dodged(attack: AttackSnapshot, target: Node)
signal killed(attack: AttackSnapshot, target: Node)

const T = CombatSkill.Trigger

func _ready() -> void:
	attacked.connect(func(attack):
		if RunState.battle_active and attack.source_actor() is Player and attack.weapon_id != &"":
			RunState.count("weapon_use:" + str(attack.weapon_id)))
	health_damaged.connect(func(attack, target, amount): _record_damage(attack, target, amount, "damage"))
	killed.connect(func(attack, target): _record_damage(attack, target, 1, "kills"))
	attacked.connect(func(a): _source_skill(a, T.ATTACK))
	hit.connect(func(a, target): _source_skill(a, T.HIT, target))
	critical_hit.connect(func(a, target): _source_skill(a, T.CRITICAL, target))
	killed.connect(func(a, target): _source_skill(a, T.KILL, target))
	health_damaged.connect(func(a, target, _amount): _target_skill(a, target, T.HURT))
	dodged.connect(func(a, target): _target_skill(a, target, T.DODGE))

func _source_skill(attack: AttackSnapshot, trigger: int, target: Node = null) -> void:
	var actor = attack.source_actor()
	if attack.procs_allowed and is_instance_valid(actor):
		actor.combat.skills.dispatch(actor, trigger, target, attack)

func _target_skill(attack: AttackSnapshot, target: Node, trigger: int) -> void:
	if attack.procs_allowed:
		target.combat.skills.dispatch(target, trigger, attack.source_actor(), attack)

static func armor_multiplier(armor: float) -> float:
	if armor >= 0:
		return 15.0 / (15.0 + armor)
	return 1.0 + absf(armor) / (15.0 + absf(armor))

func resolve(attack: AttackSnapshot, target: Node, impact_multiplier: float = 1.0) -> float:
	if target.health <= 0:
		return 0
	var state: CombatState = target.combat
	# Q07-EX03 suppresses every hit reaction during invulnerability.
	if state.hit_immunity_remaining > 0:
		return 0
	if CombatRng.rng.randf() * 100 < state.stats.value(CombatStats.Stat.DODGE):
		dodged.emit(attack, target)
		return 0

	var immune: bool = state.immunities.get(attack.element, false)
	var critical := not immune and CombatRng.rng.randf() * 100 < attack.crit_chance
	var loss := 0.0
	if not immune:
		var resistance := clampf(float(state.resistance.get(attack.element, 0)), -50, 75)
		var damage := impact_multiplier * attack.base_damage * (attack.crit_multiplier if critical else 1.0)
		damage *= attack.element_multiplier * CombatElements.multiplier(attack.element, state.element)
		damage *= (1 - resistance / 100.0) * armor_multiplier(state.stats.value(CombatStats.Stat.ARMOR))
		damage *= attack.weakness_multiplier * (1.0 + state.status.strongest(StatusEffects.Kind.VULNERABLE) / 100.0)
		damage = state.status.absorb(maxf(1, damage))
		loss = minf(target.health, damage)
		if loss > 0:
			state.hit_immunity_remaining = state.hit_immunity_duration
			target.apply_health_damage(loss)

	impact_presented.emit(attack, target, loss, critical, immune)
	hit.emit(attack, target)
	if critical:
		critical_hit.emit(attack, target)
	if loss > 0:
		var lethal: bool = target.health <= 0
		health_damaged.emit(attack, target, loss)
		_try_lifesteal(attack)
		if lethal:
			killed.emit(attack, target)
	return loss

func _try_lifesteal(attack: AttackSnapshot) -> void:
	var actor = attack.source_actor()
	if not is_instance_valid(actor) or actor.health <= 0 or not actor.has_method("heal"):
		return
	var state: CombatState = actor.combat
	if state.lifesteal_remaining <= 0 and actor.health < actor.max_health:
		if CombatRng.rng.randf() * 100 < attack.lifesteal_chance:
			actor.heal(1)
			state.lifesteal_remaining = 0.1

func _record_damage(attack: AttackSnapshot, target: Node, amount: float, metric: String) -> void:
	if not RunState.battle_active or not target is Enemy or not attack.player_credit or attack.credit_run_id != RunState.attribution_id:
		return
	RunState.count("%s:enemy:%s" % [metric, target.data.id], amount)
	RunState.count("%s:element:%d" % [metric, attack.element], amount)
	if attack.weapon_id != &"":
		RunState.count("%s:weapon:%s" % [metric, attack.weapon_id], amount)
