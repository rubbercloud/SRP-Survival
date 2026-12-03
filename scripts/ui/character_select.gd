## Character select — lists every CharacterData from the registry as a card.
## Unlocked characters start a run; locked ones are disabled (buy in the shop).
extends Control

const MAIN_MENU := "res://scenes/ui/main_menu.tscn"
const GAME := "res://scenes/game/main.tscn"

@onready var grid: Container = $Cards
@onready var back_button: Button = $BackButton
@onready var currency_label: Label = $TopBar/Row/CurrencyLabel

func _ready() -> void:
	get_tree().paused = false
	back_button.pressed.connect(func(): get_tree().change_scene_to_file(MAIN_MENU))
	currency_label.text = "영구 재화: %d" % MetaProgress.currency
	Art04.button(back_button, 9)
	_populate()
	if RunState.retry_sortie:
		RunState.retry_sortie = false
		draft_weapon = RunState.starting_weapon
		draft_mode = RunState.difficulty
		draft_character = RunState.character_id
		_choose(draft_character)
		stage = 3
		_render_stage()

func _populate() -> void:
	for child in grid.get_children():
		child.queue_free()
	for character in ContentRegistry.characters.values():
		grid.add_child(_make_card(character))

func _make_card(character: CharacterData) -> Control:
	var unlocked := MetaProgress.is_character_unlocked(character.id)
	var card := PanelContainer.new()
	card.theme_type_variation = &"Card"
	card.custom_minimum_size = Vector2(200, 320)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)

	var name_l := Label.new()
	name_l.text = character.display_name
	name_l.add_theme_font_size_override("font_size", 30)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(name_l)

	var role_l := Label.new()
	role_l.text = ["물","화염","땅","바람","빛","어둠","신"][character.element - 1] + (" · 해금" if unlocked else " · 잠김")
	role_l.add_theme_font_size_override("font_size", 16)
	role_l.add_theme_color_override("font_color", Color(1, 0.69, 0.125))
	role_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(role_l)
	if character.id == &"sysadmin":
		var portrait := Art04.texture(preload("res://assets/characters/ch001/ch001_portrait.png"))
		portrait.custom_minimum_size = Vector2(0, 130)
		v.add_child(portrait)

	var stats := Label.new()
	stats.add_theme_font_size_override("font_size", 19)
	stats.add_theme_color_override("font_color", Color(0.58, 0.63, 0.72))
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var weapon := ContentRegistry.get_weapon(character.starting_weapon_id)
	var weapon_name := weapon.display_name if weapon != null else "—"
	stats.text = "HP %d   ·   SPD %d\n%s" % [
		int(character.max_health), int(character.move_speed), weapon_name]
	v.add_child(stats)

	var grow := Control.new()
	grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(grow)

	var btn := Button.new()
	if unlocked:
		btn.text = "선택"
		btn.theme_type_variation = &"PrimaryButton"
		btn.pressed.connect(func(): _choose(character.id))
	else:
		btn.text = "해금 · %d" % MetaProgress.character_price(character)
		btn.disabled = not MetaProgress.can_buy_character(character)
		btn.pressed.connect(func():
			if MetaProgress.buy_character(character):
				currency_label.text = "영구 재화: %d" % MetaProgress.currency
				_populate())
	Art04.button(btn, 11 if unlocked else 14)
	if not unlocked:
		var progress := ProgressBar.new()
		progress.max_value = 1
		progress.value = MetaProgress._goal_progress(character.unlock_goals, MetaProgress.account.records)
		Art04.bar(progress, Color("#d85c94"))
		v.add_child(progress)
	v.add_child(btn)
	return card

var draft_character: StringName
var draft_weapon: StringName
var draft_mode := 0
var draft_seals: Array = []
var stage := 0
var setup: PanelContainer
var stage_title: Label
var fields: VBoxContainer
const MODES := ["보통", "어려움", "전문가", "악몽", "지옥"]

func _choose(id: StringName) -> void:
	if draft_character != id:
		draft_weapon = &""
	draft_character = id
	draft_seals = MetaProgress.account.seal.duplicate()
	stage = 0
	setup = PanelContainer.new()
	setup.theme_type_variation = &"ArtInfo"
	add_child(setup)
	setup.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	setup.add_child(column)
	stage_title = Label.new()
	stage_title.add_theme_font_size_override("font_size", 40)
	stage_title.add_theme_color_override("font_color", Color("#53263c"))
	column.add_child(stage_title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	fields = VBoxContainer.new()
	fields.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(fields)
	var back := Button.new()
	back.text = "뒤로"
	Art04.button(back, 9)
	column.add_child(back)
	back.pressed.connect(func():
		if stage == 0:
			setup.queue_free()
		else:
			stage -= 1
			_render_stage())
	_render_stage()

func _eligible() -> Array[WeaponData]:
	var character := ContentRegistry.get_character(draft_character)
	if character == null:
		return []
	var ids := character.starting_weapons.duplicate()
	if ids.is_empty():
		ids.append(character.starting_weapon_id)
	var weapons: Array[WeaponData] = []
	for id in ids:
		var item := ContentRegistry.get_weapon(id)
		if item and item.tier == 1 and (item.unlock_goals.is_empty() or MetaProgress.account.weapons.has(str(id))) \
				and item.exclusive_character in [&"", draft_character]:
			weapons.append(item)
	if weapons.is_empty():
		var fallback := ContentRegistry.get_weapon(&"script")
		if fallback:
			weapons.append(fallback)
	return weapons

func _action(title: String, callback: Callable, enabled := true, icon: Texture2D = null) -> void:
	var button := Button.new()
	button.text = title
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.clip_text = true
	button.icon = icon
	button.expand_icon = true
	button.custom_minimum_size.y = 88
	button.add_theme_constant_override("icon_max_width", 48)
	button.disabled = not enabled
	button.pressed.connect(callback)
	fields.add_child(button)

func _render_stage() -> void:
	for old in fields.get_children():
		fields.remove_child(old)
		old.queue_free()
	stage_title.text = ["시작 무기 선택", "난이도 선택", "아이템 금지 설정", "최종 출전 확인"][stage]
	var snapshot := MetaProgress.snapshot()
	match stage:
		0:
			for weapon in _eligible():
				_action(("✓ " if weapon.id == draft_weapon else "") + weapon.display_name, func():
					draft_weapon = weapon.id
					_render_stage(), true, weapon.display_icon())
				fields.add_child(Art05.weapon_type(weapon))
				_note("피해 %.1f · 간격 %.2f초 · 사거리 %.0f · 치명 %.1f%%" % [weapon.damage, 1.0 / maxf(weapon.fire_rate, 0.01), weapon.range, weapon.crit_chance])
			_action("무기 확정", func():
				stage = 1
				_render_stage(), _eligible().any(func(weapon): return weapon.id == draft_weapon))
		1:
			for mode in 5:
				_action(("✓ " if draft_mode == mode else "") + MODES[mode], func():
					draft_mode = mode
					_render_stage(), mode <= snapshot.difficulty)
				var scaling: Array = WavePlan.DIFFICULTIES[mode]
				_note("체력 %.0f%% · 피해 %.0f%% · 생성 %.0f%% · 이동 %.0f%% · 보상 %.0f%%" % [
					scaling[0] * 100, scaling[1] * 100, scaling[2] * 100, scaling[3] * 100, MetaProgress.MODES[mode]])
				if mode > snapshot.difficulty:
					_note("해금 조건: %s 클리어" % MODES[mode - 1])
			_action("난이도 확정", func():
				stage = 2
				_render_stage(), draft_mode <= snapshot.difficulty)
		2:
			var count := Label.new()
			count.text = "사용 %d / %d" % [draft_seals.size(), snapshot.seal_limit]
			fields.add_child(count)
			var ids: Array = ["trial_vitality", "trial_luck"]
			for id in snapshot.items:
				if id not in ids:
					ids.append(id)
			var scroll := ScrollContainer.new()
			scroll.custom_minimum_size = Vector2(560, 320)
			fields.add_child(scroll)
			var list := GridContainer.new()
			list.columns = 3
			list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			scroll.add_child(list)
			var shop := WaveShop.new()
			shop.setup(null, 0)
			if snapshot.seal_limit == 0:
				_note("금지 한도는 영구 강화에서 해금할 수 있습니다.")
			for id in ids:
				var choice := CheckButton.new()
				choice.text = str(shop.items.get(StringName(id), {}).get("name", "미등록 아이템"))
				choice.disabled = snapshot.seal_limit == 0
				choice.clip_text = true
				choice.custom_minimum_size.y = 88
				choice.button_pressed = id in draft_seals
				choice.toggled.connect(func(selected):
					if selected and draft_seals.size() >= MetaProgress.snapshot().seal_limit:
						choice.set_pressed_no_signal(false)
						return
					if selected:
						draft_seals.append(id)
					else:
						draft_seals.erase(id)
					count.text = "사용 %d / %d" % [draft_seals.size(), MetaProgress.snapshot().seal_limit])
				list.add_child(choice)
			_action("확인", func():
				stage = 3
				_render_stage())
		3:
			var weapon := ContentRegistry.get_weapon(draft_weapon)
			var character := ContentRegistry.get_character(draft_character)
			_note("%s · %s" % [character.display_name, MODES[draft_mode]])
			if weapon:
				fields.add_child(Art05.weapon_type(weapon))
				_note(weapon.display_name + (" · 동일 속성 피해 +20%" if character.element == weapon.element else ""))
			_note("기본 HP %.0f · 이동 %.0f · 시작 재화 %d" % [
				character.max_health, character.move_speed, maxi(0, 20 + character.starting_currency_bonus)])
			var stats := CombatStats.new()
			stats.set_source(&"character", {CombatStats.Stat.MAX_HP: character.max_health - 20,
				CombatStats.Stat.MOVE: (character.move_speed / 200.0 - 1.0) * 100})
			var bonuses := {}
			for key in snapshot.stats:
				bonuses[int(key)] = snapshot.stats[key]
			stats.set_source(&"sortie", bonuses)
			for i in WaveGrowth.NAMES.size():
				_note("%s %.2f" % [WaveGrowth.NAMES[i], stats.value(i)])
			var item_shop := WaveShop.new()
			item_shop.setup(null, 0)
			for id in draft_seals:
				_note("금지 · " + str(item_shop.items.get(StringName(id), {}).get("name", "미등록 아이템")))
			_note("테스트용 콘텐츠의 수치는 정식 밸런스 확정 전입니다.")
			_action("출전", _confirm_sortie)

func _note(value: String) -> void:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", Color("#53263c"))
	fields.add_child(label)

func _confirm_sortie() -> void:
	var snapshot := MetaProgress.snapshot()
	if not MetaProgress.active.is_empty() or not MetaProgress.store.error.is_empty() or not MetaProgress.is_character_unlocked(draft_character) \
			or draft_mode > snapshot.difficulty or not _eligible().any(func(weapon): return weapon.id == draft_weapon) \
			or draft_seals.size() > snapshot.seal_limit or not MetaProgress.set_seal(draft_seals):
		stage_title.text = "출전 조건을 다시 확인하세요"
		return
	RunState.character_id = draft_character
	RunState.difficulty = draft_mode
	RunState.starting_weapon = draft_weapon
	get_tree().change_scene_to_file(GAME)
