extends Node2D

# A short burst of sparks, with an optional floating number.
var color := Color.WHITE
var count := 8
var text := ""

var _bits: Array = []  # [position, velocity]
var _age := 0.0


func _ready() -> void:
	for i in count:
		_bits.append([Vector2.ZERO, Vector2.from_angle(randf() * TAU) * randf_range(50.0, 170.0)])


func _process(delta: float) -> void:
	_age += delta
	if _age > 0.5:
		queue_free()
		return
	for bit in _bits:
		bit[0] += bit[1] * delta
		bit[1] *= 0.88
	queue_redraw()


func _draw() -> void:
	var fade := 1.0 - _age / 0.5
	for bit in _bits:
		draw_circle(bit[0], 1.0 + 2.5 * fade, Color(color, fade))
	if text != "":
		var at := Vector2(-30, -42.0 - _age * 40.0)
		var font := ThemeDB.fallback_font
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, 60, 16, 5, Color(0, 0, 0, fade))
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, 60, 16, Color(1.0, 0.85, 0.3, fade))
