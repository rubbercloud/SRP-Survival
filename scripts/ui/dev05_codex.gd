extends Control
## DEV 05 first pass: read-only system help. No progression writes.
const ELEMENT_NAMES := ["물", "화염", "땅", "바람", "빛", "어둠", "신"]
const STATUS_NAMES := ["화상", "독", "빙결", "둔화", "기절", "취약", "약화", "보호막", "재생", "가속"]
const STAT_NAMES := ["최대 생명력", "생명력 재생", "생명력 흡수", "전체 피해량", "근접 공격력", "원거리 공격력", "속성 공격력", "공격속도", "치명타 확률", "사거리", "방어력", "회피", "이동속도", "행운", "수확", "공학"]
const STATS := ["res://assets/ui/art02/st01_max_health.png", "res://assets/ui/art02/st02_health_regen.png", "res://assets/ui/art02/st03_life_steal.png", "res://assets/ui/art02/st04_damage.png", "res://assets/ui/art02/st05_melee_damage.png", "res://assets/ui/art02/st06_ranged_damage.png", "res://assets/ui/art02/st07_elemental_damage.png", "res://assets/ui/art02/st08_attack_speed.png", "res://assets/ui/art02/st09_crit_chance.png", "res://assets/ui/art02/st10_range.png", "res://assets/ui/art02/st11_armor.png", "res://assets/ui/art02/st12_dodge.png", "res://assets/ui/art02/st13_move_speed.png", "res://assets/ui/art02/st14_luck.png", "res://assets/ui/art02/st15_harvesting.png", "res://assets/ui/art02/st16_engineering.png"]
const STAT_HELP := ["받을 수 있는 피해의 누적 한도", "일정 간격으로 생명력 회복", "피해를 줄 때 확률적으로 회복",
	"공격 피해에 전체 배율 적용", "근접 계수를 사용하는 공격 강화", "원거리 계수를 사용하는 공격 강화",
	"속성 계수를 사용하는 공격 강화", "공격 사이의 간격 단축", "치명타가 발생할 확률",
	"공격이 닿는 거리", "받는 피해 감소", "피해를 회피할 확률", "전장 내 이동 속도",
	"드롭 확률 및 상점 상품의 등급 가중치에 반영", "웨이브 종료 보상에 반영", "설치형·소환형 공격 강화"]
const STATUS_HELP := ["시간에 따라 화염 피해", "시간에 따라 독 피해", "동작 제한", "이동 속도 감소", "동작 제한",
	"받는 피해 증가", "가하는 피해 감소", "먼저 피해를 흡수", "시간에 따라 회복", "이동 속도 증가"]
const ATTACK_HELP := ["근거리 적 타격", "발사체가 닿는 적 타격", "지정 영역 타격", "다른 적에게 연속 전이",
	"주변 적을 주기적으로 타격", "중심 주변에 폭발 피해", "장치가 독립적으로 공격", "소환수가 독립적으로 공격"]
const TRAITS := ["공격속도", "근접 공격력", "치명타", "원거리 공격력", "속성 공격력", "공학",
	"방어력·최대 생명력", "재생·흡수", "행운", "수확"]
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
	for i in range(6):
		var button := Button.new()
		button.text = ["속성 상성", "능력치", "상태 효과", "공격 유형", "콘텐츠", "무기 특성"][i]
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
	_show_section(4)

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
			for i in ELEMENT_NAMES.size():
				_element_cell(table, i)
			for row in range(7):
				_element_cell(table, row)
				for col in range(7):
					var multiplier: int = CombatElements.MATCHUPS[row][col]
					var cell := _cell(table, str(multiplier))
					cell.add_theme_color_override("font_color", Color("#1b7250") if multiplier > 100 else (Color("#9b303b") if multiplier < 100 else Color("#53263c")))
			content.add_child(_label("유리 150% · 보통 100% · 불리 75%", 22))
		1:
			for i in STAT_NAMES.size():
				_icon_row(STATS[i], STAT_NAMES[i] + "\n" + STAT_HELP[i])
		2:
			for i in STATUS_NAMES.size():
				_icon_row(Art05.STATUS[i], STATUS_NAMES[i] + "\n" + STATUS_HELP[i])
		3:
			for i in Art05.ATTACK_NAMES.size():
				_icon_row(Art05.ATTACK[i], Art05.ATTACK_NAMES[i] + "\n" + ATTACK_HELP[i])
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
			var rarity := OptionButton.new()
			var ownership := OptionButton.new()
			var effect := OptionButton.new()
			for entry in ["모든 등급", "1등급", "2등급", "3등급", "4등급"]:
				rarity.add_item(entry)
			for entry in ["모든 해금 상태", "해금", "잠김"]:
				ownership.add_item(entry)
			effect.add_item("모든 공격 유형")
			for entry in Art05.ATTACK_NAMES:
				effect.add_item(entry)
			for filter in [rarity, ownership, effect]:
				filter.custom_minimum_size.y = 88
				content.add_child(filter)
			var catalog := VBoxContainer.new()
			content.add_child(catalog)
			var redraw := func(): _catalog(search.text.strip_edges(), category.selected, element.selected, rarity.selected, ownership.selected, effect.selected, catalog)
			search.text_changed.connect(func(_query): redraw.call())
			category.item_selected.connect(func(_index): redraw.call())
			for filter in [element, rarity, ownership, effect]:
				filter.item_selected.connect(func(_index): redraw.call())
			redraw.call()

		5:
			content.add_child(_label("같은 특성의 무기를 2개 이상 장착하면 세트 보너스가 적용됩니다."))
			for trait in TRAITS:
				content.add_child(_label(trait))

func _catalog(query: String, category: int, element: int, rarity: int, ownership: int, effect: int, list: VBoxContainer) -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	if category in [0, 1] and rarity == 0 and effect == 0:
		for character: CharacterData in ContentRegistry.characters.values():
			if not character.display_name.containsn(query) or not _ownership_matches(MetaProgress.is_character_unlocked(character.id), ownership):
				continue
			if element == 0 or character.element == element:
				list.add_child(_label("%s · HP %.0f · 이동속도 %.0f" % [character.display_name, character.max_health, character.move_speed]))
	if category in [0, 2]:
		for weapon: WeaponData in ContentRegistry.weapons.values():
			var unlocked: bool = weapon.unlock_goals.is_empty() or MetaProgress.account.weapons.has(str(weapon.id))
			if _ownership_matches(unlocked, ownership) and weapon.display_name.containsn(query) and (element == 0 or weapon.element == element) and (rarity == 0 or rarity == weapon.tier) and (effect == 0 or effect - 1 == weapon.attack_type):
				list.add_child(_label("%s · %d등급 · 피해 %.2f" % [weapon.display_name, weapon.tier, weapon.damage]))
				list.add_child(Art05.weapon_type(weapon))
	if category in [0, 3] and effect == 0 and ownership != 2:
		for enemy: EnemyData in ContentRegistry.enemies.values():
			if enemy.display_name.containsn(query) and (element == 0 or enemy.element == element) and (rarity == 0 or rarity == enemy.tier + 1):
				list.add_child(_label("%s · HP %.0f · 접촉 피해 %.2f" % [enemy.display_name, enemy.max_health, enemy.contact_damage]))
	if category in [0, 4] and element == 0 and effect == 0:
		var shop := WaveShop.new()
		shop.setup(null, 0)
		for id in shop.items:
			var item: Dictionary = shop.items[id]
			var unlocked: bool = not item.get("requires_unlock", false) or MetaProgress.account.items.has(str(id))
			if _ownership_matches(unlocked, ownership) and str(item.name).containsn(query) and (rarity == 0 or rarity == item.tier):
				list.add_child(_label("%s · %d등급 · 최대 중첩 %d" % [item.name, item.tier, item.limit]))
	if list.get_child_count() == 0:
		list.add_child(_label("조건에 맞는 항목이 없습니다."))

func _ownership_matches(unlocked: bool, filter: int) -> bool:
	return filter == 0 or (filter == 1 and unlocked) or (filter == 2 and not unlocked)

func _cell(table: GridContainer, value: String) -> Label:
	var cell := _label(value, 20)
	cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cell.custom_minimum_size = Vector2(0, 40)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table.add_child(cell)
	return cell

func _element_cell(table: GridContainer, index: int) -> void:
	var cell := Art04.texture(Art05._icon(preload("res://scripts/ui/hud.gd").ELEMENT_ICONS[index]))
	cell.custom_minimum_size = Vector2(32, 32)
	cell.tooltip_text = ELEMENT_NAMES[index]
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
