extends Node

const CELL_SIZE := 128.0
const ENEMY_LIMIT := 300
var cells: Dictionary = {}
var membership: Dictionary = {}

func track(actor: Node2D) -> void:
	var cell := Vector2i((actor.global_position / CELL_SIZE).floor())
	if membership.get(actor) == cell:
		return
	remove(actor)
	if not cells.has(cell):
		cells[cell] = {}
	cells[cell][actor] = true
	membership[actor] = cell

func remove(actor: Node2D) -> void:
	if membership.has(actor):
		var cell: Vector2i = membership[actor]
		cells[cell].erase(actor)
		if cells[cell].is_empty():
			cells.erase(cell)
		membership.erase(actor)

func nearby(origin: Vector2, radius: float) -> Array[Node2D]:
	var result: Array[Node2D] = []
	var offset := Vector2.ONE * radius
	var first := Vector2i(((origin - offset) / CELL_SIZE).floor())
	var last := Vector2i(((origin + offset) / CELL_SIZE).floor())
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			for actor: Node2D in cells.get(Vector2i(x, y), {}):
				if actor.health > 0 and origin.distance_squared_to(actor.global_position) <= radius * radius:
					result.append(actor)
	return result
