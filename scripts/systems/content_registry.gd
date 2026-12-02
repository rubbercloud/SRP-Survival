## Auto-discovers all data-driven content at startup.
##
## This is the backbone of the "content is data, not code" pillar (GDD §3).
## It scans the res://data/ folders for .tres resources and indexes them by id.
## Adding a new character/enemy/weapon/upgrade = dropping a file in the right
## folder. No registration call, no editing this file.
##
## Litmus test (GDD §11): can I add a data-only enemy without editing any
## existing file? With this registry, yes.
extends Node

const CHARACTERS_DIR := "res://data/characters/"
const ENEMIES_DIR := "res://data/enemies/"
const WEAPONS_DIR := "res://data/weapons/"
const UPGRADES_DIR := "res://data/upgrades/"

var account_goals: Dictionary = {}
var characters: Dictionary = {}  ## id -> CharacterData
var enemies: Dictionary = {}     ## id -> EnemyData
var weapons: Dictionary = {}     ## id -> WeaponData
var upgrades: Dictionary = {}    ## id -> UpgradeData

func _ready() -> void:
	if DirAccess.dir_exists_absolute("res://data/account_goals"):
		account_goals = _load_dir("res://data/account_goals/")
	characters = _load_dir(CHARACTERS_DIR)
	enemies = _load_dir(ENEMIES_DIR)
	weapons = _load_dir(WEAPONS_DIR)
	upgrades = _load_dir(UPGRADES_DIR)
	print("[ContentRegistry] %d characters, %d enemies, %d weapons, %d upgrades"
		% [characters.size(), enemies.size(), weapons.size(), upgrades.size()])

## Loads every .tres in a directory and indexes it by its `id` field.
func _load_dir(path: String) -> Dictionary:
	var result: Dictionary = {}
	var dir := DirAccess.open(path)
	if dir == null:
		push_warning("[ContentRegistry] Missing data dir: %s" % path)
		return result
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and _is_resource(file_name):
			var res: Resource = load(path + file_name.trim_suffix(".remap"))
			if res != null and "id" in res and res.id != &"":
				if "element" in res and not CombatElements.is_valid(res.element):
					push_error("[ContentRegistry] Missing or invalid element in %s" % (path + file_name))
				else:
					result[res.id] = res
			else:
				push_warning("[ContentRegistry] Skipped %s (no valid id)" % file_name)
		file_name = dir.get_next()
	dir.list_dir_end()
	return result

func _is_resource(file_name: String) -> bool:
	# .remap suffix appears in exported builds for imported resources.
	return file_name.ends_with(".tres") or file_name.ends_with(".tres.remap")

func get_character(id: StringName) -> CharacterData:
	return characters.get(id)

func get_enemy(id: StringName) -> EnemyData:
	return enemies.get(id)

func get_weapon(id: StringName) -> WeaponData:
	return weapons.get(id)

func get_upgrade(id: StringName) -> UpgradeData:
	return upgrades.get(id)

## Run cards (Layer A) available for the level-up draft, AFTER gating.
## A card is excluded if it requires an unlock the player hasn't bought in the
## shop (tier 0). Base passives/weapon-stat cards have no requirement and are
## always available. This is the card half of the upgrade gating rule.
func get_run_cards() -> Array[UpgradeData]:
	var pool: Array[UpgradeData] = []
	for u in upgrades.values():
		if u is UpgradeData and u.is_run_card() and _is_card_unlocked(u):
			pool.append(u)
	return pool

func _is_card_unlocked(card: UpgradeData) -> bool:
	if card.requires_unlock == &"":
		return true
	return MetaProgress.get_permanent_level(card.requires_unlock) >= 1

## All permanent upgrades (Layer B), for the meta shop.
func get_permanent_upgrades() -> Array[UpgradeData]:
	var pool: Array[UpgradeData] = []
	for u in upgrades.values():
		if u is UpgradeData and u.is_permanent():
			pool.append(u)
	return pool
