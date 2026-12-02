class_name AccountGoal
extends Resource

enum Kind { ACHIEVEMENT, ITEM }

@export var id: StringName
@export var kind: Kind
@export var requirements: Dictionary = {}
@export var reward := 0
@export var item_definition: Dictionary = {}
