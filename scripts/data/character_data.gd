## Defines a playable character entirely as data.
##
## To add a character: create a new .tres that inherits this resource in
## res://data/characters/ and fill in the fields. No code required as long as
## you reuse an existing starting weapon. ContentRegistry auto-discovers it.
class_name CharacterData
extends Resource

## Unique id, used to reference this character from save data. Keep it stable.
@export var element: CombatElements.Element = CombatElements.Element.UNSET

@export var id: StringName = &""

## Display name shown in the UI.
@export var display_name: String = "Unnamed"

## One-line role description (e.g. "Balanced", "Tank", "Fragile with potential").
@export var role: String = ""

## Base maximum health.
@export var max_health: float = 20.0

## Movement speed in pixels/second.
@export var move_speed: float = 200.0

## Weapon this character starts a run with. References a WeaponData id.
@export var starting_weapon_id: StringName = &"script"

## Character sprite. Optional during prototyping (a placeholder is used if null).
@export var sprite: Texture2D

## Optional special ability id. Empty means "no special ability" (MVP default).
@export var special_ability_id: StringName = &""

## Set true once the character is balanced enough to expose to players.
## Unfinished contributions can sit in the repo as unlocked = false.
@export var unlocked_by_default: bool = true

@export var skills: Array[CombatSkill] = []

@export var starting_currency_bonus := 0
@export var mastery_rewards: Array[int] = []
@export var starting_weapons: Array[StringName] = []
@export var unlock_base_cost := 10
@export var unlock_mode := 0
@export var unlock_goals: Dictionary = {}
@export var unlock_requirements: Dictionary = {}

@export_group("Main menu artwork")
@export var menu_portrait: Texture2D
@export var menu_representative_weapon: Texture2D
@export var menu_portrait_offset := Vector2.ZERO
@export var menu_weapon_offset := Vector2(100, 0)
