class_name Art05
extends RefCounted

const STATUS := [
	"res://assets/ui/art05/status/se01_burn.png",
	"res://assets/ui/art05/status/se02_poison.png",
	"res://assets/ui/art05/status/se03_freeze.png",
	"res://assets/ui/art05/status/se04_slow.png",
	"res://assets/ui/art05/status/se05_stun.png",
	"res://assets/ui/art05/status/se06_vulnerable.png",
	"res://assets/ui/art05/status/se07_weaken.png",
	"res://assets/ui/art05/status/se08_barrier.png",
	"res://assets/ui/art05/status/se09_regen.png",
	"res://assets/ui/art05/status/se10_haste.png",
]
const ATTACK := [
	"res://assets/ui/art05/attack_types/wt01_melee.png",
	"res://assets/ui/art05/attack_types/wt02_projectile.png",
	"res://assets/ui/art05/attack_types/wt03_area.png",
	"res://assets/ui/art05/attack_types/wt04_chain.png",
	"res://assets/ui/art05/attack_types/wt05_rotation.png",
	"res://assets/ui/art05/attack_types/wt06_explosion.png",
	"res://assets/ui/art05/attack_types/wt07_deploy.png",
	"res://assets/ui/art05/attack_types/wt08_summon.png",
]
const ATTACK_NAMES := ["근접", "투사체", "범위", "연쇄", "회전", "폭발", "설치", "소환"]

static var textures: Dictionary = {}

static func _icon(path: String) -> Texture2D:
	if not textures.has(path):
		textures[path] = load(path)
	return textures[path]

static func weapon_type(data: WeaponData) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var portrait := data.display_icon()
	if portrait:
		var weapon_icon := Art04.texture(portrait)
		weapon_icon.custom_minimum_size = Vector2(44, 44)
		row.add_child(weapon_icon)
	var icon := Art04.texture(_icon(ATTACK[data.attack_type]))
	icon.custom_minimum_size = Vector2(32, 32)
	row.add_child(icon)
	var label := Label.new()
	label.text = ATTACK_NAMES[data.attack_type]
	label.add_theme_color_override("font_color", Color("#53263c"))
	row.add_child(label)
	return row

static func draw_status(actor: Node2D, entries: Array[Dictionary], top: float) -> void:
	if entries.is_empty():
		return
	var grouped := {}
	for entry in entries:
		if entry.left <= 0:
			continue
		var kind: int = entry.kind
		if not grouped.has(kind):
			grouped[kind] = Vector2.ZERO
		var display: Vector2 = grouped[kind]
		grouped[kind] = Vector2(maxf(display.x, entry.left), display.y + 1)
	var kinds := grouped.keys()
	kinds.sort()
	var font := ThemeDB.fallback_font
	for i in kinds.size():
		var kind: int = kinds[i]
		var count := mini(5, kinds.size() - (i / 5) * 5)
		var point := Vector2((i % 5 - (count - 1) * 0.5) * 38 - 19, top - (i / 5) * 40)
		var display: Vector2 = grouped[kind]
		actor.draw_rect(Rect2(point, Vector2(38, 38)), Color("#302037e8"))
		actor.draw_texture_rect(_icon(STATUS[kind]), Rect2(point + Vector2(7, 0), Vector2(24, 24)), false)
		var time := "%.1fs" % (ceilf(display.x * 10) / 10)
		actor.draw_string(font, point + Vector2(2, 35), time, HORIZONTAL_ALIGNMENT_CENTER, 34, 11)
		if display.y > 1:
			var stacks := str(int(display.y))
			var badge := point + Vector2(29, 8)
			actor.draw_circle(badge, 7, Color("#613256"))
			actor.draw_string(font, badge + Vector2(-6, 4), stacks, HORIZONTAL_ALIGNMENT_CENTER, 12, 11)
