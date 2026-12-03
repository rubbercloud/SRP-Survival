extends Node2D

const T = CombatSkill.Trigger
const ARENA_TEXTURE := preload("res://assets/backgrounds/arena001.png")
enum Phase { READY, FIGHT, GROWTH, SHOP, RESULT }

@onready var combat_world: Node2D = $ArenaDisplay/ArenaViewport/World
@onready var player: Player = combat_world.get_node("Player")
@onready var wave_director = combat_world.get_node("WaveDirector")
@onready var camera: Camera2D = combat_world.get_node("Camera2D")
@onready var backdrop: Node2D = combat_world.get_node("Backdrop")
@onready var joystick: Control = $UI/VirtualJoystick
@onready var result_panel: Control = $UI/GameOverPanel

var phase := Phase.READY
var ready_time := 3.0
var start_banner_time := 0.0
var wave_banner: Label
var threat_overlay: Node2D
var clear_presenting := false
var pending_result_banner := false
var camera_follow_position := Vector2(360, 360)
var shake_time := 0.0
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
var action_panel: PanelContainer
var action_title: Label
var action_scroll: ScrollContainer
var action_footer: VBoxContainer
var screen_revision := 0
var action_back: Callable
var previous_quit_on_back := true
var menu_paused := false
var restoring_checkpoint := false
var pending_pickups: Array[XpPickup] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	$UI.process_mode = Node.PROCESS_MODE_ALWAYS
	joystick.process_mode = Node.PROCESS_MODE_PAUSABLE
	get_tree().process_frame.connect(_track_menu_time)
	previous_quit_on_back = get_tree().quit_on_go_back
	get_tree().quit_on_go_back = false
	backdrop.draw.connect(func(): backdrop.draw_texture_rect(ARENA_TEXTURE,
		Rect2(Vector2.ZERO, CombatArena.SIZE), false))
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
	DamageSystem.impact_presented.connect(_show_impact)
	player.healed.connect(func(amount): _show_combat_number(player, "+%.0f" % amount, Color.PALE_GREEN))

	summary = Label.new()
	summary.position = Vector2(20, 126)
	$UI.add_child(summary)
	threat_overlay = Node2D.new()
	$UI.add_child(threat_overlay)
	threat_overlay.position.y = 200
	threat_overlay.draw.connect(_draw_threats)
	wave_banner = Label.new()
	wave_banner.position = Vector2(0, 490)
	wave_banner.size = Vector2(720, 140)
	wave_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wave_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	wave_banner.add_theme_font_size_override("font_size", 68)
	wave_banner.add_theme_constant_override("outline_size", 12)
	wave_banner.add_theme_color_override("font_outline_color", Color("#2b1531"))
	wave_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$UI.add_child(wave_banner)
	action_panel = PanelContainer.new()
	action_panel.clip_contents = true
	$UI.add_child(action_panel)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 16)
	action_panel.add_child(layout)
	action_title = Label.new()
	action_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	action_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	action_title.add_theme_font_size_override("font_size", 40)
	action_title.add_theme_color_override("font_color", Color("#53263c"))
	layout.add_child(action_title)
	action_scroll = ScrollContainer.new()
	action_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	action_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(action_scroll)
	actions = VBoxContainer.new()
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_theme_constant_override("separation", 16)
	action_scroll.add_child(actions)
	action_footer = VBoxContainer.new()
	action_footer.add_theme_constant_override("separation", 16)
	layout.add_child(action_footer)
	get_viewport().size_changed.connect(_layout_action_panel)
	_layout_action_panel()
	action_panel.hide()
	suspend_button = Button.new()
	suspend_button.text = ""
	Art04.button(suspend_button, 13)
	suspend_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	suspend_button.add_theme_constant_override("icon_max_width", 40)
	suspend_button.custom_minimum_size = Vector2(88, 88)
	suspend_button.position = Vector2(608, 20)
	suspend_button.process_mode = Node.PROCESS_MODE_ALWAYS
	suspend_button.pressed.connect(_show_pause)
	$UI.add_child(suspend_button)
	var details := Button.new()
	Art04.button(details, 12)
	details.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	details.position = Vector2(608, 108)
	details.pressed.connect(func():
		if not save_failed and not clear_presenting and phase != Phase.RESULT:
			_show_pause()
			_show_details(0))
	$UI.add_child(details)

func _prepare() -> void:
	phase = Phase.READY
	ready_time = 3
	start_banner_time = 0
	wave_banner.text = "3"
	player.health = player.max_health
	player.health_changed.emit(player.health, player.max_health)
	action_panel.hide()
	get_tree().paused = false
	_save("ready")

func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	if phase in [Phase.READY, Phase.FIGHT]:
		var half_view := Vector2.ONE * 240.0
		var goal := player.position.clamp(half_view, CombatArena.SIZE - half_view)
		camera_follow_position = camera_follow_position.lerp(goal, 1.0 - exp(-10.0 * delta))
		shake_time = maxf(0.0, shake_time - delta)
		var shake := Vector2(sin(shake_time * 170.0), cos(shake_time * 131.0)) * shake_time * 25.0
		camera.position = (camera_follow_position + shake).clamp(half_view, CombatArena.SIZE - half_view)
		threat_overlay.queue_redraw()
	if phase == Phase.READY:
		ready_time -= delta
		wave_banner.text = str(maxi(1, ceili(ready_time)))
		summary.text = "웨이브 %d · 준비 %d" % [RunState.wave, maxi(1, ceili(ready_time))]
		if ready_time <= 0.000001:
			phase = Phase.FIGHT
			start_banner_time = 0.5
			wave_banner.text = "START"
			RunState.battle_active = true
			wave_director.start(player, RunState.wave, RunState.difficulty, seed_value + RunState.wave)
			player.combat.skills.dispatch(player, T.WAVE_START)
	elif phase == Phase.FIGHT:
		if start_banner_time > 0.0:
			start_banner_time -= delta
			if start_banner_time <= 0.0:
				wave_banner.text = ""
		RunState.elapsed += delta
		var left: float = WavePlan.ROWS[RunState.wave - 1][0] - wave_director.clock
		summary.text = "웨이브 %d · %d초 · 처치 %d" % [RunState.wave, ceili(left), RunState.enemies_killed]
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
	wave_banner.text = ""
	summary.text = ""
	shake_time = 0.0
	camera.position = camera_follow_position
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
	clear_presenting = true
	wave_banner.text = "웨이브 클리어"
	suspend_button.disabled = true
	get_tree().paused = true
	threat_overlay.queue_redraw()
	if RunState.wave == 20:
		_finish(&"boss_victory" if RunState.final_boss_killed else &"survival_victory")
	else:
		phase = Phase.GROWTH
		growth.options.clear()
		_show_growth()
		action_panel.hide()
	get_tree().create_timer(2.0).timeout.connect(_reveal_wave_clear)

func _reveal_wave_clear() -> void:
	clear_presenting = false
	wave_banner.text = ""
	suspend_button.disabled = false
	if pending_result_banner:
		pending_result_banner = false
		result_panel.show()
	elif phase in [Phase.GROWTH, Phase.SHOP] or save_failed:
		action_panel.show()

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

func attach_combat_node(node: Node) -> void:
	combat_world.add_child(node)

func attach_pickup(pickup: XpPickup) -> void:
	pending_pickups.erase(pickup)
	if pickup._collected:
		# Temporarily attach so the pool's normal release path can reclaim it.
		attach_combat_node(pickup)
		CombatPool.release(pickup.kind, pickup)
	else:
		attach_combat_node(pickup)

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
	var before_difficulty: int = MetaProgress.account.difficulty
	var before_masteries: int = MetaProgress.account.mastery.size()
	var before_achievements: int = MetaProgress.account.achievements.size()
	if not MetaProgress.settle(record):
		clear_presenting = false
		wave_banner.text = ""
		_reset_actions("결과 저장 실패")
		_button("정산 다시 시도", func(): _finish(outcome))
		get_tree().paused = true
		return
	action_panel.hide()
	RunState.end_run(outcome)
	result_panel.show_result(RunState.elapsed, RunState.result_currency)
	var label: Label = result_panel.get_node("Panel/VBox/Report/ResultLabel")
	var title: String = {&"defeat": "패배", &"abandon": "포기", &"boss_victory": "최종 보스 처치 승리", &"survival_victory": "제한시간 생존 승리"}[outcome]
	label.add_theme_color_override("font_color", Color("#53263c"))
	var weapons: Array[String] = []
	for slot in player.weapon_system.slots:
		weapons.append("%s %d등급" % [slot.data.display_name, slot.data.tier])
	var items: Array[String] = []
	for id in shop.owned:
		if shop.owned[id] > 0:
			items.append("%s ×%d" % [shop.items[id].name, shop.owned[id]])
	var total_damage := 0.0
	for key in record.metrics:
		if str(key).begins_with("damage:element:"):
			total_damage += float(record.metrics[key])
	label.text = "%s\n도달 %d · 완료 %d · Lv.%d\n%d초 · 처치 %d · 피해 %.0f\n무기: %s\n아이템: %s\n영구 재화 +%d" % [
		title, RunState.wave, RunState.completed_waves, RunState.level, record.seconds, record.kills,
		total_damage, ", ".join(weapons) if not weapons.is_empty() else "없음",
		", ".join(items) if not items.is_empty() else "없음", MetaProgress.account.settled[run_id]]
	var unlocked: Array[String] = []
	if MetaProgress.account.difficulty > before_difficulty:
		unlocked.append("새 난이도 해금")
	if MetaProgress.account.mastery.size() > before_masteries:
		unlocked.append("마스터리 보상")
	if MetaProgress.account.achievements.size() > before_achievements:
		unlocked.append("업적 달성")
	if not unlocked.is_empty():
		label.text += "\n" + " · ".join(unlocked)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pending_result_banner = clear_presenting
	result_panel.visible = not clear_presenting
	get_tree().paused = true

func _reset_actions(title: String) -> void:
	screen_revision += 1
	action_back = Callable()
	for container in [actions, action_footer]:
		for child in container.get_children():
			container.remove_child(child)
			child.queue_free()
	action_panel.theme_type_variation = &"ArtWarning" if title.contains("실패") or title.contains("포기") else &"ArtInfo"
	action_title.text = "%s · 재화 %d" % [title, RunState.currency]
	action_scroll.set_deferred("scroll_vertical", 0)
	action_panel.show()

func _layout_action_panel() -> void:
	var available := get_viewport_rect()
	if OS.has_feature("mobile"):
		var safe_pixels := Rect2(DisplayServer.get_display_safe_area())
		if safe_pixels.has_area():
			var safe := get_viewport().get_screen_transform().affine_inverse() * safe_pixels
			if available.intersects(safe):
				available = available.intersection(safe)
	available = available.grow(-24)
	action_panel.size = Vector2(minf(672, available.size.x), minf(1000, available.size.y))
	action_panel.position = available.get_center() - action_panel.size * 0.5


func _button(title: String, callback: Callable, enabled := true, container: Container = null) -> Button:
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
	button.custom_minimum_size = Vector2(88, 88)
	button.clip_text = true
	button.disabled = not enabled
	if enabled and container == null and title in ["뒤로", "취소", "계속하기"]:
		action_back = callback
	var revision := screen_revision
	button.pressed.connect(func():
		if revision == screen_revision:
			callback.call())
	if container == null:
		container = action_footer if title in ["뒤로", "취소", "계속하기", "다음 웨이브", "저장 재시도"] or title.begins_with("새로고침") else actions
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	container.add_child(button)
	return button

func _choice_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	actions.add_child(grid)
	return grid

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
	_reset_actions("Lv.%d 강화 · 남은 선택 %d" % [RunState.choices.front(), RunState.choices.size()])
	var grid := _choice_grid()
	for i in growth.options.size():
		var option: Dictionary = growth.options[i]
		var current := player.combat.stats.value(option.stat)
		var effective := player.combat.stats.effective_increase(option.stat, option.value)
		var choice := _button("%s · %d등급\n%.2f → %.2f" % [WaveGrowth.NAMES[option.stat], option.tier + 1, current, current + effective], func():
			if growth.choose(player, i):
				if _save("growth"):
					_show_growth(), true, grid)
		choice.icon = Art04.stat_icon(option.stat)
		choice.expand_icon = true
		choice.add_theme_constant_override("icon_max_width", 40)
	_button("새로고침 · %d" % growth.cost(), func():
		if growth.refresh():
			if _save("growth"):
				_show_growth(), RunState.currency >= growth.cost())

func _show_shop() -> void:
	_reset_actions("웨이브 %d 상점" % RunState.wave)
	var next_wave := RunState.wave + 1
	var basic: int = [90, 85, 75, 65][mini(3, (next_wave - 1) / 5)]
	_detail_line("다음 웨이브 · 기본 속성 %d%% / 빛·어둠 %d%%" % [basic, 100 - basic])
	var grid := _choice_grid()
	for i in 4:
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.custom_minimum_size.x = 260
		grid.add_child(cell)
		var offer := shop.offers[i]
		if offer.is_empty():
			_button("빈 슬롯", func(): pass, false, cell)
			continue
		var item_name: String = offer.data.display_name + " " + str(offer.data.tier) if offer.category == 0 else shop.items[offer.data].name
		_button(item_name + " 상세", func():
			_reset_actions(item_name)
			_detail_line("가격 %d · 보유 %d" % [offer.price, RunState.currency])
			if offer.category == 0:
				_detail_line("피해 %.2f · 사거리 %.0f" % [offer.data.damage, offer.data.range])
				actions.add_child(Art05.weapon_type(offer.data))
			else:
				_detail_line("최대 중첩 %d" % shop.items[offer.data].limit)
			_button("뒤로", _show_shop), true, cell)
		var purchase := _button("%s · %d" % [item_name, offer.price], func():
			if shop.buy(i):
				_shop_changed(&"purchase"), shop.can_buy(offer), cell)
		Art04.button(purchase, 17, &"PositiveButton")
		var offer_tier: int = offer.data.tier if offer.category == 0 else shop.items[offer.data].tier
		var rarity := Art04.rarity_frame(offer_tier)
		if offer.category == 0:
			var image := Art04.texture(offer.data.display_icon())
			rarity.add_child(image)
			image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			image.offset_left = 12
			image.offset_right = -12
			image.offset_top = 12
			image.offset_bottom = -12
		cell.add_child(rarity)
		cell.move_child(rarity, 0)
		if offer.category == 0:
			cell.add_child(Art05.weapon_type(offer.data))
		if offer.category == 1 and shop.banish_left > 0:
			_button("제거 · 남은 %d회" % shop.banish_left, func():
				_reset_actions("같은 아이템을 이번 게임 상점에서 모두 제거합니다")
				_button("제거 확정", func():
					if shop.banish(i):
						_shop_changed(&"banish"))
				_button("취소", _show_shop), true, cell)
		_button("잠금 해제" if offer.locked else "잠금", func():
			shop.toggle_lock(i)
			_shop_changed(&"lock"), true, cell)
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
					_reset_actions("합성 확인")
					_detail_line("%s %d등급 두 개 → %d등급 하나" % [slot.data.display_name, slot.data.tier, slot.data.tier + 1])
					_button("합성 확정", func():
						if shop.merge(i, j):
							_shop_changed(&"merge")
						else:
							_show_shop())
					_button("취소", _show_shop))
		for recipe: Dictionary in slot.data.evolution_recipes:
			_button("%d번 무기 진화" % (i + 1), func():
				_reset_actions("진화 확인")
				var evolved := ContentRegistry.get_weapon(StringName(recipe.get("result", "")))
				var materials: Array[String] = []
				for item in recipe.get("consume", {}):
					materials.append("%s ×%d" % [shop.items.get(StringName(item), {}).get("name", str(item)), recipe.consume[item]])
				_detail_line("%s → %s · 비용 %d" % [slot.data.display_name,
					evolved.display_name if evolved else "진화 무기", recipe.get("cost", 0)])
				if not materials.is_empty():
					_detail_line("소비 아이템: " + ", ".join(materials))
				_button("진화 확정", func():
					if shop.evolve(i, recipe):
						_shop_changed(&"evolve")
					else:
						_show_shop())
				_button("취소", _show_shop))
	_button("다음 웨이브", func():
		_reset_actions("다음 웨이브를 시작할까요?")
		_button("시작", func():
			RunState.wave += 1
			_prepare())
		_button("취소", _show_shop))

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

func _track_menu_time() -> void:
	if not menu_paused and not save_failed and not clear_presenting and phase in [Phase.GROWTH, Phase.SHOP]:
		RunState.elapsed += $UI.get_process_delta_time()

func _show_pause() -> void:
	if save_failed or clear_presenting or phase == Phase.RESULT:
		return
	joystick.reset_input()
	get_tree().paused = true
	menu_paused = true
	_reset_actions("일시정지")
	_button("계속하기", _resume_screen)
	_button("환경 설정", func():
		_reset_actions("환경 설정")
		MobileOptions.populate(actions)
		_button("뒤로", _show_pause))
	_button("전투 상세 정보", _show_details.bind(0))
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

func _show_details(tab: int) -> void:
	_reset_actions("전투 상세 정보")
	var tabs := _choice_grid()
	var titles := ["능력치", "무기", "아이템", "속성 및 상성", "무기 특성 세트"]
	for i in titles.size():
		_button(titles[i], _show_details.bind(i), i != tab, tabs)
	match tab:
		0:
			for i in WaveGrowth.NAMES.size():
				_detail_line("%s · %.2f" % [WaveGrowth.NAMES[i], player.combat.stats.value(i)])
		1:
			for slot in player.weapon_system.slots:
				var snapshot: AttackSnapshot = player.weapon_system._snapshot(slot.data)
				_detail_line("%s · %d등급 · 피해 %.2f · 간격 %.2f초 · 사거리 %.0f · 치명 %.1f%%" % [
					slot.data.display_name, slot.data.tier, snapshot.base_damage,
					player.combat.stats.attack_interval(1.0 / maxf(slot.data.fire_rate, 0.01), slot.data.minimum_interval),
					player.weapon_system._range(slot.data), snapshot.crit_chance])
				actions.add_child(Art05.weapon_type(slot.data))
		2:
			for id in shop.owned:
				if shop.owned[id] > 0:
					_detail_line("%s × %d" % [shop.items[id].name, shop.owned[id]])
					for stat in shop.items[id].get("stats", {}):
						_detail_line("%s: 개당 %+.2f" % [WaveGrowth.NAMES[int(stat)], shop.items[id].stats[stat]])
		3:
			var names := ["물", "화염", "땅", "바람", "빛", "어둠", "신"]
			var element := int(player.combat.element) - 1
			_detail_line("캐릭터 속성 · " + names[element])
			for i in names.size():
				_detail_line("%s · 공격 %d%% / 방어 %d%%" % [names[i], CombatElements.MATCHUPS[element][i], CombatElements.MATCHUPS[i][element]])
		4:
			var counts := {}
			for slot in player.weapon_system.slots:
				for id in slot.data.traits:
					counts[id] = counts.get(id, 0) + 1
			for id in counts:
				_detail_line("특성 %s · %d개" % [id, counts[id]])
	_button("뒤로", _show_pause)

func _detail_line(value: String) -> void:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", Color("#53263c"))
	actions.add_child(label)

func _resume_screen() -> void:
	menu_paused = false
	action_panel.hide()
	match phase:
		Phase.GROWTH:
			_show_growth()
		Phase.SHOP:
			_show_shop()
		_:
			get_tree().paused = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_instance_valid(action_panel):
		if action_panel.visible and action_back.is_valid():
			action_back.call()
		elif not menu_paused:
			_show_pause()
		return
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] and is_instance_valid(actions) and phase in [Phase.READY, Phase.FIGHT] and not menu_paused:
		_show_pause()

func _draw_threats() -> void:
	if phase != Phase.FIGHT:
		return
	for target in CombatGrid.membership:
		var enemy := target as Enemy
		if is_instance_valid(enemy) and enemy.health > 0:
			_draw_threat(enemy.position, enemy.ai.state == EnemyAI.State.TELEGRAPH)
	for order in wave_director.pending:
		_draw_threat(order.point, true)
	for projectile in get_tree().get_nodes_in_group("combat_projectiles"):
		if projectile is EnemyProjectile and not projectile.is_queued_for_deletion():
			_draw_threat(projectile.position, true)

func _draw_threat(point: Vector2, warning: bool) -> void:
	var delta := (point - camera.position) * 1.5
	if Rect2(-Vector2.ONE * 360, Vector2.ONE * 720).has_point(delta):
		return
	var direction := delta.normalized()
	var position := Vector2.ONE * 360 + delta * (336.0 / maxf(absf(delta.x), absf(delta.y)))
	var tail := position - direction * 16.0
	var side := direction.orthogonal() * 7.0
	var color := Color.ORANGE if warning else Color.SALMON
	threat_overlay.draw_colored_polygon(PackedVector2Array([position, tail + side, tail - side]), color)

func _record_stat_change() -> void:
	if RunState.active and not restoring_checkpoint and phase != Phase.SHOP:
		RunState.track_stats(player)

func _exit_tree() -> void:
	get_tree().quit_on_go_back = previous_quit_on_back
	for pickup in pending_pickups:
		if is_instance_valid(pickup) and not pickup.is_inside_tree():
			pickup.free()
	pending_pickups.clear()


func _show_impact(attack: AttackSnapshot, target: Node, damage: float, critical: bool, immune: bool) -> void:
	if target == player and damage > 0:
		if MetaProgress.settings.get("shake", true):
			shake_time = 0.16 * float(MetaProgress.settings.get("effects", 100)) / 100.0
		if MetaProgress.settings.get("flash", true):
			var flash := ColorRect.new()
			flash.position = Vector2(0, 200)
			flash.size = Vector2(720, 720)
			flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
			flash.color = Color(1, 0.2, 0.22, 0.2 * float(MetaProgress.settings.get("effects", 100)) / 100.0)
			$UI.add_child(flash)
			$UI.move_child(flash, wave_banner.get_index())
			var fade := flash.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
			fade.tween_property(flash, "modulate:a", 0.0, 0.18)
			fade.tween_callback(flash.queue_free)
	if immune:
		_show_combat_number(target, "면역", Color.SKY_BLUE)
	elif damage > 0:
		var matchup: float = CombatElements.multiplier(attack.element, target.combat.element)
		var color := Color.GOLD if matchup > 1.0 else (Color.LIGHT_STEEL_BLUE if matchup < 1.0 else Color.WHITE)
		var prefix := ("치명 " if critical else "") + ("▲ " if matchup > 1.0 else ("▼ " if matchup < 1.0 else ""))
		_show_combat_number(target, prefix + str(roundi(damage)), color)

func _show_combat_number(target: Node, value: String, color: Color) -> void:
	if not MetaProgress.settings.get("damage_numbers", true):
		return
	var label := Label.new()
	label.text = value
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	label.position = target.position - Vector2(12, 36)
	attach_combat_node(label)
	var fade := label.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP).set_parallel()
	fade.tween_property(label, "modulate:a", 0.0, 0.6)
	fade.tween_property(label, "position:y", label.position.y - 32, 0.6)
	fade.chain().tween_callback(label.queue_free)
