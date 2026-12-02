class_name WeaponSummon
extends Node2D

var combat := CombatState.new()
var health := 1.0
var max_health := 1.0

func setup(element: CombatElements.Element, hp: float) -> void:
	combat.element = element
	max_health = maxf(1, hp)
	health = max_health

func apply_health_damage(amount: float) -> void:
	health = maxf(0, health - amount)
	if health == 0:
		queue_free()

func heal(amount: float) -> void:
	if health > 0:
		health = minf(max_health, health + amount)

func _physics_process(delta: float) -> void:
	combat.advance(delta, self)
