class_name CombatArena
extends RefCounted

const SIZE := Vector2(720, 720)

static func contain(point: Vector2, radius: float) -> Vector2:
	var margin := Vector2.ONE * radius
	return point.clamp(margin, SIZE - margin)

static func attach(tree: SceneTree, node: Node) -> void:
	var scene := tree.current_scene
	if scene.has_method("attach_combat_node"):
		scene.attach_combat_node(node)
	else:
		scene.add_child(node)
