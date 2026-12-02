extends Node2D

signal expired
signal boss_defeated

const ENEMY := preload("res://scenes/enemies/enemy.tscn")
const TEMPLATE_IDS := [[&"popup", &"legacy_code"], [&"angry_user", &"deadline"], [&"phishing", &"memory_leak"]]

@export var request_interval := 1.0
var player: Player
var wave := 1
var difficulty := 0
var clock := 0.0
var next_request := 0.5
var cursor := 0
var running := false
var boss_requested := false
var schedule: Array[int] = []
var pending: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()

func start(actor: Player, number: int, mode: int, seed_value: int) -> void:
	player = actor
	wave = number
	difficulty = mode
	clock = 0
	next_request = 0.5
	cursor = 0
	boss_requested = false
	pending.clear()
	schedule.clear()
	rng.seed = seed_value
	var counts := WavePlan.counts(wave, difficulty)
	for tier in counts.size():
		for i in counts[tier]:
			schedule.append(tier)
	for i in range(schedule.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var value := schedule[i]
		schedule[i] = schedule[j]
		schedule[j] = value
	running = true
	_request_boss_if_due()

func stop() -> void:
	running = false
	pending.clear()
	queue_redraw()

func _physics_process(delta: float) -> void:
	if not running:
		return
	clock += delta
	var duration: float = WavePlan.ROWS[wave - 1][0]
	_request_boss_if_due()
	while clock + 0.000001 >= next_request and next_request < duration - 2:
		var progress := (next_request - 0.5 + request_interval) / (duration - 2 - 0.5)
		var end := mini(schedule.size(), ceili(progress * schedule.size()))
		while cursor < end:
			_reserve(schedule[cursor], 0.75, next_request)
			cursor += 1
		next_request += request_interval
	for order in pending.duplicate():
		if clock + 0.000001 >= order.due:
			pending.erase(order)
			var boss: bool = order.tier >= 3
			if _safe(order.point, boss, order.tier):
				_spawn(order.tier, order.point)
			elif boss and clock + 2 < duration:
				_reserve(order.tier, 2, clock)
	queue_redraw()
	if clock + 0.000001 >= duration:
		stop()
		expired.emit()

func _request_boss_if_due() -> void:
	if WavePlan.BOSSES.has(wave) and not boss_requested and clock + 0.000001 >= WavePlan.BOSSES[wave]:
		boss_requested = true
		_reserve(4 if wave == 20 else 3, 2, WavePlan.BOSSES[wave])

func _safe(point: Vector2, boss: bool, tier: int) -> bool:
	return point == CombatArena.contain(point, EnemyData.PROFILES[tier][7]) and point.distance_to(player.position) >= (180 if boss else 120)

func _reserve(tier: int, lead: float, at: float) -> void:
	var boss := tier >= 3
	if not boss and CombatGrid.membership.size() + pending.size() >= 299:
		return
	var radius: float = EnemyData.PROFILES[tier][7]
	for i in 16:
		var offset := rng.randf_range(radius, 720 - radius)
		var edge: Array[Vector2] = [Vector2(radius, offset), Vector2(720-radius, offset),
			Vector2(offset, radius), Vector2(offset, 720-radius)]
		var point := edge[rng.randi_range(0, 3)]
		if _safe(point, boss, tier):
			pending.append({"tier": tier, "point": point, "due": at + lead})
			return

func _spawn(tier: int, point: Vector2) -> void:
	if CombatGrid.membership.size() >= (300 if tier >= 3 else 299):
		return
	var template_id := &"ransomware"
	if tier < 3:
		var ids: Array = TEMPLATE_IDS[tier]
		template_id = ids[rng.randi_range(0, ids.size() - 1)]
	var data := ContentRegistry.get_enemy(template_id).duplicate() as EnemyData
	data.tier = tier
	data.use_tier_profile = true
	data.currency_value = 0
	if tier < 3:
		var light_chance: float = [0.1, 0.15, 0.25, 0.35][(wave - 1) / 5]
		data.element = rng.randi_range(5, 6) if rng.randf() < light_chance else rng.randi_range(1, 4)
	var enemy := CombatPool.acquire("enemy", ENEMY) as Enemy
	enemy.pooled = true
	enemy.offspring = false
	enemy.rewards = true
	enemy.lifetime = INF
	enemy.position = point
	get_tree().current_scene.add_child(enemy)
	var d: Array = WavePlan.DIFFICULTIES[difficulty]
	enemy.setup(data, player, (1 + 0.06 * (wave - 1)) * d[0])
	enemy.damage_scale = (1 + 0.04 * (wave - 1)) * d[1]
	enemy.current_speed *= d[3]
	if tier == 4:
		enemy.died.connect(_on_boss_died, CONNECT_ONE_SHOT)

func _on_boss_died(enemy: Enemy) -> void:
	if running or wave == 20:
		boss_defeated.emit()

func _draw() -> void:
	for order in pending:
		draw_arc(order.point, 24 if order.tier >= 3 else 12, 0, TAU, 20, Color.ORANGE_RED, 2)
