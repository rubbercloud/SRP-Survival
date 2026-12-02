extends Node

signal leveled_up(new_level: int)
signal xp_changed(current: int, needed: int)
signal run_ended(survived_seconds: float, currency_earned: int)
signal checkpoint_requested(phase: StringName)

var character_id: StringName = &"sysadmin"
var difficulty := 0
var level := 1
var xp := 0
var elapsed := 0.0
var enemies_killed := 0
var active := false
var battle_active := false
var currency := 0
var carry := 0
var choices: Array[int] = []
var wave := 1
var completed_waves := 0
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
	currency = 20
	carry = 0
	choices.clear()
	wave = 1
	completed_waves = 0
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

func register_kill() -> void:
	enemies_killed += 1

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
