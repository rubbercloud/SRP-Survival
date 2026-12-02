extends Node

const CAPACITY := {"enemy": 64, "projectile": 64, "xp": 128,
	"currency": 64, "damage_number": 64, "effect": 32}
var available: Dictionary = {}

func warm(kind: String, scene: PackedScene) -> void:
	if available.has(kind):
		return
	var nodes: Array[Node] = []
	for i in CAPACITY[kind]:
		nodes.append(scene.instantiate())
	available[kind] = nodes

func acquire(kind: String, scene: PackedScene) -> Node:
	warm(kind, scene)
	var nodes: Array = available[kind]
	return nodes.pop_back() if not nodes.is_empty() else scene.instantiate()

func release(kind: String, node: Node) -> void:
	if not is_instance_valid(node) or node.get_parent() == null:
		return
	node.get_parent().remove_child(node)
	if available[kind].size() < CAPACITY[kind]:
		available[kind].append(node)
	else:
		if is_instance_valid(node):
			node.free()

func _exit_tree() -> void:
	for nodes: Array in available.values():
		for node in nodes:
			if is_instance_valid(node):
				node.free()
