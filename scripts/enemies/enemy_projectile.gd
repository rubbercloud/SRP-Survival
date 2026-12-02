## A projectile fired by RANGED enemies. Travels straight and damages the
## player on contact. Mirrors the player's Projectile but targets the player
## (different collision mask) and is drawn in a warm color to read clearly.
class_name EnemyProjectile
extends Area2D

var _direction: Vector2 = Vector2.RIGHT
var _speed: float = 320.0
var _attack: AttackSnapshot
var _max_distance: float = 400.0
var _traveled: float = 0.0

func setup(direction: Vector2, speed: float, attack: AttackSnapshot, max_distance: float) -> void:
	_direction = direction
	_speed = speed
	_attack = attack
	_max_distance = max_distance if max_distance > 0.0 else 99999.0

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
	var step := _direction * _speed * delta
	global_position += step
	_traveled += step.length()
	if _traveled >= _max_distance:
		queue_free()

func _on_body_entered(body: Node) -> void:
	if not is_queued_for_deletion() and body is Player:
		DamageSystem.resolve(_attack, body)
		queue_free()
