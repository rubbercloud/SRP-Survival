## Holds the state of the CURRENT run (GDD §4 run loop). Reset every time a
## new run starts; nothing here persists between runs (that's MetaProgress).
extends Node

signal leveled_up(new_level: int)
signal xp_changed(current: int, needed: int)
signal run_ended(survived_seconds: float, currency_earned: int)

## Character chosen for this run.
var character_id: StringName = &"sysadmin"

var level: int = 1
var xp: int = 0
var elapsed: float = 0.0
var enemies_killed: int = 0
var active: bool = false

## Run cards picked this run (Layer A), in order. Drives the player loadout.
var picked_cards: Array[UpgradeData] = []

func start_run(chosen_character: StringName) -> void:
	character_id = chosen_character
	level = 1
	xp = 0
	elapsed = 0.0
	enemies_killed = 0
	picked_cards.clear()
	active = true

func xp_needed_for_next() -> int:
	# Steeper-than-linear curve: leveling gets progressively harder so the
	# player can't out-scale the waves (GDD §4). Early levels are cheap (the
	# first upgrades come fast), later ones demand real farming.
	#   Lv1->2: 5   Lv2->3: 11   Lv3->4: 21   Lv5->6: 53   Lv10->11: ~203
	return int(5 + (level - 1) * 4 + pow(level - 1, 2) * 2)

func add_xp(amount: int) -> void:
	if not active:
		return
	xp += amount
	while xp >= xp_needed_for_next():
		xp -= xp_needed_for_next()
		level += 1
		leveled_up.emit(level)
	xp_changed.emit(xp, xp_needed_for_next())

func register_kill() -> void:
	enemies_killed += 1

func add_card(card: UpgradeData) -> void:
	picked_cards.append(card)

## Currency earned is a function of survival time + kills (GDD §4).
func compute_currency() -> int:
	var base := int(elapsed / 5.0) + enemies_killed
	var bonus := 1.0
	for u in ContentRegistry.get_permanent_upgrades():
		if u.effect == UpgradeData.Effect.CURRENCY_BONUS:
			bonus += u.value * MetaProgress.get_permanent_level(u.id)
	return int(base * bonus)

func end_run() -> void:
	if not active:
		return
	active = false
	var earned := compute_currency()
	MetaProgress.add_currency(earned)
	run_ended.emit(elapsed, earned)
