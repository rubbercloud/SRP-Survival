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
var run_id := ""
var started_at := 0.0
var sortie_snapshot := {}
var save_failed := false
var pending_save: Dictionary = {}
var suspend_button: Button
var summary: Label
var actions: VBoxContainer
var actions_background: PanelContainer
var screen_revision := 0
var menu_paused := false
var restoring_checkpoint := false
var pending_pickups: Array[XpPickup] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	$Player.process_mode = Node.PROCESS_MODE_PAUSABLE
	$WaveDirector.process_mode = Node.PROCESS_MODE_PAUSABLE
	var resume_data: Dictionary = MetaProgress.active if MetaProgress.resume else {}
	MetaProgress.resume = false
	if not resume_data.is_empty() and not RunCheckpoint.valid(resume_data):
		get_tree().change_scene_to_file.call_deferred("res://scenes/ui/main_menu.tscn")
		return
	var character_id := StringName(resume_data.run.character_id) if not resume_data.is_empty() else RunState.character_id
	var character := ContentRegistry.get_character(character_id)
	if character == null:
		character = ContentRegistry.get_character(&"sysadmin")
	RunState.start_run(character.id)
	RunState.currency = maxi(0, 20 + character.starting_currency_bonus)
	player.setup(character)
	player.combat.stats.recalculated.connect(_record_stat_change)
	player.read_movement_input = read_movement_input
	player.died.connect(_request_outcome)
	wave_director.expired.connect(_time_expired)
	wave_director.boss_defeated.connect(_final_boss_died)
	RunState.leveled_up.connect(func(_level): player.combat.skills.dispatch(player, T.GROWTH))
	started_at = Time.get_unix_time_from_system()
	run_id = Crypto.new().generate_random_bytes(16).hex_encode()
	RunState.attribution_id = run_id
	sortie_snapshot = MetaProgress.snapshot()
	var bonuses := {}
	for key in sortie_snapshot.stats:
		bonuses[int(key)] = sortie_snapshot.stats[key]
	player.combat.stats.set_source(&"sortie", bonuses)
	seed_value = randi()
	CombatRng.rng.seed = seed_value ^ 84901
	growth.rng.seed = seed_value ^ 7129
	shop.setup(player, seed_value ^ 10303)
	shop.banish_left = sortie_snapshot.banish
	shop.eligible_weapons = sortie_snapshot.weapons
	shop.eligible_items = sortie_snapshot.items
	if resume_data.is_empty():
		RunState.count("seal", sortie_snapshot.seal.size())
		var starting := ContentRegistry.get_weapon(RunState.starting_weapon)
		if starting != null and starting.tier == 1 and shop.weapon_allowed(starting):
			player.weapon_system.equip(starting)
	for id in sortie_snapshot.seal:
		shop.sealed[StringName(id)] = true
	_build_interface()
	if not resume_data.is_empty():
		RunCheckpoint.restore(self, resume_data)
		match resume_data.phase:
			"shop":
				phase = Phase.SHOP
				get_tree().paused = true
				_show_shop()
			"growth":
				phase = Phase.GROWTH
				get_tree().paused = true
				_show_growth()
			_:
				_prepare()
	else:
		if not MetaProgress.active.is_empty():
			get_tree().change_scene_to_file.call_deferred("res://scenes/ui/main_menu.tscn")
			set_physics_process(false)
			return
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
	actions_background = Art04.panel_background($UI, &"ArtContent")
	actions_background.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	actions_background.position = scroll.position - Vector2(16, 16)
	actions_background.size = scroll.size + Vector2(32, 32)
	$UI.move_child(actions_background, scroll.get_index())
	actions_background.hide()
	scroll.visibility_changed.connect(func(): actions_background.visible = scroll.visible)
	actions = VBoxContainer.new()
	actions.custom_minimum_size.x = 620
	scroll.add_child(actions)
	scroll.hide()
	suspend_button = Button.new()
	suspend_button.text = ""
	Art04.button(suspend_button, 13)
	suspend_button.position = Vector2(608, 20)
	suspend_button.process_mode = Node.PROCESS_MODE_ALWAYS
	suspend_button.pressed.connect(_show_pause)
	$UI.add_child(suspend_button)

func _prepare() -> void:
	phase = Phase.READY
	ready_time = 3
	player.health = player.max_health
	player.health_changed.emit(player.health, player.max_health)
	actions.get_parent().hide()
	get_tree().paused = false
	_save("ready")

func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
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
	suspend_button.hide()
	RunState.track_stats(player)
	RunState.record_holdings(player, shop.owned)
	var data := RunCheckpoint.capture(self, "result")
	var record := RunCheckpoint.record(run_id, data.run, str(outcome))
	record["final_build"] = {"slots": data.slots, "items": data.owned,
		"removed": data.banished, "sealed": data.snapshot.seal, "stats": data.stats}
	record["holdings_history"] = data.holdings_history
	record["started_at"] = data.started_at
	record["content_version"] = 1
	record["ended_at"] = Time.get_unix_time_from_system()
	if not MetaProgress.settle(record):
		_reset_actions("결과 저장 실패")
		_button("정산 다시 시도", func(): _finish(outcome))
		get_tree().paused = true
		return
	actions.get_parent().hide()
	RunState.end_run(outcome)
	result_panel.show_result(RunState.elapsed, RunState.result_currency)
	var label: Label = result_panel.get_node("Panel/VBox/ResultLabel")
	var title: String = {&"defeat": "패배", &"abandon": "포기", &"boss_victory": "최종 보스 처치 승리", &"survival_victory": "제한시간 생존 승리"}[outcome]
	label.add_theme_color_override("font_color", Color("#53263c"))
	label.text = "%s\n완료 웨이브 %d · Lv.%d\n영구 재화 +%d" % [title, RunState.completed_waves, RunState.level, MetaProgress.account.settled[run_id]]
	result_panel.show()
	get_tree().paused = true

func _reset_actions(title: String) -> void:
	screen_revision += 1
	for child in actions.get_children():
		actions.remove_child(child)
		child.queue_free()
	actions_background.theme_type_variation = &"ArtWarning" if title.contains("실패") or title.contains("포기") else (&"ArtInfo" if menu_paused else &"ArtContent")
	actions.get_parent().show()
	summary.text = "%s · 재화 %d" % [title, RunState.currency]

func _button(title: String, callback: Callable, enabled := true) -> void:
	var button := Button.new()
	button.text = title
	for rule in [["새로고침", 16], ["잠금 해제", 15], ["잠금", 14], ["제거", 19], ["다음", 11],
			["계속", 2], ["취소", 10], ["저장 후", 8], ["포기", 10]]:
		if title.begins_with(rule[0]):
			Art04.button(button, rule[1])
			break
	for rule in [[" 판매", 18], [" 합성", 21], [" 진화", 22]]:
		if title.contains(rule[0]):
			Art04.button(button, rule[1])
			break
	button.custom_minimum_size.y = 88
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
		if _save("shop"):
			_show_shop()
		return
	if growth.options.is_empty():
		growth.draw_options(RunState.choices.front())
		if not _save("growth"):
			return
	_reset_actions("Lv.%d 강화" % RunState.choices.front())
	for i in growth.options.size():
		var option: Dictionary = growth.options[i]
		var effective := player.combat.stats.effective_increase(option.stat, option.value)
		_button("%s · 등급 %d · +%.3f (적용 +%.3f)" % [WaveGrowth.NAMES[option.stat], option.tier + 1, option.value, effective], func():
			if growth.choose(player, i):
				if _save("growth"):
					_show_growth())
	_button("새로고침 · %d" % growth.cost(), func():
		if growth.refresh():
			if _save("growth"):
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
		var purchase := actions.get_child(actions.get_child_count() - 1) as Button
		Art04.button(purchase, 17, &"PositiveButton")
		purchase.add_theme_constant_override("h_separation", 48)
		var offer_tier: int = offer.data.tier if offer.category == 0 else shop.items[offer.data].tier
		Art04.rarity(purchase, offer_tier)
		if offer.category == 0:
			actions.add_child(Art05.weapon_type(offer.data))
		if offer.category == 1 and shop.banish_left > 0:
			_button("제거 · 남은 %d회" % shop.banish_left, func():
				_reset_actions("같은 아이템을 이번 게임 상점에서 모두 제거합니다")
				_button("제거 확정", func():
					if shop.banish(i):
						_shop_changed(&"banish"))
				_button("취소", _show_shop))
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
	if _save("shop"):
		_show_shop()

func _save(kind: String) -> bool:
	RunState.track_stats(player)
	RunState.record_holdings(player, shop.owned)
	var data := RunCheckpoint.capture(self, kind)
	save_failed = not MetaProgress.save_active(data)
	if save_failed:
		pending_save = data
		var committed: Dictionary = MetaProgress.active
		if not committed.is_empty() and committed.id == run_id and RunCheckpoint.valid(committed):
			RunCheckpoint.restore(self, committed)
		get_tree().paused = true
		_reset_actions("저장 실패 · 다시 시도하세요")
		_button("저장 재시도", func():
			if MetaProgress.save_active(pending_save):
				RunCheckpoint.restore(self, pending_save)
				pending_save.clear()
				save_failed = false
				_resume_screen())
	return not save_failed

func _process(delta: float) -> void:
	if not menu_paused and not save_failed and phase in [Phase.GROWTH, Phase.SHOP]:
		RunState.elapsed += delta

func _show_pause() -> void:
	if save_failed or phase == Phase.RESULT:
		return
	get_tree().paused = true
	menu_paused = true
	_reset_actions("일시정지")
	_button("계속하기", _resume_screen)
	if not player.weapon_system.slots.is_empty():
		_button("장착 무기 상세", _show_weapon_details)
	_button("저장 후 나가기" + (" · 웨이브 시작부터 복구" if phase == Phase.FIGHT else ""), func():
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn"))
	_button("포기", func():
		_reset_actions("현재 게임을 포기하고 정산합니다")
		_button("포기 확정", func():
			RunState.battle_active = false
			wave_director.stop()
			_cleanup(false)
			_finish(&"abandon"))
		_button("취소", _show_pause))

func _show_weapon_details() -> void:
	_reset_actions("장착 무기")
	for slot in player.weapon_system.slots:
		var row := Art05.weapon_type(slot.data)
		var name_label := Label.new()
		name_label.text = "%s · %d등급" % [slot.data.display_name, slot.data.tier]
		name_label.add_theme_color_override("font_color", Color("#53263c"))
		row.add_child(name_label)
		actions.add_child(row)
	_button("뒤로", _show_pause)

func _resume_screen() -> void:
	menu_paused = false
	actions.get_parent().hide()
	match phase:
		Phase.GROWTH:
			_show_growth()
		Phase.SHOP:
			_show_shop()
		_:
			get_tree().paused = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and is_instance_valid(actions) and phase != Phase.RESULT:
		_show_pause()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, CombatArena.SIZE), Color("#202d36"))

func _record_stat_change() -> void:
	if RunState.active and not restoring_checkpoint and phase != Phase.SHOP:
		RunState.track_stats(player)

func _exit_tree() -> void:
	for pickup in pending_pickups:
		if is_instance_valid(pickup) and not pickup.is_inside_tree():
			pickup.free()
	pending_pickups.clear()
