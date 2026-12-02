extends Node

signal currency_changed(new_total: int)

const LEGACY := "user://meta_progress.save"
const VALUES := [1,0.2,0.4,2,0.4,0.4,0.4,2,1,4,0.4,1,1,2,1,0.4]
const MASTERY := [0.2,0.05,0.1,0.5,0.1,0.1,0.1,0.5,0.25,1,0.1,0.25,0.25,0.5,0.25,0.1]
const MODES := [100,110,125,150,200]
const MASTERY_MODE := [1,1,1.5,1.5,2]

var store := LocalSave.new()
var account := defaults()
var active: Dictionary = {}
var history: Array = []
var settings: Dictionary = {}
var resume := false
var currency: int:
	get: return int(account.currency)

static func defaults() -> Dictionary:
	return {"currency": 0, "levels": {}, "paid": {}, "characters": {}, "weapons": {},
		"items": {}, "difficulty": 0, "mastery": {}, "achievements": {}, "records": {},
		"seal": [], "settled": {}, "started": {}, "legacy_levels": {}}

func _ready() -> void:
	load_game()

func load_game() -> void:
	store.error = ""
	if not store.read("reset_journal").is_empty() and not _finish_reset():
		store.error = "진행 초기화를 완료할 수 없습니다."
		return
	var loaded := store.read("meta_progress")
	account = defaults()
	account.merge(loaded, true)
	if loaded.is_empty() and store.error.is_empty() and not FileAccess.file_exists(store.directory + "meta_progress.json") and FileAccess.file_exists(LEGACY):
		var legacy = JSON.parse_string(FileAccess.get_file_as_string(LEGACY))
		if legacy is Dictionary and legacy.get("permanent_levels") is Dictionary and legacy.get("unlocked_characters") is Dictionary:
			account.currency = maxi(0, int(legacy.get("currency", 0)))
			account.characters = legacy.unlocked_characters
			account.legacy_levels = legacy.permanent_levels
			_commit(account)
		else:
			store.error = "이전 저장 파일을 읽을 수 없습니다."
	active = store.read("active_run")
	history = store.read("run_history").get("runs", [])
	settings = store.read("settings")
	recover()

func _commit(next: Dictionary) -> bool:
	var spent := currency - int(next.currency)
	if spent > 0:
		next.records.permanent_spent = int(next.records.get("permanent_spent", 0)) + spent
	if not store.write("meta_progress", next):
		return false
	account = next
	currency_changed.emit(currency)
	return true

func get_permanent_level(id: StringName) -> int:
	return int(account.legacy_levels.get(str(id), 0))

func purchase_level(index: int) -> bool:
	if index < 0 or index >= 18:
		return false
	var key := str(index)
	var level := int(account.levels.get(key, 0))
	var price := 5 * (level + 1)
	if level >= 5 or currency < price:
		return false
	var next := account.duplicate(true)
	next.currency -= price
	next.levels[key] = level + 1
	next.paid[key] = next.paid.get(key, 0) + price
	return _commit(next)

func refund() -> bool:
	var next := account.duplicate(true)
	for paid in next.paid.values():
		next.currency += int(paid)
	next.levels.clear()
	next.paid.clear()
	return _commit(next)

func is_character_unlocked(id: StringName) -> bool:
	var character := ContentRegistry.get_character(id)
	return character != null and (character.unlocked_by_default or account.characters.has(str(id)))

func snapshot() -> Dictionary:
	var stats := {}
	for i in 16:
		stats[str(i)] = int(account.levels.get(str(i), 0)) * VALUES[i]
	var banish := 0
	var seal := 0
	for reward: Dictionary in account.mastery.values():
		var kind := int(reward.kind)
		if kind >= 0 and kind < 16:
			stats[str(kind)] += MASTERY[kind] * MASTERY_MODE[int(reward.mode)]
		elif kind == 16:
			banish += 1
		elif kind == 17:
			seal += 1
	return {"stats": stats, "banish": int(account.levels.get("16", 0)) + mini(5, banish),
		"seal_limit": int(account.levels.get("17", 0)) + mini(5, seal),
		"seal": account.seal.duplicate(), "weapons": account.weapons.duplicate(),
		"items": account.items.duplicate(), "difficulty": int(account.difficulty)}

func save_active(data: Dictionary) -> bool:
	var next := account.duplicate(true)
	if not data.is_empty() and not next.started.has(data.id):
		next.started[data.id] = true
		next.records.started = int(next.records.get("started", 0)) + 1
	if not store.commit_progress({"active_run": data, "meta_progress": next}):
		return false
	account = next
	active = data.duplicate(true)
	return true

static func reward(record: Dictionary) -> int:
	var score := int(record.completed) + 2 * int(record.mid_bosses)
	score += 5 if record.outcome in ["boss_victory", "survival_victory"] else 0
	score += 5 if record.final_boss else 0
	return score * MODES[int(record.mode)] / 100

func settle(record: Dictionary) -> bool:
	if not store.write("pending_result", record):
		return false
	return recover()

func recover() -> bool:
	if not store.error.is_empty():
		return false
	var record := store.read("pending_result")
	if record.is_empty():
		return store.error.is_empty()
	var id: String = record.id
	var next := account.duplicate(true)
	if not next.settled.has(id):
		var win: bool = record.outcome in ["boss_victory", "survival_victory"]
		var mode := int(record.mode)
		if win:
			for key in ["victory", "victory:mode:%d" % mode, "victory:character:" + str(record.character)]:
				next.records[key] = int(next.records.get(key, 0)) + 1
			next.difficulty = maxi(int(next.difficulty), mini(4, mode + 1))
			var mastery_key := "%s:%d" % [record.character, mode]
			if not next.mastery.has(mastery_key):
				var character := ContentRegistry.get_character(StringName(record.character))
				if character != null and character.mastery_rewards.size() > mode:
					next.mastery[mastery_key] = {"kind": character.mastery_rewards[mode], "mode": mode}
		var records: Dictionary = next.records
		for key in ["runs", record.outcome, "completed", "kills"]:
			var amount := int(record[key]) if key in ["completed", "kills"] else 1
			records[key] = int(records.get(key, 0)) + amount
		records.highest_wave = maxi(int(records.get("highest_wave", 0)), int(record.wave))
		records.highest_level = maxi(int(records.get("highest_level", 0)), int(record.level))
		for id_key in record.get("kills_by_id", {}):
			var key := "kill:" + str(id_key)
			records[key] = int(records.get(key, 0)) + int(record.kills_by_id[id_key])
		for tier in record.get("kills_by_tier", {}):
			var key := "tier:" + str(tier)
			records[key] = int(records.get(key, 0)) + int(record.kills_by_tier[tier])
		for key in record.get("metrics", {}):
			records[key] = float(records.get(key, 0)) + float(record.metrics[key])
		for key in record.get("peaks", {}):
			records[key] = maxf(float(records.get(key, record.peaks[key])), float(record.peaks[key]))
		var character_key := "character:" + str(record.character)
		var mode_key := "%s:%d:%s" % [character_key, mode, record.outcome]
		for key in [character_key, mode_key]:
			records[key] = int(records.get(key, 0)) + 1
		for key in ["seconds", "seconds:" + str(record.character)]:
			records[key] = float(records.get(key, 0)) + float(record.get("seconds", 0))
		_apply_account_unlocks(next, record)
		var earned := reward(record) + _grant_achievements(next, record)
		next.currency += earned
		records.permanent_earned = int(records.get("permanent_earned", 0)) + earned
		next.settled[id] = earned
	var next_history := history.duplicate(true)
	if not next_history.any(func(entry): return entry.id == id):
		record["earned"] = next.settled[id]
		next_history.push_front(record)
		if next_history.size() > 100:
			next_history.resize(100)
	var next_active := {} if active.get("id") == id else active
	var changes := {"meta_progress": next, "run_history": {"runs": next_history},
		"active_run": next_active, "pending_result": {}}
	if not store.commit_progress(changes):
		return false
	account = next
	active = next_active
	history = next_history
	currency_changed.emit(currency)
	return true

func reset_progress(confirmed_twice: bool) -> bool:
	if not confirmed_twice or not store.write("reset_journal", {"reset": true}):
		return false
	return _finish_reset()

func _finish_reset() -> bool:
	for name in LocalSave.PROGRESS_FILES + ["progress_generation"]:
		if not store.erase(name):
			return false
	if not _commit(defaults()):
		return false
	history.clear()
	active.clear()
	return store.erase("reset_journal")

func reset_settings() -> bool:
	if not store.write("settings", {}):
		return false
	settings.clear()
	return true

func character_price(character: CharacterData) -> int:
	var progress := maxf(_goal_progress(character.unlock_goals, account.records),
		float(account.records.get("character_progress:" + str(character.id), 0)))
	return ceili(character.unlock_base_cost * (1.0 - progress))

func can_buy_character(character: CharacterData) -> bool:
	return character.unlock_mode != 2 and not is_character_unlocked(character.id) \
		and (character.unlock_mode == 0 or _goal_progress(character.unlock_requirements, account.records) >= 1) \
		and currency >= character_price(character)

func buy_character(character: CharacterData) -> bool:
	if not can_buy_character(character):
		return false
	var next := account.duplicate(true)
	next.currency -= character_price(character)
	next.characters[str(character.id)] = true
	return _commit(next)

func set_seal(ids: Array) -> bool:
	if ids.size() > snapshot().seal_limit and ids.size() >= account.seal.size():
		return false
	var seen := {}
	for id in ids:
		if seen.has(id) or (id not in ["trial_vitality", "trial_luck"] and not account.items.has(str(id))):
			return false
		seen[id] = true
	var next := account.duplicate(true)
	next.seal = ids.duplicate()
	return _commit(next)

static func _goal_progress(goals: Dictionary, records: Dictionary, attempt: Dictionary = {}) -> float:
	if goals.is_empty():
		return 1.0
	if goals.has("holdings"):
		var requested: Dictionary = goals.holdings
		if requested.is_empty():
			return 0
		if goals.get("scope", "current") == "witnessed":
			var best := 0.0
			for snapshot: Dictionary in attempt.get("holdings_history", []):
				best = maxf(best, _goal_progress(requested, snapshot))
			return best
		return _goal_progress(requested, attempt.get("current_holdings", {}))
	if goals.has("children"):
		var children: Array = goals.children
		if children.is_empty():
			return 0
		var ratios: Array[float] = []
		for child: Dictionary in children:
			ratios.append(_goal_progress(child, records, attempt))
		if goals.get("any", false):
			return ratios.max()
		var sum := 0.0
		for ratio in ratios:
			sum += ratio
		return sum / ratios.size()
	if goals.has("metric"):
		var source := attempt if goals.get("scope", "account") == "run" else records
		return clampf(float(source.get(goals.metric, 0)) / maxf(0.001, float(goals.get("target", 1))), 0, 1)
	var total := 0.0
	for key in goals:
		total += clampf(float(records.get(key, 0)) / maxf(0.001, float(goals[key])), 0, 1)
	return total / goals.size()

static func _attempt_metrics(record: Dictionary) -> Dictionary:
	var result := record.duplicate()
	for id in record.get("kills_by_id", {}):
		result["kill:" + str(id)] = record.kills_by_id[id]
	for tier in record.get("kills_by_tier", {}):
		result["tier:" + str(tier)] = record.kills_by_tier[tier]
	result.merge(record.get("metrics", {}), true)
	result.merge(record.get("peaks", {}), true)
	var win: bool = record.outcome in ["boss_victory", "survival_victory"]
	result["victory"] = int(win)
	if win:
		result["victory:mode:" + str(int(record.mode))] = 1
		result["victory:character:" + str(record.character)] = 1
	return result

func _apply_account_unlocks(next: Dictionary, record: Dictionary) -> void:
	var attempt := _attempt_metrics(record)
	for character: CharacterData in ContentRegistry.characters.values():
		if character.unlock_goals.is_empty():
			continue
		var progress := _goal_progress(character.unlock_goals, next.records, attempt)
		var key := "character_progress:" + str(character.id)
		next.records[key] = maxf(float(next.records.get(key, 0.0)), progress)
		if progress >= 1 and _goal_progress(character.unlock_requirements, next.records, attempt) >= 1:
			next.characters[str(character.id)] = true
	for weapon: WeaponData in ContentRegistry.weapons.values():
		if not weapon.unlock_goals.is_empty() and _goal_progress(weapon.unlock_goals, next.records, attempt) >= 1:
			next.weapons[str(weapon.id)] = true

func _grant_achievements(next: Dictionary, record: Dictionary) -> int:
	var attempt := _attempt_metrics(record)
	var currency_reward := 0
	for goal: AccountGoal in ContentRegistry.account_goals.values():
		var id := str(goal.id)
		var progress := _goal_progress(goal.requirements, next.records, attempt)
		var key := "goal_progress:" + id
		next.records[key] = maxf(float(next.records.get(key, 0)), progress)
		if goal.requirements.is_empty() or progress < 1:
			continue
		if goal.kind == AccountGoal.Kind.ITEM:
			next.items[id] = true
		elif not next.achievements.has(id):
			next.achievements[id] = true
			currency_reward += maxi(0, goal.reward)
	return currency_reward

func filtered_history(character: String = "", difficulty: int = -1, outcome: String = "") -> Array:
	return history.filter(func(entry):
		return (character.is_empty() or entry.get("character") == character) \
			and (difficulty < 0 or int(entry.get("mode", -1)) == difficulty) \
			and (outcome.is_empty() or entry.get("outcome") == outcome))
