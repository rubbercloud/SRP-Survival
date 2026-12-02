class_name CombatState
extends RefCounted

var skills := SkillRuntime.new()
var status := StatusEffects.new()
var stats := CombatStats.new()
var element: CombatElements.Element
var element_bonus: Dictionary = {}
var resistance: Dictionary = {}
var immunities: Dictionary = {}
var hit_immunity_duration := 0.0
var hit_immunity_remaining := 0.0
var lifesteal_remaining := 0.0

func advance(delta: float, actor: Node = null) -> void:
	hit_immunity_remaining = maxf(0, hit_immunity_remaining - delta)
	lifesteal_remaining = maxf(0, lifesteal_remaining - delta)
	if actor != null:
		status.advance(delta, actor)
		if actor.health > 0:
			skills.advance(actor, delta)

func _init() -> void:
	status.changed.connect(_update_status_stats)

func _update_status_stats() -> void:
	stats.set_source(&"status", {CombatStats.Stat.MOVE: status.strongest(StatusEffects.Kind.HASTE) - status.strongest(StatusEffects.Kind.SLOW)})
