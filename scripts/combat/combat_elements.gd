class_name CombatElements
extends RefCounted

enum Element { UNSET, WATER, FIRE, EARTH, WIND, LIGHT, DARK, DIVINE }

const MATCHUPS := [
	[75, 150, 100, 75, 100, 100, 100],
	[75, 75, 150, 100, 100, 100, 100],
	[100, 75, 75, 150, 100, 100, 100],
	[150, 100, 75, 75, 100, 100, 100],
	[100, 100, 100, 100, 75, 150, 100],
	[100, 100, 100, 100, 150, 75, 100],
	[150, 150, 150, 150, 150, 150, 100],
]

static func is_valid(element: int) -> bool:
	return element >= Element.WATER and element <= Element.DIVINE

static func multiplier(attack: Element, defense: Element) -> float:
	return MATCHUPS[attack - 1][defense - 1] / 100.0
