class_name CombatStats
extends RefCounted

signal recalculated

enum Stat {
	MAX_HP, REGEN, LIFESTEAL, DAMAGE, MELEE, RANGED, ELEMENT, ATTACK_SPEED,
	CRIT, RANGE, ARMOR, DODGE, MOVE, LUCK, HARVEST, ENGINEERING,
}

var _sources: Dictionary = {}
var _totals := PackedFloat64Array([20, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])

func set_source(source: StringName, modifiers: Dictionary) -> void:
	if _sources.get(source) == modifiers:
		return
	_sources[source] = modifiers.duplicate()
	_totals.fill(0)
	_totals[Stat.MAX_HP] = 20
	for values: Dictionary in _sources.values():
		for stat: int in values:
			_totals[stat] += float(values[stat])
	for stat in _totals.size():
		_totals[stat] = _effective(stat, _totals[stat])
	recalculated.emit()

func add_modifier(source: StringName, stat: Stat, amount: float) -> void:
	var modifiers: Dictionary = _sources.get(source, {}).duplicate()
	modifiers[stat] = float(modifiers.get(stat, 0.0)) + amount
	set_source(source, modifiers)

func value(stat: Stat) -> float:
	return _totals[stat]

func _effective(stat: int, total: float) -> float:
	match stat:
		Stat.MAX_HP:
			return maxf(1, total)
		Stat.REGEN, Stat.HARVEST, Stat.ENGINEERING:
			return maxf(0, total)
		Stat.LIFESTEAL:
			return clampf(total, 0, 100)
		Stat.DODGE:
			return clampf(total, 0, 60)
		Stat.ATTACK_SPEED, Stat.MOVE, Stat.LUCK:
			return maxf(-80, total)
	return total

func move_speed() -> float:
	return 200.0 * (1.0 + value(Stat.MOVE) / 100.0)

func attack_interval(base: float, minimum: float = 0.1) -> float:
	return maxf(minimum, base / (1.0 + value(Stat.ATTACK_SPEED) / 100.0))

func attack_range(base: float, coefficient: float, minimum: float) -> float:
	return maxf(minimum, base + value(Stat.RANGE) * coefficient)

func regen_interval() -> float:
	var regen := value(Stat.REGEN)
	return 5.0 / regen if regen > 0 else INF

func drop_chance(base: float) -> float:
	return clampf(base * (1.0 + value(Stat.LUCK) / 100.0), 0, 1)

func rarity_weight(base: float, rarity: int) -> float:
	return base * pow(1.0 + value(Stat.LUCK) / 100.0, rarity)

func harvest_reward() -> int:
	return floori(value(Stat.HARVEST))

func effective_increase(stat: int, amount: float) -> float:
	var raw := 20.0 if stat == Stat.MAX_HP else 0.0
	for modifiers: Dictionary in _sources.values():
		raw += float(modifiers.get(stat, 0.0))
	return _effective(stat, raw + amount) - value(stat)
