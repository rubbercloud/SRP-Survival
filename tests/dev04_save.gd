extends Node

const GAME := preload("res://scenes/game/main.tscn")
var failures := 0

func _ready() -> void:
	call_deferred("_run")

func check(result: bool, label: String) -> void:
	if not result:
		failures += 1
		push_error("DEV 04: " + label)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_process_fixture(args[0])
		return
	var root := "user://dev04_test_" + Crypto.new().generate_random_bytes(8).hex_encode() + "/"
	MetaProgress.store.directory = root
	MetaProgress.account = MetaProgress.defaults()
	MetaProgress.active.clear()
	MetaProgress.history.clear()
	MetaProgress.account.currency = 1350
	for i in 18:
		for level in 5:
			check(MetaProgress.purchase_level(i), "purchase every tier")
		check(not MetaProgress.purchase_level(i), "tier cap")
	check(MetaProgress.currency == 0 and MetaProgress.snapshot().banish == 5, "total cost")
	check(MetaProgress.refund() and MetaProgress.currency == 1350, "refund")
	var record := {"id":"test-run", "character":"sysadmin", "mode":0, "outcome":"survival_victory",
		"wave":20, "completed":20, "mid_bosses":3, "final_boss":false, "kills":100, "level":30}
	for mode in 5:
		record.mode = mode
		record.final_boss = false
		check(MetaProgress.reward(record) == [31,34,38,46,62][mode], "survival reward")
		record.final_boss = true
		check(MetaProgress.reward(record) == [36,39,45,54,72][mode], "boss reward")
	record.mode = 0
	record.final_boss = false
	check(MetaProgress.save_active({"id":"test-run"}), "active save")
	check(MetaProgress.store.write("pending_result", record), "journal persisted")
	MetaProgress.load_game()
	check(MetaProgress.currency == 1381 and MetaProgress.account.difficulty == 1, "startup settlement")
	check(MetaProgress.active.is_empty() and MetaProgress.history.size() == 1, "journal sealed")
	check(MetaProgress.store.write("pending_result", record), "simulated replay")
	check(MetaProgress.recover() and MetaProgress.currency == 1381 and MetaProgress.history.size() == 1, "idempotent settlement")
	var rng := RandomNumberGenerator.new()
	rng.seed = -9123456789012345678
	rng.randf()
	var state := LocalSave.rng_data(rng)
	check(MetaProgress.store.write("rng_test", state), "rng stored")
	var expected := rng.randi()
	LocalSave.restore_rng(rng, MetaProgress.store.read("rng_test"))
	check(rng.randi() == expected, "64-bit RNG replay")
	check(MetaProgress.store.write("backup_test", {"value": 1}), "backup first")
	check(MetaProgress.store.write("backup_test", {"value": 2}), "backup second")
	var broken := FileAccess.open(root + "backup_test.json", FileAccess.WRITE)
	broken.store_string("damaged")
	broken.close()
	check(MetaProgress.store.read("backup_test").value == 1, "corrupt primary backup")
	check(MetaProgress.store.write("settings", {"volume": 0.4}), "settings saved")
	check(MetaProgress.store.write("reset_journal", {"reset":true}), "reset interruption marker")
	MetaProgress.load_game()
	check(MetaProgress.currency == 0 and MetaProgress.history.is_empty() and MetaProgress.settings.volume == 0.4, "reset restart preserves settings")
	_check_run_resume()
	_check_settlement_interrupts()
	_check_future_version()
	_check_goals()
	_check_mastery_history()
	_check_final_records()
	_check_incompatible_ui()
	if failures == 0:
		print("DEV 04 PASS: 90 tiers, refund, reward table, settlement replay, RNG, backup, and reset")
	get_tree().quit.call_deferred(1 if failures else 0)

func _check_run_resume() -> void:
	var game = GAME.instantiate()
	get_tree().root.add_child(game)
	get_tree().current_scene = game
	game.set_physics_process(false)
	var run_id: String = game.run_id
	RunState.currency = 100
	game.phase = game.Phase.SHOP
	game.shop.open(2)
	game.shop.toggle_lock(0)
	var original_price: int = game.shop.offers[0].price
	var original_state: int = game.shop.rng.state
	game.player.health = 9.5
	game.shop.offers[2] = {"category": 1, "data": &"trial_vitality", "price": 8}
	check(game.shop.buy(2) and game.player.health == 11.5 and game.player.max_health == 22, "persistent passive HP")
	var balance: int = RunState.currency
	var before_weapon: WeaponData = game.player.weapon_system.weapon
	check(not game.shop.evolve(0, {"result": "script", "cost": balance + 1}), "evolution insufficient funds")
	check(not game.shop.evolve(0, {"result": "script", "items": {"trial_luck": 1}}), "evolution missing item")
	check(not game.shop.evolve(0, {"result": "missing"}), "evolution invalid reference")
	check(RunState.currency == balance and game.player.weapon_system.weapon == before_weapon, "failed evolution unchanged")
	var pickup_scene := preload("res://scenes/enemies/xp_pickup.tscn")
	var coin := CombatPool.acquire("currency", pickup_scene) as XpPickup
	coin.kind = "currency"
	coin.pooled = true
	coin.reset_for_spawn(3)
	game.add_child(coin)
	check(coin.drain() == 3 and coin.drain() == 0, "currency pickup consumed once")
	CombatPool.release("currency", coin)
	var reused := CombatPool.acquire("currency", pickup_scene) as XpPickup
	reused.pooled = false
	reused.reset_for_spawn(7)
	check(reused == coin and reused.drain() == 7, "currency pickup resets amount and consumed flag")
	check(game._save("shop"), "shop checkpoint")
	var original_offers := _offer_signature(game.shop.offers)
	var combat_snapshot := LocalSave.rng_data(CombatRng.rng)
	check(game.shop.refresh(), "advance shop RNG")
	var expected_shop := _offer_signature(game.shop.offers)
	check(LocalSave.rng_data(CombatRng.rng) == combat_snapshot, "shop independent of combat")
	RunState.add_xp(10)
	var growth_seed := LocalSave.rng_data(game.growth.rng)
	game.growth.draw_options(2)
	var expected_growth: Array = game.growth.options.duplicate(true)
	game.free()
	MetaProgress.load_game()
	MetaProgress.resume = true
	game = GAME.instantiate()
	get_tree().root.add_child(game)
	get_tree().current_scene = game
	game.set_physics_process(false)
	check(game.run_id == run_id and game.phase == game.Phase.SHOP, "resume shop phase")
	check(game.shop.offers[0].locked and game.shop.offers[0].price == original_price, "restore lock and price")
	check(game.shop.rng.state == original_state and game.player.health == 11.5 and game.player.max_health == 22, "restore RNG and HP without double apply")
	check(_offer_signature(game.shop.offers) == original_offers, "all restored offers")
	CombatRng.rng.randi()
	check(game.shop.refresh(), "shop refresh after restore")
	var actual_shop := _offer_signature(game.shop.offers)
	check(actual_shop == expected_shop, "next shop reproducible")
	check(RunState.currency == balance - game.shop.refresh_cost() + 2, "refresh charged once from saved balance")
	var currency_before := RunState.currency
	RunState.carry = 5
	RunState.collect_currency(3)
	check(game._save("shop"), "save collected currency")
	RunState.collect_currency(3)
	RunCheckpoint.restore(game, MetaProgress.active)
	check(RunState.currency == currency_before + 6 and RunState.carry == 2, "restore collected currency without replay")
	check(LocalSave.rng_data(game.growth.rng) == growth_seed, "shop independent of growth")
	var shop_snapshot := LocalSave.rng_data(game.shop.rng)
	combat_snapshot = LocalSave.rng_data(CombatRng.rng)
	game.growth.draw_options(2)
	check(LocalSave.rng_data(game.shop.rng) == shop_snapshot and LocalSave.rng_data(CombatRng.rng) == combat_snapshot, "growth independent of other streams")
	check(game.growth.options == expected_growth, "next growth reproducible")
	RunState.add_xp(10)
	check(game._save("growth"), "growth checkpoint")
	var growth_options: Array = game.growth.options.duplicate(true)
	var growth_state: int = game.growth.rng.state
	var growth_balance: int = RunState.currency
	var shop_state: int = game.shop.rng.state
	MetaProgress.store.before_replace = func(_name): return false
	check(game.growth.refresh() and not game._save("growth"), "failed growth refresh")
	check(game.growth.options == growth_options and game.growth.rng.state == growth_state and RunState.currency == growth_balance
		and game.shop.rng.state == shop_state, "failed growth refresh restores candidates, RNG and balance")
	MetaProgress.store.before_replace = Callable()
	check(game._save("shop"), "commit pre-evolution state")
	var before_refresh := _offer_signature(game.shop.offers)
	var refresh_state: int = game.shop.rng.state
	var refresh_balance: int = RunState.currency
	MetaProgress.store.before_replace = func(_name): return false
	check(game.shop.refresh() and not game._save("shop"), "failed refresh")
	check(_offer_signature(game.shop.offers) == before_refresh and game.shop.rng.state == refresh_state and RunState.currency == refresh_balance, "failed refresh restores RNG, offers and cost")
	MetaProgress.store.before_replace = Callable()
	var old_balance: int = RunState.currency
	MetaProgress.store.before_replace = func(_name): return false
	check(game.shop.evolve(0, {"result": "script", "cost": 3, "consume": {"trial_vitality": 1}}), "evolve candidate")
	var history_before: Array = MetaProgress.active.holdings_history.duplicate(true)
	check(not game._save("shop"), "evolve save fails")
	check(RunState.holdings_history == history_before, "rolled back build excluded from holdings")
	check(not game.player.weapon_system.weapon.evolved and RunState.currency == old_balance and game.shop.owned.trial_vitality == 1, "evolve transaction rolls back")
	MetaProgress.store.before_replace = Callable()
	check(MetaProgress.save_active(game.pending_save), "evolve retry commits once")
	game.free()
	MetaProgress.load_game()
	MetaProgress.resume = true
	game = GAME.instantiate()
	get_tree().root.add_child(game)
	get_tree().current_scene = game
	check(game.player.weapon_system.weapon.evolved and RunState.currency == old_balance - 3 and game.shop.owned.trial_vitality == 0, "evolution restores once")
	check(not RunState.current_holdings.has("item:trial_vitality") and not RunState.holdings_history.is_empty(), "committed build and history restored")
	game.free()
	get_tree().paused = false

func _check_settlement_interrupts() -> void:
	var record := {"id":"interrupted", "character":"sysadmin", "mode":0, "outcome":"defeat",
		"wave":20, "completed":19, "mid_bosses":3, "final_boss":true, "kills":3, "level":30}
	var balance: int = MetaProgress.currency
	var id: String = MetaProgress.active.id
	record.id = id
	var steps := [0]
	MetaProgress.store.before_replace = func(_name):
		steps[0] += 1
		return steps[0] < 2
	check(not MetaProgress.settle(record), "failure at atomic account/history replacement")
	check(MetaProgress.currency == balance and MetaProgress.active.id == id, "failed generation keeps account and run")
	MetaProgress.store.before_replace = Callable()
	MetaProgress.load_game()
	check(MetaProgress.currency == balance + 30 and MetaProgress.active.is_empty(), "journal replays after restart")
	var path: String = MetaProgress.store.directory + "progress_generation.json"
	var damaged := FileAccess.open(path, FileAccess.WRITE)
	damaged.store_string("{}")
	damaged.close()
	MetaProgress.load_game()
	check(MetaProgress.currency == balance + 30 and MetaProgress.active.is_empty(), "backup replays same coherent generation")
	check(MetaProgress.history.filter(func(entry): return entry.id == id).size() == 1, "single history after backup recovery")

func _check_future_version() -> void:
	var isolated := LocalSave.new()
	isolated.directory = MetaProgress.store.directory + "future/"
	check(isolated.write("settings", {"volume": 1}), "future test fixture")
	var path := isolated.directory + "settings.json"
	var newer := FileAccess.open(path, FileAccess.WRITE)
	var content := '{"schema_version":999,"payload":{}}'
	newer.store_string(content)
	newer.close()
	check(isolated.read("settings").is_empty() and not isolated.error.is_empty(), "future version detected")
	check(not isolated.write("settings", {}) and FileAccess.get_file_as_string(path) == content, "future version unchanged")

func _check_goals() -> void:
	var condition := {"children": [{"metric":"kills", "target":10},
		{"metric":"victory", "target":1, "scope":"run"}]}
	check(MetaProgress._goal_progress(condition, {"kills":10}, {"victory":0}) == 0.5, "compound partial progress")
	check(MetaProgress._goal_progress(condition, {"kills":10}, {"victory":1}) == 1.0, "compound complete")

func _process_fixture(operation: String) -> void:
	MetaProgress.store = LocalSave.new()
	MetaProgress.store.directory = "user://dev04_process_fixture/"
	MetaProgress.load_game()
	var data := {"id":"process-test", "character":"sysadmin", "mode":0, "outcome":"survival_victory",
		"wave":20, "completed":20, "mid_bosses":3, "final_boss":false, "kills":100, "level":30}
	match operation:
		"setup":
			check(MetaProgress.save_active({"id":"process-test"}), "process fixture")
		"before1", "after1", "before2", "after2":
			var count := [0]
			var step := int(operation.right(1))
			var interrupt := func(_name):
				count[0] += 1
				if count[0] == step:
					OS.kill(OS.get_process_id())
			if operation.begins_with("before"):
				MetaProgress.store.before_replace = func(name):
					interrupt.call(name)
					return true
			else:
				MetaProgress.store.after_replace = interrupt
			MetaProgress.settle(data)
			check(false, "fixture should have terminated")
		"verify_old":
			check(MetaProgress.currency == 0 and MetaProgress.history.is_empty() and MetaProgress.active.id == data.id, "crash before journal preserves checkpoint")
		"verify_new":
			check(MetaProgress.currency == 31 and MetaProgress.history.size() == 1 and MetaProgress.active.is_empty(), "restart completes result once")
	get_tree().quit(1 if failures else 0)

func _check_mastery_history() -> void:
	var character := ContentRegistry.get_character(&"sysadmin")
	character.mastery_rewards = [0]
	var seeded_runs: Array = []
	for i in 100:
		seeded_runs.append({"id":"previous-%d" % i})
	MetaProgress.history = seeded_runs
	var record := {"id":"mastery-first", "character":"sysadmin", "mode":0, "outcome":"survival_victory",
		"wave":20, "completed":20, "mid_bosses":3, "final_boss":false, "kills":100, "level":30}
	var balance: int = MetaProgress.currency
	check(MetaProgress.settle(record), "first mastery")
	record.id = "mastery-second"
	record.outcome = "boss_victory"
	record.final_boss = true
	check(MetaProgress.settle(record), "second victory")
	check(MetaProgress.account.mastery.size() == 1 and MetaProgress.currency == balance + 67, "mastery once with repeated base reward")
	check(MetaProgress.history.size() == 100 and MetaProgress.account.settled.has("mastery-first"), "history capped independently of settlement IDs")
	character.mastery_rewards = []

func _offer_signature(offers: Array) -> Array:
	var result := []
	for offer in offers:
		if offer.is_empty():
			result.append([])
		elif offer.category == 0:
			result.append([str(offer.data.id), int(offer.data.tier), int(offer.price), offer.get("locked", false)])
		else:
			result.append([str(offer.data), int(offer.price), offer.get("locked", false)])
	return result

func _check_final_records() -> void:
	var wanted := {"holdings":{"weapon:script":1,"item:trial_luck":1}, "scope":"witnessed"}
	var attempt := {"holdings_history":[{"weapon:script":1},{"item:trial_luck":1}]}
	check(MetaProgress._goal_progress(wanted, {}, attempt) == 0.5, "separate holdings do not combine")
	attempt.holdings_history.append({"weapon:script":1,"item:trial_luck":1})
	check(MetaProgress._goal_progress(wanted, {}, attempt) == 1, "one simultaneous holding qualifies")
	wanted.scope = "current"
	check(MetaProgress._goal_progress(wanted, {}, attempt) == 0, "historical holding not current")
	var game = GAME.instantiate()
	get_tree().root.add_child(game)
	get_tree().current_scene = game
	game.set_physics_process(false)
	game.phase = game.Phase.FIGHT
	RunState.battle_active = true
	var player: Player = game.player
	player.combat.status.apply(StatusEffects.Kind.HASTE, 50, 0.01)
	player.combat.status.advance(0.02, player)
	check(RunState.peaks["stat:12"] == 50 and player.combat.stats.value(12) == 0, "short stat effect captured without sampling")
	var enemy := preload("res://scenes/enemies/enemy.tscn").instantiate() as Enemy
	game.add_child(enemy)
	enemy.setup(ContentRegistry.get_enemy(&"popup"), player)
	enemy.health = 2
	var skill := CombatSkill.new()
	skill.trigger = CombatSkill.Trigger.HIT
	skill.target = CombatSkill.Target.EVENT_TARGET
	skill.status_kind = StatusEffects.Kind.BURN
	skill.periodic_damage = 10
	skill.periodic_element = CombatElements.Element.FIRE
	player.combat.skills.install(player, [skill])
	var weapon: WeaponData = player.weapon_system.weapon
	var origin := AttackSnapshot.capture(player, player.combat, weapon.element, 1, Vector3.ZERO, weapon)
	DamageSystem.hit.emit(origin, enemy)
	player.weapon_system.remove_weapon(0)
	player.free()
	enemy.combat.status.advance(0.5, enemy)
	check(RunState.metrics.get("damage:weapon:script") == 2 and RunState.metrics.get("damage:element:2") == 2, "DoT credit uses original weapon and applied element after source gone")
	check(RunState.metrics.get("kills:weapon:script") == 1, "DoT kill credited once")
	enemy.combat.status.advance(1, enemy)
	check(RunState.metrics.get("kills:weapon:script") == 1, "DoT does not recount kill")
	game.free()

func _check_incompatible_ui() -> void:
	var before: Dictionary = MetaProgress.active.duplicate(true)
	before.run.character_id = "missing-character"
	check(MetaProgress.save_active(before), "incompatible fixture")
	var menu := preload("res://scenes/ui/main_menu.tscn").instantiate()
	get_tree().root.add_child(menu)
	get_tree().current_scene = menu
	menu._continue_game()
	var dialog := menu.get_children().back() as ConfirmationDialog
	check(dialog != null and dialog.title == "이어하기 불가" and not dialog.get_ok_button().disabled, "incompatible continuation prompts")
	var disk_before := MetaProgress.store.read("active_run")
	dialog.hide()
	dialog.canceled.emit()
	check(MetaProgress.store.read("active_run") == disk_before and MetaProgress.active == before, "cancel preserves checkpoint")
	var invalid := {"id": before.id, "run": {}}
	check(MetaProgress.save_active(invalid), "unrecoverable summary fixture")
	menu._continue_game()
	dialog = menu.get_children().back() as ConfirmationDialog
	check(dialog.get_ok_button().disabled, "unrecoverable summary has no confirm action")
	dialog.hide()
	dialog.canceled.emit()
	check(MetaProgress.active == invalid, "unrecoverable checkpoint retained")
	check(MetaProgress.save_active(before), "restore incompatible summary fixture")
	menu._continue_game()
	dialog = menu.get_children().back() as ConfirmationDialog
	dialog.hide()
	dialog.confirmed.emit()
	check(MetaProgress.active.is_empty() and MetaProgress.history[0].outcome == "abandon", "confirmed UI abandonment settles")
