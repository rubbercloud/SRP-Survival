class_name AttackSnapshot
extends RefCounted

var source: WeakRef
var source_state: WeakRef
var player_credit := false
var credit_run_id: String
var weapon_id: StringName
var element: CombatElements.Element
var base_damage: float
var element_multiplier: float
var crit_chance: float
var crit_multiplier: float
var lifesteal_chance: float
var weakness_multiplier := 1.0
var procs_allowed := true

static func capture(
		actor: Node, state: CombatState, attack_element: CombatElements.Element,
		damage: float, coefficients := Vector3.ZERO, weapon: WeaponData = null, use_shared_stats := true
) -> AttackSnapshot:
	var attack := AttackSnapshot.new()
	var stats := state.stats
	attack.source = weakref(actor)
	attack.player_credit = actor.is_in_group("player")
	attack.credit_run_id = RunState.attribution_id
	attack.source_state = weakref(state)
	attack.element = attack_element
	attack.weakness_multiplier = 1.0 - state.status.strongest(StatusEffects.Kind.WEAK) / 100.0
	var scaled := damage + coefficients.dot(Vector3(
		stats.value(CombatStats.Stat.MELEE), stats.value(CombatStats.Stat.RANGED),
		stats.value(CombatStats.Stat.ELEMENT)))
	if not use_shared_stats:
		scaled = damage
	attack.base_damage = maxf(1, scaled * (1 + (stats.value(CombatStats.Stat.DAMAGE) / 100.0 if use_shared_stats else 0.0)))
	var matching_weapon := weapon != null and weapon.element == state.element
	attack.element_multiplier = 1.0 + (0.2 if matching_weapon else 0.0)
	attack.element_multiplier += float(state.element_bonus.get(attack_element, 0.0)) / 100.0
	attack.crit_chance = clampf((stats.value(CombatStats.Stat.CRIT) if use_shared_stats else 0.0) + (weapon.crit_chance if weapon else 0.0), 0, 100)
	attack.crit_multiplier = weapon.crit_multiplier if weapon else 2.0
	attack.lifesteal_chance = stats.value(CombatStats.Stat.LIFESTEAL) if use_shared_stats else 0.0
	if weapon:
		attack.weapon_id = weapon.id
	return attack

func for_periodic_damage() -> AttackSnapshot:
	var tick := AttackSnapshot.new()
	tick.source = source
	tick.source_state = source_state
	tick.weapon_id = weapon_id
	tick.player_credit = player_credit
	tick.credit_run_id = credit_run_id
	tick.element = element
	tick.base_damage = base_damage
	tick.element_multiplier = element_multiplier
	tick.weakness_multiplier = weakness_multiplier
	tick.crit_multiplier = 1
	tick.procs_allowed = procs_allowed
	return tick

func source_actor() -> Node:
	var actor = source.get_ref()
	if is_instance_valid(actor) and actor.combat == source_state.get_ref():
		return actor
	return null
