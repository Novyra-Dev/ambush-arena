extends Node2D

# Draws the map details with code: ground clutter, water and bushes.
const CELL := 64.0

var plain: Array[Vector2i] = []
var water: Array[Vector2i] = []
var bushes: Array = []


func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7  # same picture on every device
	for c in plain:
		if rng.randf() > 0.22:
			continue
		var p := Vector2(c) * CELL + Vector2(rng.randf_range(12, 52), rng.randf_range(12, 52))
		if rng.randf() < 0.5:  # pebbles
			draw_circle(p, 4.0, Color(0.25, 0.25, 0.22, 0.6))
			draw_circle(p + Vector2(8, 5), 2.5, Color(0.25, 0.25, 0.22, 0.6))
		else:  # dry grass
			for x in [-5.0, 0.0, 5.0]:
				draw_line(p, p + Vector2(x, -9), Color(0.2, 0.35, 0.12, 0.7), 2.0)
	for c in water:
		var o := Vector2(c) * CELL
		draw_rect(Rect2(o, Vector2(CELL, CELL)), Color(0.13, 0.36, 0.55))
		for y in [20.0, 44.0]:
			var x := rng.randf_range(6, 34)
			draw_line(o + Vector2(x, y), o + Vector2(x + 22, y), Color(0.55, 0.8, 0.95, 0.7), 3.0)
	for c in bushes:
		var o := Vector2(c) * CELL
		for i in 14:
			var p := o + Vector2(rng.randf_range(10, 54), rng.randf_range(10, 54))
			var shade := rng.randf_range(0.28, 0.55)
			draw_circle(p, rng.randf_range(9, 15), Color(shade * 0.35, shade, shade * 0.3, 0.72))
