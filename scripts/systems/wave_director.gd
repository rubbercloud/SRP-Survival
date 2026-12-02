## Spawns waves of enemies around the player over the course of a run.
##
## Difficulty ramps with elapsed time. Enemies are chosen by spawn_weight from
## the registry, so adding an enemy to the rotation = adding its data file
## (its weight does the rest). Bosses (weight 0) are spawned on a timer.
extends Node

const EnemyScene := preload("res://scenes/enemies/enemy.tscn")

@export var spawn_radius: float = 560.0
@export var base_interval: float = 0.9
@export var boss_at_seconds: float = 180.0

var _player: Node2D
var _timer: float = 0.0
var _boss_spawned: bool = false

func start(player: Node2D) -> void:
	_player = player
	_timer = 0.0
	_boss_spawned = false
	set_physics_process(true)

func _physics_process(delta: float) -> void:
	if _player == null or not RunState.active:
		return
	_timer -= delta
	if _timer <= 0.0:
		_spawn_batch()
		_timer = _current_interval()
	if not _boss_spawned and RunState.elapsed >= boss_at_seconds:
		_spawn_boss()
		_boss_spawned = true

## The single difficulty knob. Grows with BOTH elapsed time and player level,
## so a player who levels fast also faces tougher waves (they can't out-scale
## the run). ~1.0 at the very start.
func _difficulty() -> float:
	return 1.0 + RunState.elapsed / 45.0 + float(RunState.level - 1) * 0.3

## Multiplier applied to enemy health / damage at spawn, derived from difficulty.
func _stat_scale() -> float:
	return 1.0 + (_difficulty() - 1.0) * 0.6

## Spawn interval shrinks as difficulty rises (more pressure over time/level).
func _current_interval() -> float:
	return maxf(0.25, base_interval / _difficulty())

## How many enemies per batch grows with difficulty.
func _batch_size() -> int:
	return 1 + int(_difficulty())

func _spawn_batch() -> void:
	for i in _batch_size():
		var data := _pick_weighted_enemy()
		if data != null:
			_spawn_enemy(data)

func _spawn_enemy(data: EnemyData) -> void:
	var limit := 300 if data.behavior == EnemyData.Behavior.BOSS or data.tier >= EnemyData.Tier.MID_BOSS else 299
	if CombatGrid.membership.size() >= limit:
		return
	var enemy := CombatPool.acquire("enemy", EnemyScene) as Enemy
	enemy.pooled = true
	enemy.offspring = false
	enemy.rewards = true
	enemy.lifetime = INF
	enemy.global_position = _random_ring_position()
	get_tree().current_scene.add_child(enemy)
	enemy.setup(data, _player, _stat_scale())

func _spawn_boss() -> void:
	var boss := ContentRegistry.get_enemy(&"ransomware")
	if boss != null:
		_spawn_enemy(boss)

func _random_ring_position() -> Vector2:
	var angle := randf() * TAU
	return CombatArena.contain(_player.global_position + Vector2.RIGHT.rotated(angle) * spawn_radius, 16)

## Weighted random pick across all non-boss enemies in the registry.
func _pick_weighted_enemy() -> EnemyData:
	var total := 0.0
	for e in ContentRegistry.enemies.values():
		total += e.spawn_weight
	if total <= 0.0:
		return null
	var roll := randf() * total
	for e in ContentRegistry.enemies.values():
		roll -= e.spawn_weight
		if roll <= 0.0:
			return e
	return null
