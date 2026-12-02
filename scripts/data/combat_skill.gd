class_name CombatSkill
extends Resource

enum Trigger { PASSIVE, PERIODIC, ATTACK, HIT, CRITICAL, KILL, HURT, DODGE,
	HEALTH, WAVE_START, WAVE_END, GROWTH }
enum Target { SELF, EVENT_TARGET }

@export var trigger: Trigger
@export var target: Target
@export_range(0, 100) var chance := 100.0
@export var cooldown := 0.0
@export var interval := 1.0
@export_range(0, 1) var hp_fraction := 1.0
@export var stat_modifiers: Dictionary = {}
@export var status_kind := -1
@export var strength := -1.0
@export var duration := -1.0
@export var periodic_damage := 0.0
@export var periodic_element := CombatElements.Element.FIRE
