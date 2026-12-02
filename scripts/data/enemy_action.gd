class_name EnemyAction
extends Resource

enum Kind { CHASE, RANGED, CHARGE, LEAP, SUPPORT, SUMMON, AREA, DEFEND, SPLIT, COMPOSITE }

@export var kind: Kind
@export var reach := 100.0
@export var radius := 80.0
@export var cooldown := 2.0
@export var telegraph := 0.5
@export var recovery := 0.3
@export var track_target := false
@export var amount := 0.0
@export var hp_fraction := 1.0
@export var spawn_id: StringName
@export var children: Array[Resource] = []

@export var travel_time := 0.25
