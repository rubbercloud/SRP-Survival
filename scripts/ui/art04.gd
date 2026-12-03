class_name Art04
extends RefCounted

const ROOT := "res://assets/ui/art04/"
const CRYSTAL := preload("res://assets/ui/art04/currency/cu01_crystal.png")
const MEDAL := preload("res://assets/ui/art04/currency/cu02_medal.png")
const ICON_NAMES := ["start","continue","upgrade","codex","achievement","records","settings","home",
	"back","close","confirm","help","pause","lock","unlock","refresh","buy","sell","remove","ban","merge","evolve","search","filter"]
const RARITIES := ["common", "rare", "epic", "legendary"]

static func icon(index: int) -> Texture2D:
	return load(ROOT + "controls/ui%02d_%s.png" % [index, ICON_NAMES[index - 1]])

static func button(node: Button, index: int, style: StringName = &"Button") -> void:
	node.theme_type_variation = style
	node.icon = icon(index)
	node.expand_icon = true
	node.clip_contents = true
	node.clip_text = true
	node.add_theme_constant_override("h_separation", 8)
	node.add_theme_constant_override("icon_max_width", 38)
	node.custom_minimum_size = node.custom_minimum_size.max(Vector2(88, 88))

static func texture(image: Texture2D) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = image
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect

static func stat_icon(index: int) -> Texture2D:
	var paths := ["max_health", "health_regen", "life_steal", "damage", "melee_damage", "ranged_damage",
		"elemental_damage", "attack_speed", "crit_chance", "range", "armor", "dodge", "move_speed",
		"luck", "harvesting", "engineering"]
	return load("res://assets/ui/art02/st%02d_%s.png" % [index + 1, paths[index]])

static func rarity_texture(tier: int) -> Texture2D:
	var index := clampi(tier, 1, 4)
	return Art05._icon(ROOT + "rarity/rarity_%02d_%s.png" % [index, RARITIES[index - 1]])

static func rarity_frame(tier: int) -> TextureRect:
	var frame := texture(rarity_texture(tier))
	frame.custom_minimum_size = Vector2(78, 78)
	return frame

static func rarity(parent: Control, tier: int) -> void:
	var frame := rarity_frame(tier)
	parent.add_child(frame)
	frame.position = Vector2(5, 4)
	frame.size = Vector2(78, 78)

static func panel_background(parent: Node, style: StringName) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = style
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	parent.move_child(panel, 0)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return panel

static func bar(node: ProgressBar, color: Color) -> void:
	node.remove_theme_stylebox_override("background")
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(8)
	node.add_theme_stylebox_override("fill", style)

static func health_marker(canvas: Node2D, fraction: float, center: Vector2, width: float, color: Color) -> void:
	var position := center - Vector2(width * 0.5, 0)
	canvas.draw_rect(Rect2(position, Vector2(width, 5)), Color("#352331"))
	canvas.draw_rect(Rect2(position, Vector2(width * clampf(fraction, 0, 1), 5)), color)
