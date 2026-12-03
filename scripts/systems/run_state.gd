extends Node

signal leveled_up(new_level: int)
signal xp_changed(current: int, needed: int)
signal run_ended(survived_seconds: float, currency_earned: int)
signal checkpoint_requested(phase: StringName)

var retry_sortie := false
var character_id: StringName = &"sysadmin"
var difficulty := 0
var starting_weapon: StringName
var level := 1
var xp := 0
var elapsed := 0.0
var enemies_killed := 0
var active := false
var attribution_id := ""
var battle_active := false
var metrics := {}
var peaks := {}
var holdings_history: Array[Dictionary] = []
var currency := 0:
	set(next):
		if active and next != currency:
			count("currency_earned" if next > currency else "currency_spent", abs(next - currency))
		currency = next
var carry := 0
var choices: Array[int] = []
var wave := 1
var completed_waves := 0
var mid_bosses := 0
var kills_by_id := {}
var kills_by_tier := {}
var final_boss_killed := false
var result: StringName
var result_currency := 0
var result_carry := 0
var unused_choices := 0

func start_run(chosen_character: StringName) -> void:
	character_id = chosen_character
	level = 1
	xp = 0
	elapsed = 0
	enemies_killed = 0
	active = true
	battle_active = false
	metrics.clear()
	peaks.clear()
	holdings_history.clear()
	current_holdings.clear()
	currency = 20
	carry = 0
	choices.clear()
	wave = 1
	completed_waves = 0
	mid_bosses = 0
	kills_by_id.clear()
	kills_by_tier.clear()
	final_boss_killed = false
	result = &""
	result_currency = 0
	result_carry = 0
	unused_choices = 0
	xp_changed.emit(xp, xp_needed_for_next())

func xp_needed_for_next() -> int:
	return 10 + 5 * (level - 1)

func add_xp(amount: int) -> void:
	if not active or amount <= 0:
		return
	xp += amount
	while xp >= xp_needed_for_next():
		xp -= xp_needed_for_next()
		level += 1
		choices.append(level)
		leveled_up.emit(level)
	xp_changed.emit(xp, xp_needed_for_next())

func collect_currency(amount: int) -> void:
	if not active or amount <= 0:
		return
	var bonus := mini(amount, carry)
	carry -= bonus
	currency += amount + bonus

func register_kill(data: EnemyData = null) -> void:
	enemies_killed += 1
	if data == null:
		return
	var id := str(data.id)
	var tier := str(data.tier)
	kills_by_id[id] = kills_by_id.get(id, 0) + 1
	kills_by_tier[tier] = kills_by_tier.get(tier, 0) + 1
	if battle_active and data.tier >= EnemyData.Tier.MID_BOSS:
		count("boss_kills")
	if battle_active and data.tier == EnemyData.Tier.MID_BOSS:
		mid_bosses += 1

func end_run(outcome: StringName = &"defeat") -> void:
	if not active:
		return
	active = false
	battle_active = false
	result = outcome
	result_currency = currency
	result_carry = carry
	unused_choices = choices.size()
	currency = 0
	carry = 0
	checkpoint_requested.emit(&"result")
	run_ended.emit(elapsed, result_currency)

func count(key: String, amount: float = 1) -> void:
	metrics[key] = float(metrics.get(key, 0)) + amount

func peak(key: String, amount: float) -> void:
	peaks[key] = maxf(float(peaks.get(key, amount)), amount)

func track_stats(actor: Player) -> void:
	for stat in 16:
		peak("stat:%d" % stat, actor.combat.stats.value(stat))
	var element_counts := {}
	var trait_counts := {}
	for slot in actor.weapon_system.slots:
		peak("weapon_tier:" + str(slot.data.id), slot.data.tier)
		peak("weapon_tier", slot.data.tier)
		var element: int = slot.data.element
		element_counts[element] = int(element_counts.get(element, 0)) + 1
		var unique := {}
		for trait_id in slot.data.traits:
			unique[trait_id] = true
		for trait_id in unique:
			trait_counts[trait_id] = int(trait_counts.get(trait_id, 0)) + 1
	for element in element_counts:
		peak("weapon_element:%d" % element, element_counts[element])
	for trait_id in trait_counts:
		peak("weapon_trait:%d" % trait_id, trait_counts[trait_id])

func record_holdings(actor: Player, owned: Dictionary) -> void:
	var holdings := {}
	for slot in actor.weapon_system.slots:
		var weapon: WeaponData = slot.data
		_increment_holding(holdings, "weapon:" + str(weapon.id))
		_increment_holding(holdings, "weapon_rank:%s:%d" % [weapon.id, weapon.tier])
		_increment_holding(holdings, "weapon_element:%d" % weapon.element)
		var unique := {}
		for trait_id in weapon.traits:
			unique[trait_id] = true
		for trait_id in unique:
			_increment_holding(holdings, "weapon_trait:%d" % trait_id)
	for id in owned:
		if int(owned[id]) > 0:
			holdings["item:" + str(id)] = int(owned[id])
	if not holdings_history.has(holdings):
		holdings_history.append(holdings)
	current_holdings = holdings

var current_holdings := {}

static func _increment_holding(holdings: Dictionary, key: String) -> void:
	holdings[key] = int(holdings.get(key, 0)) + 1
