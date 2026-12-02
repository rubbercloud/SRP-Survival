## Top-level run controller. Wires the player, wave director, input and UI
## together and drives the run loop (GDD §4).
extends Node2D

@onready var player: Player = $Player
@onready var wave_director: Node = $WaveDirector
@onready var joystick: Node = $UI/VirtualJoystick
@onready var hud: Node = $UI/HUD
@onready var level_up_panel: Control = $UI/LevelUpPanel
@onready var game_over_panel: Control = $UI/GameOverPanel

func _ready() -> void:
	randomize()
	# Pick character: whatever the menu selected, defaulting to Sysadmin.
	var character := ContentRegistry.get_character(RunState.character_id)
	if character == null:
		character = ContentRegistry.get_character(&"sysadmin")
	if character == null:
		push_error("[Main] No character found! ContentRegistry has %d characters. "
			% ContentRegistry.characters.size()
			+ "Check that data/characters/*.tres loaded.")
		return
	print("[Main] Starting run as '%s'. Player at %s." % [character.id, player.global_position])

	RunState.start_run(character.id)
	player.setup(character)
	player.died.connect(_on_player_died)

	# Make sure the player's camera is the active one (otherwise the view is
	# centered on the world origin and the player ends up off-screen).
	var cam := player.get_node_or_null("Camera2D")
	if cam != null:
		cam.make_current()

	RunState.leveled_up.connect(_on_level_up)
	RunState.run_ended.connect(_on_run_ended)

	if level_up_panel.has_signal("card_chosen"):
		level_up_panel.card_chosen.connect(_on_card_chosen)

	wave_director.start(player)
	level_up_panel.visible = false
	game_over_panel.visible = false

func _process(delta: float) -> void:
	if not RunState.active:
		return
	RunState.elapsed += delta
	# Feed input from the virtual joystick (mobile) or keyboard (desktop).
	player.input_direction = _read_input()
	_pull_nearby_xp()

func _read_input() -> Vector2:
	if joystick != null and joystick.has_method("get_direction"):
		var v: Vector2 = joystick.get_direction()
		if v != Vector2.ZERO:
			return v
	# Desktop fallback for testing.
	return Input.get_vector("move_left", "move_right", "move_up", "move_down")

## XP orbs inside the magnet radius start homing toward the player.
func _pull_nearby_xp() -> void:
	for orb in get_tree().get_nodes_in_group("xp"):
		if orb is XpPickup and not orb._attracted:
			if player.global_position.distance_to(orb.global_position) <= player.pickup_radius:
				orb.attract_to(player)

func _on_level_up(_new_level: int) -> void:
	# Pause and offer 3 run cards (Layer A).
	get_tree().paused = true
	level_up_panel.show_cards(_draft_cards(3))

func _draft_cards(n: int) -> Array[UpgradeData]:
	var pool := ContentRegistry.get_run_cards()
	pool.shuffle()
	return pool.slice(0, mini(n, pool.size()))

func _on_card_chosen(card: UpgradeData) -> void:
	RunState.add_card(card)
	UpgradeService.apply_run_card(player, card)
	level_up_panel.visible = false
	get_tree().paused = false

func _on_player_died() -> void:
	RunState.end_run()

func _on_run_ended(survived: float, earned: int) -> void:
	get_tree().paused = true
	if game_over_panel.has_method("show_result"):
		game_over_panel.show_result(survived, earned)
	game_over_panel.visible = true
