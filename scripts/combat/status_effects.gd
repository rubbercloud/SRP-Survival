class_name StatusEffects
extends RefCounted

signal changed

enum Kind { BURN, POISON, FREEZE, SLOW, STUN, VULNERABLE, WEAK, SHIELD, REGEN, HASTE }

const DURATIONS := [3.0, 5.0, 1.0, 2.0, 0.5, 3.0, 3.0, 5.0, 5.0, 3.0]
const STRENGTHS := [0.0, 0.0, 0.0, 30.0, 0.0, 20.0, 20.0, 0.0, 0.0, 20.0]

var resistance := 0.0
var resistances: Dictionary = {}
var immunities: Dictionary = {}
var entries: Array[Dictionary] = []

func apply(kind: Kind, strength: float = -1, duration: float = -1, attack: AttackSnapshot = null) -> bool:
	if immunities.get(kind, false):
		return false
	if duration < 0:
		duration = DURATIONS[kind]
	if strength < 0:
		strength = STRENGTHS[kind]
	if kind != Kind.SHIELD and kind != Kind.REGEN and kind != Kind.HASTE:
		duration *= (1.0 - clampf(resistance, 0, 100) / 100.0)
		duration *= (1.0 - clampf(resistances.get(kind, 0), 0, 100) / 100.0)
	if duration <= 0:
		return false
	if kind == Kind.BURN or kind == Kind.POISON:
		if attack == null:
			return false
		attack = attack.for_periodic_damage()
	var interval := 0.5 if kind == Kind.BURN else 1.0
	var entry := {"kind": kind, "left": duration, "strength": strength,
		"interval": interval, "tick": interval, "attack": attack}
	match kind:
		Kind.BURN, Kind.FREEZE, Kind.STUN:
			entries = entries.filter(func(e): return e.kind != kind)
		Kind.POISON:
			var stacks := entries.filter(func(e): return e.kind == kind)
			if stacks.size() >= 5:
				entries.erase(stacks[0])
	entries.append(entry)
	changed.emit()
	return true

func strongest(kind: Kind) -> float:
	var result := 0.0
	for entry in entries:
		if entry.kind == kind:
			result = maxf(result, entry.strength)
	return result

func disabled() -> bool:
	for entry in entries:
		if entry.kind == Kind.FREEZE or entry.kind == Kind.STUN:
			return true
	return false

func absorb(damage: float) -> float:
	while damage > 0:
		var shield: Dictionary = {}
		for entry in entries:
			if entry.kind == Kind.SHIELD and (shield.is_empty() or entry.left < shield.left):
				shield = entry
		if shield.is_empty():
			break
		var amount := minf(damage, shield.strength)
		damage -= amount
		shield.strength -= amount
		if shield.strength <= 0:
			entries.erase(shield)
	return damage

func advance(delta: float, target: Node) -> void:
	for entry in entries.duplicate():
		if target.health <= 0:
			entries.clear()
			return
		if not entries.has(entry):
			continue
		entry.tick -= minf(delta, entry.left)
		entry.left -= delta
		if entry.kind in [Kind.BURN, Kind.POISON, Kind.REGEN]:
			while entry.tick <= 0.000001 and target.health > 0:
				entry.tick += entry.interval
				if entry.kind == Kind.REGEN:
					target.heal(entry.strength)
				else:
					DamageSystem.resolve(entry.attack, target)
		if entry.left <= 0.000001:
			entries.erase(entry)
			changed.emit()
