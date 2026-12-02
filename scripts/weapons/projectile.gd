## A simple straight-line player projectile. Damages the first enemy it hits.
class_name Projectile
extends Area2D

var _direction: Vector2 = Vector2.RIGHT
var _speed: float = 500.0
var _attack: AttackSnapshot
var _max_distance: float = 400.0
var _homing := 0.0
var _remaining_hits := 1
var _penetration_multiplier := 1.0
var _hit_ids := {}
var pooled := false
var _retiring := false
var _target: WeakRef
var _target_state: WeakRef

func configure(data: WeaponData, target: Node2D) -> void:
	_homing = data.homing
	_remaining_hits = maxi(1, data.penetration + 1)
	_penetration_multiplier = data.penetration_multiplier
	_target = weakref(target)
	_target_state = weakref(target.combat)

var _traveled: float = 0.0

func setup(direction: Vector2, speed: float, attack: AttackSnapshot, max_distance: float) -> void:
	_retiring = false
	_hit_ids.clear()
	_remaining_hits = 1
	_homing = 0
	_target = null
	_target_state = null
	_traveled = 0
	_direction = direction
	_speed = speed
	_attack = attack
	_max_distance = max_distance if max_distance > 0.0 else 99999.0

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)

func _physics_process(delta: float) -> void:
	if _homing > 0 and _target != null:
		var target = _target.get_ref()
		if is_instance_valid(target) and target.health > 0 and target.combat == _target_state.get_ref():
			var heading := global_position.direction_to(target.global_position)
			_direction = _direction.rotated(clampf(_direction.angle_to(heading), -_homing * delta, _homing * delta))
	var step := _direction * _speed * delta
	global_position += step
	_traveled += step.length()
	if _traveled >= _max_distance:
		_retire()

func _on_body_entered(body: Node) -> void:
	_try_hit(body)

func _on_area_entered(area: Node) -> void:
	_try_hit(area)

func _try_hit(node: Node) -> void:
	if not _retiring and node.is_in_group("enemies") and node.health > 0 and not _hit_ids.has(node.get_instance_id()):
		_hit_ids[node.get_instance_id()] = true
		DamageSystem.resolve(_attack, node, pow(_penetration_multiplier, _hit_ids.size() - 1))
		_remaining_hits -= 1
		if _remaining_hits <= 0:
			_retire()

func _retire() -> void:
	if _retiring:
		return
	_retiring = true
	_attack = null
	_target = null
	_target_state = null
	if pooled:
		CombatPool.release.call_deferred("projectile", self)
	else:
		queue_free()
