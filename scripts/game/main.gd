extends Node2D

const T = CombatSkill.Trigger
enum Phase { READY, FIGHT, GROWTH, SHOP, RESULT }

@onready var player: Player = $Player
@onready var wave_director = $WaveDirector
@onready var joystick: Control = $UI/VirtualJoystick
@onready var result_panel: Control = $UI/GameOverPanel

var phase := Phase.READY
var ready_time := 3.0
var outcome_pending := false
var growth := WaveGrowth.new()
var shop := WaveShop.new()
var seed_value: int
var summary: Label
var actions: VBoxContainer
var screen_revision := 0
var pending_pickups: Array[XpPickup] = []

func _ready() -> void:
	var character := ContentRegistry.get_character(RunState.character_id)
	if character == null:
		character = ContentRegistry.get_character(&"sysadmin")
	RunState.start_run(character.id)
	RunState.currency = maxi(0, 20 + character.starting_currency_bonus)
	player.setup(character)
	player.read_movement_input = read_movement_input
	player.died.connect(_request_outcome)
	wave_director.expired.connect(_time_expired)
	wave_director.boss_defeated.connect(_final_boss_died)
	RunState.leveled_up.connect(func(_level): player.combat.skills.dispatch(player, T.GROWTH))
	seed_value = randi()
	growth.rng.seed = seed_value ^ 7129
	shop.setup(player, seed_value ^ 10303)
	_build_interface()
	RunState.checkpoint_requested.emit(&"sortie")
	_prepare()

func _build_interface() -> void:
	summary = Label.new()
	summary.position = Vector2(20, 126)
	$UI.add_child(summary)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(30, 240)
	scroll.size = Vector2(660, 710)
	scroll.process_mode = Node.PROCESS_MODE_ALWAYS
	$UI.add_child(scroll)
	actions = VBoxContainer.new()
	actions.custom_minimum_size.x = 620
	scroll.add_child(actions)
	scroll.hide()

func _prepare() -> void:
	phase = Phase.READY
	ready_time = 3
	player.health = player.max_health
	player.health_changed.emit(player.health, player.max_health)
	actions.get_parent().hide()
	get_tree().paused = false
	RunState.checkpoint_requested.emit(&"wave_ready")

func _physics_process(delta: float) -> void:
	if phase == Phase.READY:
		ready_time -= delta
		summary.text = "웨이브 %d · 준비 %d" % [RunState.wave, maxi(1, ceili(ready_time))]
		if ready_time <= 0.000001:
			phase = Phase.FIGHT
			RunState.battle_active = true
			wave_director.start(player, RunState.wave, RunState.difficulty, seed_value + RunState.wave)
			player.combat.skills.dispatch(player, T.WAVE_START)
	elif phase == Phase.FIGHT:
		RunState.elapsed += delta
		var left: float = WavePlan.ROWS[RunState.wave - 1][0] - wave_director.clock
		summary.text = "웨이브 %d · %d초 · 재화 %d" % [RunState.wave, ceili(left), RunState.currency]
		for orb in get_tree().get_nodes_in_group("xp"):
			if not orb._attracted and not orb._collected and player.position.distance_to(orb.position) <= 48:
				orb.attract_to(player)

func read_movement_input() -> Vector2:
	var direction: Vector2 = joystick.get_direction()
	if direction != Vector2.ZERO:
		return direction
	return Input.get_vector("move_left", "move_right", "move_up", "move_down")

func _time_expired() -> void:
	_request_outcome()

func _final_boss_died() -> void:
	RunState.final_boss_killed = true
	_request_outcome()

func _request_outcome() -> void:
	if not outcome_pending:
		outcome_pending = true
		_resolve_outcome.call_deferred()

func _resolve_outcome() -> void:
	outcome_pending = false
	if phase != Phase.FIGHT or not RunState.active:
		return
	RunState.battle_active = false
	wave_director.stop()
	var cleared := player.health > 0
	_cleanup(cleared)
	if not cleared:
		_finish(&"defeat")
		return
	RunState.completed_waves = RunState.wave
	var harvest := player.combat.stats.value(CombatStats.Stat.HARVEST)
	RunState.currency += WavePlan.reward(RunState.wave) + floori(harvest)
	if harvest > 0:
		player.combat.stats.add_modifier(&"harvest_growth", CombatStats.Stat.HARVEST, harvest * 0.05)
	player.combat.skills.dispatch(player, T.WAVE_END)
	RunState.checkpoint_requested.emit(&"wave_clear")
	if RunState.wave == 20:
		_finish(&"boss_victory" if RunState.final_boss_killed else &"survival_victory")
	else:
		phase = Phase.GROWTH
		get_tree().paused = true
		_show_growth()

func _cleanup(cleared: bool) -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		enemy.retire()
	player.weapon_system.clear_wave()
	var xp_total := 0
	var pickups := get_tree().get_nodes_in_group("xp")
	for pickup in pending_pickups:
		if is_instance_valid(pickup) and not pickup.is_inside_tree():
			pickups.append(pickup)
	for orb in pickups:
		var amount: int = orb.drain()
		if cleared:
			if orb.kind == "currency":
				RunState.carry += amount
			else:
				xp_total += amount
	if cleared:
		RunState.add_xp(xp_total)

func attach_pickup(pickup: XpPickup) -> void:
	pending_pickups.erase(pickup)
	if pickup._collected:
		# Temporarily attach so the pool's normal release path can reclaim it.
		add_child(pickup)
		CombatPool.release(pickup.kind, pickup)
	else:
		add_child(pickup)

func _finish(outcome: StringName) -> void:
	phase = Phase.RESULT
	RunState.end_run(outcome)
	result_panel.show_result(RunState.elapsed, RunState.result_currency)
	var label: Label = result_panel.get_node("Panel/VBox/ResultLabel")
	var title: String = {&"defeat": "패배", &"boss_victory": "최종 보스 처치 승리", &"survival_victory": "제한시간 생존 승리"}[outcome]
	label.text = "%s\n완료 웨이브 %d · Lv.%d" % [title, RunState.completed_waves, RunState.level]
	result_panel.show()
	get_tree().paused = true

func _reset_actions(title: String) -> void:
	screen_revision += 1
	for child in actions.get_children():
		actions.remove_child(child)
		child.queue_free()
	actions.get_parent().show()
	summary.text = "%s · 재화 %d" % [title, RunState.currency]

func _button(title: String, callback: Callable, enabled := true) -> void:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 48
	button.disabled = not enabled
	var revision := screen_revision
	button.pressed.connect(func():
		if revision == screen_revision:
			callback.call())
	actions.add_child(button)

func _show_growth() -> void:
	if RunState.choices.is_empty():
		phase = Phase.SHOP
		shop.open(RunState.wave)
		RunState.checkpoint_requested.emit(&"shop_open")
		_show_shop()
		return
	if growth.options.is_empty():
		growth.draw_options(RunState.choices.front())
		RunState.checkpoint_requested.emit(&"growth_offers")
	_reset_actions("Lv.%d 강화" % RunState.choices.front())
	for i in growth.options.size():
		var option: Dictionary = growth.options[i]
		var effective := player.combat.stats.effective_increase(option.stat, option.value)
		_button("%s · 등급 %d · +%g (적용 +%g)" % [WaveGrowth.NAMES[option.stat], option.tier + 1, option.value, effective], func():
			if growth.choose(player, i):
				RunState.checkpoint_requested.emit(&"growth_choose")
				_show_growth())
	_button("새로고침 · %d" % growth.cost(), func():
		if growth.refresh():
			RunState.checkpoint_requested.emit(&"growth_refresh")
			_show_growth(), RunState.currency >= growth.cost())

func _show_shop() -> void:
	_reset_actions("웨이브 %d 상점" % RunState.wave)
	for i in 4:
		var offer := shop.offers[i]
		if offer.is_empty():
			_button("빈 슬롯", func(): pass, false)
			continue
		var item_name: String = offer.data.display_name + " " + str(offer.data.tier) if offer.category == 0 else shop.items[offer.data].name
		_button("%s · %d" % [item_name, offer.price], func():
			if shop.buy(i):
				_shop_changed(&"purchase"), shop.can_buy(offer))
		_button("잠금 해제" if offer.locked else "잠금", func():
			shop.toggle_lock(i)
			_shop_changed(&"lock"))
	_button("새로고침 · %d" % shop.refresh_cost(), func():
		if shop.refresh():
			_shop_changed(&"shop_refresh"), RunState.currency >= shop.refresh_cost() and not shop.offers.all(func(o): return o.get("locked", false)))
	var slots: Array = player.weapon_system.slots
	for i in slots.size():
		var slot = slots[i]
		_button("%s 판매 · %d" % [slot.data.display_name, slot.paid / 2], func():
			_reset_actions("마지막 무기 판매 확인" if slots.size() == 1 else "판매 확인")
			_button("판매 확정", func():
				if shop.sell(i, true):
					_shop_changed(&"sell"))
			_button("취소", _show_shop))
		for j in range(i + 1, slots.size()):
			if shop._compatible(slot.data, slots[j].data):
				_button("%d번 + %d번 무기 합성" % [i + 1, j + 1], func():
					if shop.merge(i, j):
						_shop_changed(&"merge"))
		for recipe: Dictionary in slot.data.evolution_recipes:
			_button("%d번 무기 진화" % (i + 1), func():
				if shop.evolve(i, recipe):
					_shop_changed(&"evolve"))
	_button("다음 웨이브", func():
		RunState.wave += 1
		_prepare())

func _shop_changed(action: StringName) -> void:
	RunState.checkpoint_requested.emit(action)
	_show_shop()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, CombatArena.SIZE), Color("#202d36"))
