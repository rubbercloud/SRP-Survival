## A drag-anywhere virtual joystick for one-handed mobile play (GDD §8).
##
## Touch (or click) anywhere on the screen to set the joystick origin; drag to
## steer. Exposes a normalized direction via get_direction().
extends Control

@export var max_radius: float = 90.0

var _origin: Vector2 = Vector2.ZERO
var _current: Vector2 = Vector2.ZERO
var _active: bool = false
var _touch_index: int = -1

func get_direction() -> Vector2:
	if not _active:
		return Vector2.ZERO
	var offset := _current - _origin
	var deadzone := max_radius * 0.1
	if offset.length() <= deadzone:
		return Vector2.ZERO
	return offset.normalized() * clampf((offset.length() - deadzone) / (max_radius - deadzone), 0, 1)

func reset_input() -> void:
	_active = false
	_touch_index = -1
	queue_redraw()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		reset_input()

func _input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventScreenTouch and event.index == _touch_index and (event.canceled or not event.pressed):
		reset_input()
	elif event is InputEventScreenDrag and event.index == _touch_index:
		_current = get_global_transform_with_canvas().affine_inverse() * event.position
	elif event is InputEventMouseButton and _touch_index == -1 and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		reset_input()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled and not _active:
			_active = true
			_touch_index = event.index
			_origin = event.position
			_current = event.position
		elif not event.pressed and event.index == _touch_index:
			_active = false
			_touch_index = -1
	elif event is InputEventScreenDrag and event.index == _touch_index:
		_current = event.position
	# Mouse fallback for desktop testing.
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and _touch_index == -1:
			_active = event.pressed
			if event.pressed:
				_origin = event.position
				_current = event.position
	elif event is InputEventMouseMotion and _active:
		_current = event.position

func _process(_delta: float) -> void:
	var right: bool = MetaProgress.settings.get("joystick_right", false)
	anchor_left = 0.5 if right else 0.0
	anchor_right = 1.0 if right else 0.5
	max_radius = 90.0 * float(MetaProgress.settings.get("joystick_size", 100)) / 100
	modulate.a = float(MetaProgress.settings.get("joystick_alpha", 60)) / 60
	queue_redraw()

## Minimal visual feedback so the prototype is playable without art.
func _draw() -> void:
	if not _active:
		return
	draw_circle(_origin, max_radius, Color(1, 1, 1, 0.08))
	var knob := _origin + (_current - _origin).limit_length(max_radius)
	draw_circle(knob, 28.0, Color(1, 1, 1, 0.20))
