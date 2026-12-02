class_name CombatState
extends RefCounted

var stats := CombatStats.new()
var element: CombatElements.Element
var element_bonus: Dictionary = {}
var resistance: Dictionary = {}
var immunities: Dictionary = {}
# DEV 01 exposes one shield pool. Effect ordering belongs to the status system.
var shield := 0.0
var hit_immunity_duration := 0.0
var hit_immunity_remaining := 0.0
var lifesteal_remaining := 0.0

func advance(delta: float) -> void:
	hit_immunity_remaining = maxf(0, hit_immunity_remaining - delta)
	lifesteal_remaining = maxf(0, lifesteal_remaining - delta)
