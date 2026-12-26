extends Control

# Touch joystick: put a finger on its half of the screen and drag.
const RADIUS := 90.0

var right_side := false
var radius := RADIUS
var value := Vector2.ZERO
var _finger := -1
var _center := Vector2.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _finger == -1 and (event.position.x >= size.x / 2.0) == right_side and event.position.y > 100:
			_finger = event.index
			_center = event.position
		elif not event.pressed and event.index == _finger:
			_finger = -1
			value = Vector2.ZERO
		queue_redraw()
	elif event is InputEventScreenDrag and event.index == _finger:
		value = ((event.position - _center) / radius).limit_length()
		queue_redraw()


func reset() -> void:
	_finger = -1
	value = Vector2.ZERO
	queue_redraw()


func _draw() -> void:
	if _finger != -1:
		draw_circle(_center, radius, Color(1, 1, 1, 0.15))
		draw_circle(_center + value * radius, 35.0, Color(1, 1, 1, 0.4))
