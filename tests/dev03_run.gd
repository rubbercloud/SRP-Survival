extends Node

const GAME := preload("res://scenes/game/main.tscn")
var failures := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("DEV 03: " + label)

func _run() -> void:
	var game = GAME.instantiate()
	get_tree().root.add_child(game)
	get_tree().current_scene = game
	game.set_physics_process(false)
	game.wave_director.set_physics_process(false)
	var total := [0,0,0,0,0]
	var max_to_19 := 0
	for w in range(1, 21):
		var row: Array = WavePlan.ROWS[w - 1]
		for i in 5:
			total[i] += row[i]
		for difficulty in 5:
			var counts := WavePlan.counts(w, difficulty)
			check(counts[0] + counts[1] + counts[2] == roundi((row[1]+row[2]+row[3])*WavePlan.DIFFICULTIES[difficulty][2]), "difficulty count")
			if difficulty == 0:
				check(counts == row.slice(1, 4), "normal tier counts")
		if w < 20:
			max_to_19 += row[1]*3 + row[2]*8 + row[3]*20 + row[4]*50
	check(total == [920,730,325,95,4] and max_to_19 == 6184, "wave totals")
	check(730+325*3+95*10+250 == 2905 and 730*3+325*8+95*20+250 == 6940, "drop totals")
	check(730+325*3+95*10+300 == 2955, "XP total")
	RunState.add_xp(26)
	check(RunState.choices == [2,3] and RunState.xp == 1, "multi-level overflow")
	RunState.carry = 6
	RunState.collect_currency(4)
	check(RunState.currency == 28 and RunState.carry == 2, "carry consumed once")
	game.growth.rng.seed = 27
	game.growth.draw_options(2)
	var seen := {}
	for option in game.growth.options:
		seen[option.stat] = true
		check(option.tier == 0, "early rarity")
	check(seen.size() == 4 and game.growth.refresh(), "unique choices and refresh")
	check(RunState.currency == 23 and game.growth.cost() == 7, "growth cost")
	check(game.growth.choose(game.player, 0) and RunState.choices == [3], "growth queue")
	check(WaveShop.price(0, 1, 19) == 23 and WaveShop.price(1, 1, 2) == 8, "shop price")
	var test_shop: WaveShop = game.shop
	test_shop.open(1)
	check(test_shop.offers[0].category == 0 and test_shop.offers[2].category == 1, "shop split")
	test_shop.toggle_lock(0)
	var locked: Dictionary = test_shop.offers[0].duplicate()
	test_shop.open(2)
	check(test_shop.offers[0] == locked, "locked price persists")
	RunState.currency = 100
	for i in 5:
		game.player.weapon_system.add_weapon(ContentRegistry.get_weapon(&"script"))
	test_shop.offers[0] = {"category": 0, "data": ContentRegistry.get_weapon(&"script"), "price": 12}
	check(test_shop.buy(0) and game.player.weapon_system.slots.size() == 6, "full slots instant merge")
	check(game.player.weapon_system.slots[0].data.tier == 2 and RunState.currency == 88, "merge price and tier")
	check(test_shop.sell(0,true) and RunState.currency == 94, "sale basis")
	var director = game.wave_director
	director.start(game.player, 5, 0, 8)
	director.clock = 19.99
	director.next_request = 100
	director._physics_process(0.01)
	check(director.pending.size() == 1 and director.pending[0].due == 22, "mid boss telegraph")
	director._physics_process(2)
	check(CombatGrid.membership.size() == 1, "mid boss spawned")
	game._cleanup(false)
	director.stop()
	for outcome in [&"boss_victory", &"survival_victory", &"defeat"]:
		RunState.start_run(&"sysadmin")
		RunState.wave = 20
		game.player.health = 0 if outcome == &"defeat" else 20
		game.phase = game.Phase.FIGHT
		if outcome != &"survival_victory":
			game._final_boss_died()
		game._time_expired()
		game._resolve_outcome()
		check(RunState.result == outcome, "terminal ordering " + outcome)
		check(RunState.result_currency == (20 if outcome == &"defeat" else 125), "terminal reward")
	get_tree().paused = false
	if failures == 0:
		print("DEV 03 PASS: wave data, economy, growth, shop, midboss, result priority")
	get_tree().quit.call_deferred(1 if failures else 0)
