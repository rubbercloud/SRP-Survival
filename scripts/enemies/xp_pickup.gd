## Experience orb dropped by enemies. Drifts toward the player when inside the
## magnet radius, then grants XP on touch.
class_name XpPickup
extends Area2D

@export var value: int = 1
@export var attract_speed: float = 400.0

var pooled := false
var kind := "xp"
var _collected := false
var _target: Node2D
var _attracted: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	add_to_group("xp")

func reset_for_spawn(amount: int) -> void:
	value = amount
	_target = null
	_attracted = false
	_collected = false

func attract_to(player: Node2D) -> void:
	_target = player
	_attracted = true

func _physics_process(delta: float) -> void:
	if _attracted and is_instance_valid(_target):
		global_position = global_position.move_toward(
			_target.global_position, attract_speed * delta)

func drain() -> int:
	if _collected:
		return 0
	_collected = true
	_target = null
	if pooled and is_inside_tree():
		CombatPool.release.call_deferred(kind, self)
	elif not pooled:
		queue_free()
	return value

func _on_body_entered(body: Node) -> void:
	if body is Player and RunState.battle_active:
		var amount := drain()
		if kind == "currency":
			RunState.collect_currency(amount)
		else:
			RunState.add_xp(amount)

func _draw() -> void:
	if kind == "currency":
		draw_texture_rect(Art04.CRYSTAL, Rect2(-8, -8, 16, 16), false, Color.WHITE)
