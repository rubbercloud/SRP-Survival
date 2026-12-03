class_name RunCheckpoint
extends RefCounted

const FIELDS := ["character_id", "starting_weapon", "difficulty", "level", "xp", "elapsed", "enemies_killed",
	"currency", "carry", "choices", "wave", "completed_waves", "final_boss_killed",
	"mid_bosses", "kills_by_id", "kills_by_tier", "metrics", "peaks", "current_holdings"]

static func pack_weapon(data: WeaponData) -> Dictionary:
	var properties := {}
	for property in data.get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and property.usage & PROPERTY_USAGE_STORAGE:
			var value = data.get(property.name)
			if value is Vector3:
				properties[property.name] = [value.x, value.y, value.z]
			elif not value is Object:
				properties[property.name] = value
	return properties

static func unpack_weapon(data: Dictionary) -> WeaponData:
	var weapon := ContentRegistry.get_weapon(StringName(data.id))
	if weapon == null:
		return null
	weapon = weapon.duplicate()
	for key in data:
		var value = data[key]
		if key == "attack_coefficients":
			value = Vector3(value[0], value[1], value[2])
		elif key in ["traits", "evolution_ids", "evolution_recipes"]:
			var typed: Array = weapon.get(key)
			typed.assign(value)
			value = typed
		weapon.set(key, value)
	return weapon

static func capture(game: Node, phase: String) -> Dictionary:
	var values := {}
	for field in FIELDS:
		var value = RunState.get(field)
		values[field] = value.duplicate(true) if value is Array or value is Dictionary else value
	var slots := []
	for slot in game.player.weapon_system.slots:
		slots.append({"weapon": pack_weapon(slot.data), "paid": slot.paid})
	var offers := []
	for offer in game.shop.offers:
		var value: Dictionary = offer.duplicate()
		if not value.is_empty() and value.category == 0:
			value.data = pack_weapon(value.data)
		offers.append(value)
	return {"id": game.run_id, "started_at": game.started_at, "phase": phase, "run": values,
		"snapshot": game.sortie_snapshot.duplicate(true), "seed": str(game.seed_value),
		"holdings_history": RunState.holdings_history.duplicate(true), "hp": game.player.health, "stats": game.player.combat.stats._sources.duplicate(true),
		"slots": slots, "owned": game.shop.owned.duplicate(true), "offers": offers, "banished": game.shop.banished.duplicate(true),
		"banish_left": game.shop.banish_left, "shop_wave": game.shop.wave, "shop_refreshes": game.shop.refreshes,
		"growth": game.growth.options.duplicate(true), "growth_refreshes": game.growth.refreshes,
		"shop_rng": LocalSave.rng_data(game.shop.rng), "growth_rng": LocalSave.rng_data(game.growth.rng),
		"combat_rng": LocalSave.rng_data(CombatRng.rng)}

static func can_abandon(data: Dictionary) -> bool:
	var run = data.get("run")
	if not run is Dictionary or str(data.get("id", "")).is_empty():
		return false
	for key in ["difficulty", "completed_waves", "mid_bosses", "wave", "level", "enemies_killed"]:
		if typeof(run.get(key)) not in [TYPE_INT, TYPE_FLOAT]:
			return false
	return int(run.difficulty) in range(5) and int(run.wave) in range(1, 21) \
		and int(run.completed_waves) in range(21) and int(run.completed_waves) <= int(run.wave) \
		and int(run.mid_bosses) >= 0 and int(run.enemies_killed) >= 0 and int(run.level) >= 1 \
		and not str(run.get("character_id", "")).is_empty() and run.get("final_boss_killed") is bool

static func valid(data: Dictionary) -> bool:
	if not can_abandon(data):
		return false
	if not data.get("run") is Dictionary or not data.get("slots") is Array or data.slots.size() > 6:
		return false
	var run: Dictionary = data.run
	if ContentRegistry.get_character(StringName(run.get("character_id", ""))) == null:
		return false
	if int(run.get("wave", 0)) not in range(1, 21) or int(run.get("difficulty", -1)) not in range(5):
		return false
	for slot in data.slots:
		if not slot is Dictionary or not slot.get("weapon") is Dictionary or ContentRegistry.get_weapon(StringName(slot.weapon.get("id", ""))) == null:
			return false
	for key in ["stats", "snapshot", "owned", "banished", "shop_rng", "growth_rng", "combat_rng"]:
		if not data.get(key) is Dictionary:
			return false
	if not data.get("offers") is Array or data.offers.size() != 4 or not data.get("growth") is Array:
		return false
	if data.get("phase") not in ["ready", "growth", "shop"]:
		return false
	for key in ["shop_rng", "growth_rng", "combat_rng"]:
		for field in ["seed", "state"]:
			if not str(data[key].get(field, "")).is_valid_int():
				return false
	for offer in data.offers:
		if not offer is Dictionary:
			return false
		if not offer.is_empty() and int(offer.get("category", -1)) == 0:
			if not offer.get("data") is Dictionary or ContentRegistry.get_weapon(StringName(offer.data.get("id", ""))) == null:
				return false
	return true

static func restore(game: Node, data: Dictionary) -> void:
	game.restoring_checkpoint = true
	for field in FIELDS:
		if data.run.has(field):
			if field == "choices":
				RunState.choices.assign(data.run[field])
			else:
				var value = data.run[field]
				RunState.set(field, value.duplicate(true) if value is Dictionary or value is Array else value)
	game.run_id = data.id
	RunState.attribution_id = data.id
	game.started_at = float(data.get("started_at", 0))
	game.sortie_snapshot = data.snapshot
	game.seed_value = str(data.seed).to_int()
	var system = game.player.weapon_system
	while not system.slots.is_empty():
		system.remove_weapon(0)
	for slot in data.slots:
		system.add_weapon(unpack_weapon(slot.weapon))
		system.slots.back().paid = int(slot.paid)
	for key in game.player.combat.stats._sources.keys():
		game.player.combat.stats.set_source(StringName(key), {})
	for key in data.stats:
		var stats := {}
		for stat in data.stats[key]:
			stats[int(stat)] = data.stats[key][stat]
		game.player.combat.stats.set_source(StringName(key), stats)
	game.shop.eligible_weapons = data.snapshot.weapons
	game.shop.eligible_items = data.snapshot.items
	for id in game.shop.owned:
		game.player.combat.skills.remove_source(game.player, StringName("item_%s" % id))
	game.shop.owned = data.owned.duplicate(true)
	game.shop.banished = data.banished.duplicate(true)
	game.shop.banish_left = int(data.banish_left)
	game.shop.wave = int(data.shop_wave)
	game.shop.refreshes = int(data.shop_refreshes)
	game.shop.sealed.clear()
	for id in data.snapshot.seal:
		game.shop.sealed[StringName(id)] = true
	for id in game.shop.owned:
		game.shop._update_item_skills(StringName(id))
	game.shop._update_items()
	for i in 4:
		var offer: Dictionary = data.offers[i].duplicate(true)
		if not offer.is_empty():
			offer.category = int(offer.category)
			offer.price = int(offer.price)
			if offer.category == 0:
				offer.data = unpack_weapon(offer.data)
		game.shop.offers[i] = offer
	game.growth.options.assign(data.growth)
	for choice in game.growth.options:
		choice.stat = int(choice.stat)
		choice.tier = int(choice.tier)
	game.growth.refreshes = int(data.growth_refreshes)
	LocalSave.restore_rng(game.shop.rng, data.shop_rng)
	LocalSave.restore_rng(game.growth.rng, data.growth_rng)
	LocalSave.restore_rng(CombatRng.rng, data.combat_rng)
	game.player.health = clampf(data.hp, 0, game.player.max_health)
	game.player.health_changed.emit(game.player.health, game.player.max_health)
	game.player.combat._update_status_stats()
	RunState.metrics = data.run.get("metrics", {}).duplicate(true)
	RunState.peaks = data.run.get("peaks", {}).duplicate(true)
	RunState.current_holdings = data.run.get("current_holdings", {}).duplicate(true)
	RunState.holdings_history.assign(data.get("holdings_history", []).duplicate(true))
	game.restoring_checkpoint = false
	RunState.xp_changed.emit(RunState.xp, RunState.xp_needed_for_next())

static func record(id: String, run: Dictionary, outcome: String) -> Dictionary:
	return {"id": id, "character": str(run.character_id), "mode": int(run.difficulty),
		"starting_weapon": str(run.get("starting_weapon", "")),
		"outcome": outcome, "completed": int(run.completed_waves), "mid_bosses": int(run.mid_bosses),
		"final_boss": run.final_boss_killed, "wave": int(run.wave), "level": int(run.level),
		"kills": int(run.enemies_killed), "kills_by_id": run.get("kills_by_id", {}),
		"kills_by_tier": run.get("kills_by_tier", {}), "seconds": run.get("elapsed", 0),
		"metrics": run.get("metrics", {}), "peaks": run.get("peaks", {}), "current_holdings": run.get("current_holdings", {})}
