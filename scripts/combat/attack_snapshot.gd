class_name AttackSnapshot
extends RefCounted

var source: WeakRef
var weapon_id: StringName
var element: CombatElements.Element
var base_damage: float
var element_multiplier: float
var crit_chance: float
var crit_multiplier: float
var lifesteal_chance: float

static func capture(
		actor: Node, state: CombatState, attack_element: CombatElements.Element,
		damage: float, coefficients := Vector3.ZERO, weapon: WeaponData = null
) -> AttackSnapshot:
	var attack := AttackSnapshot.new()
	var stats := state.stats
	attack.source = weakref(actor)
	attack.element = attack_element
	var scaled := damage + coefficients.dot(Vector3(
		stats.value(CombatStats.Stat.MELEE), stats.value(CombatStats.Stat.RANGED),
		stats.value(CombatStats.Stat.ELEMENT)))
	attack.base_damage = maxf(1, scaled * (1 + stats.value(CombatStats.Stat.DAMAGE) / 100.0))
	var matching_weapon := weapon != null and weapon.element == state.element
	attack.element_multiplier = 1.0 + (0.2 if matching_weapon else 0.0)
	attack.element_multiplier += float(state.element_bonus.get(attack_element, 0.0)) / 100.0
	attack.crit_chance = clampf(stats.value(CombatStats.Stat.CRIT) + (weapon.crit_chance if weapon else 0.0), 0, 100)
	attack.crit_multiplier = weapon.crit_multiplier if weapon else 2.0
	attack.lifesteal_chance = stats.value(CombatStats.Stat.LIFESTEAL)
	if weapon:
		attack.weapon_id = weapon.id
	return attack
