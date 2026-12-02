## Persistent progression that survives between runs (GDD §4 meta loop).
##
## Stores currency, purchased permanent upgrades and unlocked characters in a
## simple JSON save file. Kept intentionally small for the MVP.
extends Node

const SAVE_PATH := "user://meta_progress.save"

signal currency_changed(new_total: int)

var currency: int = 0
## upgrade_id -> level purchased.
var permanent_levels: Dictionary = {}
## Set of unlocked character ids (as StringName keys -> true).
var unlocked_characters: Dictionary = {}

func _ready() -> void:
	load_game()

func add_currency(amount: int) -> void:
	currency += amount
	currency_changed.emit(currency)
	save_game()

func get_permanent_level(upgrade_id: StringName) -> int:
	return permanent_levels.get(upgrade_id, 0)

## Attempts to buy one tier of a permanent upgrade. Returns true on success.
func purchase(upgrade: UpgradeData) -> bool:
	if not upgrade.is_permanent():
		return false
	var level := get_permanent_level(upgrade.id)
	if upgrade.max_level > 0 and level >= upgrade.max_level:
		return false
	if currency < upgrade.cost:
		return false
	currency -= upgrade.cost
	permanent_levels[upgrade.id] = level + 1
	if upgrade.effect == UpgradeData.Effect.UNLOCK_CHARACTER:
		unlocked_characters[upgrade.value_id] = true
	currency_changed.emit(currency)
	save_game()
	return true

func is_character_unlocked(id: StringName) -> bool:
	var data := ContentRegistry.get_character(id)
	if data != null and data.unlocked_by_default:
		return true
	return unlocked_characters.get(id, false)

func save_game() -> void:
	var data := {
		"currency": currency,
		"permanent_levels": permanent_levels,
		"unlocked_characters": unlocked_characters,
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("[MetaProgress] Could not open save file for writing.")
		return
	file.store_string(JSON.stringify(data))

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	currency = int(parsed.get("currency", 0))
	permanent_levels = parsed.get("permanent_levels", {})
	unlocked_characters = parsed.get("unlocked_characters", {})
