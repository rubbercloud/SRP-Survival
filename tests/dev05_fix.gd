extends Node

const GAME := preload("res://scenes/game/main.tscn")
var failures := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run")

func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)

func _run() -> void:
	var game = GAME.instantiate()
	get_tree().root.add_child(game)
	get_tree().current_scene = game
	game.ready_time = 0.0
	await get_tree().create_timer(0.65).timeout
	var director = game.wave_director
	check(not director.pending.is_empty(), "A real spawn telegraph is pending")
	var remaining: float = director.pending[0].due - director.clock if not director.pending.is_empty() else 0.0
	var clock: float = director.clock
	var enemy_count := CombatGrid.membership.size()
	game._show_pause()
	await get_tree().create_timer(0.9).timeout
	check(director.clock == clock and CombatGrid.membership.size() == enemy_count,
		"Telegraph and spawn remain frozen beyond the original due time")
	check(game.action_panel.can_process() and not game.player.can_process() and not director.can_process(),
		"Menu processes independently of the combat tree")
	check(game.action_title.get_parent() == game.action_scroll.get_parent() and
		game.action_footer.get_parent() == game.action_scroll.get_parent() and
		game.actions.get_parent() == game.action_scroll and game.action_panel.clip_contents,
		"Header and footer are fixed outside the clipped scrolling content")
	check(game.action_panel.get_rect().encloses(game.action_title.get_global_rect()) and
		game.action_panel.get_rect().encloses(game.action_footer.get_global_rect()),
		"Title and footer fit inside the panel")
	game._resume_screen()
	await get_tree().create_timer(remaining * 0.5).timeout
	check(CombatGrid.membership.size() == enemy_count, "Resume preserves remaining telegraph time")
	await get_tree().create_timer(remaining * 0.5 + 0.15).timeout
	check(CombatGrid.membership.size() > enemy_count, "Telegraph spawns after the remaining time")
	var enemies := get_tree().get_nodes_in_group("enemies")
	if not enemies.is_empty():
		var enemy := enemies[0] as Enemy
		var position := enemy.position
		game._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
		await get_tree().create_timer(0.2).timeout
		check(get_tree().paused and not enemy.can_process() and position == enemy.position,
			"Application deactivation freezes a spawned pooled enemy")
		game._show_details(0)
		check(get_tree().paused and game.action_panel.can_process(), "Details retain the combat pause")
	game._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	check(get_tree().paused and game.action_title.text.begins_with("일시정지"), "Back first closes details")
	game._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not get_tree().paused, "Back from pause resumes combat")
	game._prepare()
	game._show_pause()
	var ready_clock: float = game.ready_time
	await get_tree().create_timer(0.12).timeout
	check(game.ready_time == ready_clock, "Pause freezes the ready countdown")
	game._resume_screen()
	game.wave_director.stop()
	get_tree().paused = true
	game.phase = game.Phase.GROWTH
	RunState.add_xp(10)
	game._show_growth()
	await get_tree().process_frame
	check(game.action_scroll.visible and game.actions.get_child_count() > 0 and not game.player.can_process(),
		"Growth shows choices while combat is paused")
	game.phase = game.Phase.SHOP
	game.shop.open(1)
	game._show_shop()
	await get_tree().process_frame
	check(game.action_scroll.visible and game.action_footer.get_child_count() == 2 and not game.player.can_process(),
		"Shop shows content and fixed controls while combat is paused")
	check(game.ARENA_TEXTURE.get_size() == Vector2(1024, 1024) and
		Player.CH001_MOVE.get_size() == Vector2(1024, 256) and
		ContentRegistry.get_weapon(&"wp001").display_combat_sprite().get_size() == Vector2(256, 256),
		"All persistent combat texture references resolve")
	if failures == 0:
		print("DEV05 FIX PASS: telegraph, pooled enemy, focus, panel layout, textures")
	get_tree().quit(failures)
