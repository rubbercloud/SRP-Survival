extends Node

signal attacked(attack: AttackSnapshot)
signal hit(attack: AttackSnapshot, target: Node)
signal critical_hit(attack: AttackSnapshot, target: Node)
signal health_damaged(attack: AttackSnapshot, target: Node, amount: float)
signal dodged(attack: AttackSnapshot, target: Node)
signal killed(attack: AttackSnapshot, target: Node)

static func armor_multiplier(armor: float) -> float:
	if armor >= 0:
		return 15.0 / (15.0 + armor)
	return 1.0 + absf(armor) / (15.0 + absf(armor))

func resolve(attack: AttackSnapshot, target: Node) -> float:
	if target.health <= 0:
		return 0
	var state: CombatState = target.combat
	# Suppress hit dispatch here until invulnerability's proc rule is decided.
	if state.hit_immunity_remaining > 0:
		return 0
	if randf() * 100 < state.stats.value(CombatStats.Stat.DODGE):
		dodged.emit(attack, target)
		return 0

	var immune: bool = state.immunities.get(attack.element, false)
	var critical := not immune and randf() * 100 < attack.crit_chance
	var loss := 0.0
	if not immune:
		var resistance := clampf(float(state.resistance.get(attack.element, 0)), -50, 75)
		var damage := attack.base_damage * (attack.crit_multiplier if critical else 1.0)
		damage *= attack.element_multiplier * CombatElements.multiplier(attack.element, state.element)
		damage *= (1 - resistance / 100.0) * armor_multiplier(state.stats.value(CombatStats.Stat.ARMOR))
		damage = maxf(1, damage)
		var absorbed := minf(state.shield, damage)
		state.shield -= absorbed
		loss = minf(target.health, damage - absorbed)
		if loss > 0:
			state.hit_immunity_remaining = state.hit_immunity_duration
			target.apply_health_damage(loss)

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
	var actor = attack.source.get_ref()
	if not is_instance_valid(actor) or actor.health <= 0 or not actor.has_method("heal"):
		return
	var state: CombatState = actor.combat
	if state.lifesteal_remaining <= 0 and actor.health < actor.max_health:
		if randf() * 100 < attack.lifesteal_chance:
			actor.heal(1)
			state.lifesteal_remaining = 0.1
