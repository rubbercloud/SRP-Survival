class_name CombatArena
extends RefCounted

const SIZE := Vector2(720, 720)

static func contain(point: Vector2, radius: float) -> Vector2:
	var margin := Vector2.ONE * radius
	return point.clamp(margin, SIZE - margin)
