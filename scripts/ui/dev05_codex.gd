extends Control
## DEV 05 first pass: read-only system help. No progression writes.
const ELEMENT_NAMES := ["물", "화염", "땅", "바람", "빛", "어둠", "신"]
const STATUS_NAMES := ["화상", "독", "빙결", "둔화", "기절", "취약", "약화", "보호막", "재생", "가속"]
const STAT_NAMES := ["최대 생명력", "생명력 재생", "생명력 흡수", "전체 피해량", "근접 공격력", "원거리 공격력", "속성 공격력", "공격속도", "치명타 확률", "사거리", "방어력", "회피", "이동속도", "행운", "수확", "공학"]
const STATS := ["res://assets/ui/art02/st01_max_health.png", "res://assets/ui/art02/st02_health_regen.png", "res://assets/ui/art02/st03_life_steal.png", "res://assets/ui/art02/st04_damage.png", "res://assets/ui/art02/st05_melee_damage.png", "res://assets/ui/art02/st06_ranged_damage.png", "res://assets/ui/art02/st07_elemental_damage.png", "res://assets/ui/art02/st08_attack_speed.png", "res://assets/ui/art02/st09_crit_chance.png", "res://assets/ui/art02/st10_range.png", "res://assets/ui/art02/st11_armor.png", "res://assets/ui/art02/st12_dodge.png", "res://assets/ui/art02/st13_move_speed.png", "res://assets/ui/art02/st14_luck.png", "res://assets/ui/art02/st15_harvesting.png", "res://assets/ui/art02/st16_engineering.png"]
var content: VBoxContainer

func _ready() -> void:
	get_tree().paused = false
	var background := Art04.panel_background(self, &"ArtContent")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	margin.add_child(root)
	var back := Button.new()
	back.text = "메인 메뉴"
	Art04.button(back, 9)
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn"))
	root.add_child(back)
	var title := _label("콘텐츠 도감", 40)
	root.add_child(title)
	var tabs := GridContainer.new()
	tabs.columns = 2
	root.add_child(tabs)
	for i in range(5):
		var button := Button.new()
		button.text = ["속성 상성", "능력치", "상태 효과", "공격 유형", "콘텐츠"][i]
		button.custom_minimum_size = Vector2(0, 88)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_show_section.bind(i))
		tabs.add_child(button)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	scroll.add_child(content)
	_show_section(0)

func _label(value: String, font_size: int = 26) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("#53263c"))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _show_section(index: int) -> void:
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	match index:
		0:
			content.add_child(_label("행: 공격 / 열: 방어 · 단위 %", 22))
			var table := GridContainer.new()
			table.columns = 8
			table.add_theme_constant_override("h_separation", 2)
			table.add_theme_constant_override("v_separation", 6)
			content.add_child(table)
			_cell(table, "공격")
			for name in ELEMENT_NAMES:
				_cell(table, name)
			for row in range(7):
				_cell(table, ELEMENT_NAMES[row])
				for col in range(7):
					_cell(table, str(CombatElements.MATCHUPS[row][col]))
			content.add_child(_label("유리 150% · 보통 100% · 불리 75%", 22))
		1:
			for i in STAT_NAMES.size():
				_icon_row(STATS[i], "ST%02d · %s" % [i + 1, STAT_NAMES[i]])
		2:
			for i in STATUS_NAMES.size():
				_icon_row(Art05.STATUS[i], "SE%02d · %s" % [i + 1, STATUS_NAMES[i]])
		3:
			for i in Art05.ATTACK_NAMES.size():
				_icon_row(Art05.ATTACK[i], "WT%02d · %s" % [i + 1, Art05.ATTACK_NAMES[i]])
		4:
			var search := LineEdit.new()
			search.placeholder_text = "이름 검색"
			search.custom_minimum_size.y = 88
			content.add_child(search)
			var category := OptionButton.new()
			for title in ["전체", "캐릭터", "무기", "몬스터", "아이템"]:
				category.add_item(title)
			category.custom_minimum_size.y = 88
			content.add_child(category)
			var element := OptionButton.new()
			element.add_item("모든 속성")
			for title in ELEMENT_NAMES:
				element.add_item(title)
			element.custom_minimum_size.y = 88
			content.add_child(element)
			var catalog := VBoxContainer.new()
			content.add_child(catalog)
			var redraw := func(): _catalog(search.text, category.selected, element.selected, catalog)
			search.text_changed.connect(func(_query): redraw.call())
			category.item_selected.connect(func(_index): redraw.call())
			element.item_selected.connect(func(_index): redraw.call())
			redraw.call()

func _catalog(query: String, category: int, element: int, list: VBoxContainer) -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	if category in [0, 1]:
		for character: CharacterData in ContentRegistry.characters.values():
			if not character.display_name.containsn(query) or not MetaProgress.is_character_unlocked(character.id):
				continue
			if element == 0 or character.element == element:
				list.add_child(_label("%s · HP %.0f · 이동속도 %.0f" % [character.display_name, character.max_health, character.move_speed]))
	if category in [0, 2]:
		for weapon: WeaponData in ContentRegistry.weapons.values():
			if (weapon.unlock_goals.is_empty() or MetaProgress.account.weapons.has(str(weapon.id))) and weapon.display_name.containsn(query) and (element == 0 or weapon.element == element):
				list.add_child(_label("%s · %d등급 · 피해 %.2f" % [weapon.display_name, weapon.tier, weapon.damage]))
				list.add_child(Art05.weapon_type(weapon))
	if category in [0, 3]:
		for enemy: EnemyData in ContentRegistry.enemies.values():
			if enemy.display_name.containsn(query) and (element == 0 or enemy.element == element):
				list.add_child(_label("%s · HP %.0f · 접촉 피해 %.2f" % [enemy.display_name, enemy.max_health, enemy.contact_damage]))
	if category in [0, 4] and element == 0:
		for goal: AccountGoal in ContentRegistry.account_goals.values():
			if goal.kind == AccountGoal.Kind.ITEM and MetaProgress.account.items.has(str(goal.id)):
				var item: Dictionary = goal.item_definition
				if str(item.name).containsn(query):
					list.add_child(_label("%s · %d등급 · 최대 중첩 %d" % [item.name, item.tier, item.limit]))

func _cell(table: GridContainer, value: String) -> void:
	var cell := _label(value, 20)
	cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cell.custom_minimum_size = Vector2(0, 40)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table.add_child(cell)

func _icon_row(path: String, value: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var icon := Art04.texture(load(path) as Texture2D)
	icon.custom_minimum_size = Vector2(64, 64)
	row.add_child(icon)
	var label := _label(value)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)
	content.add_child(row)
