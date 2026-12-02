class_name BossPhase
extends Resource

@export_range(0, 1) var hp_fraction := 1.0
@export var elapsed := 0.0
@export var required_event: StringName
@export var actions: Array[EnemyAction] = []
@export var element := CombatElements.Element.UNSET
@export var resistance: Dictionary = {}
@export var immunities: Dictionary = {}
