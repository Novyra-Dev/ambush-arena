extends Node2D

# Draws the map details with code: ground clutter, water, bushes, and shadows.
const CELL := 64.0

var plain: Array[Vector2i] = []
var water: Array[Vector2i] = []
var bushes: Array = []
var blocks: Array[Vector2i] = []  # walls, crates, barrels: they cast shadows
var theme := ""  # "sand", "snow", "cracks", "moss" or "" for the default ground


func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7  # same picture on every device

	# Shadows go under the blocks (this layer is drawn beneath the objects layer).
	for c in blocks:
		var o := Vector2(c) * CELL
		draw_rect(Rect2(o + Vector2(6, 8), Vector2(CELL, CELL)), Color(0, 0, 0, 0.22))

	for c in plain:
		if rng.randf() <= 0.22:
			var p := Vector2(c) * CELL + Vector2(rng.randf_range(12, 52), rng.randf_range(12, 52))
			if rng.randf() < 0.5:  # pebbles
				draw_circle(p, 4.0, Color(0.25, 0.25, 0.22, 0.6))
				draw_circle(p + Vector2(8, 5), 2.5, Color(0.25, 0.25, 0.22, 0.6))
			else:  # grass tufts
				for x in [-5.0, 0.0, 5.0]:
					draw_line(p, p + Vector2(x, -9), Color(0.2, 0.35, 0.12, 0.7), 2.0)
		_draw_theme(c, rng)

	for c in water:
		var o := Vector2(c) * CELL
		draw_rect(Rect2(o, Vector2(CELL, CELL)), Color(0.13, 0.36, 0.55))
		for y in [20.0, 44.0]:
			var x := rng.randf_range(6, 34)
			draw_line(o + Vector2(x, y), o + Vector2(x + 22, y), Color(0.55, 0.8, 0.95, 0.7), 3.0)

	for c in bushes:
		var o := Vector2(c) * CELL
		# Soft shadow under the bush first, then the leaves.
		draw_circle(o + Vector2(CELL / 2.0 + 4, CELL / 2.0 + 6), CELL * 0.42, Color(0, 0, 0, 0.18))
		for i in 14:
			var p := o + Vector2(rng.randf_range(10, 54), rng.randf_range(10, 54))
			var shade := rng.randf_range(0.28, 0.55)
			draw_circle(p, rng.randf_range(9, 15), Color(shade * 0.35, shade, shade * 0.3, 0.72))


# Extra ground detail for each map theme. Uses the same rng, so it stays the same on every device.
func _draw_theme(c: Vector2i, rng: RandomNumberGenerator) -> void:
	var o := Vector2(c) * CELL
	match theme:
		"sand":
			if rng.randf() < 0.3:
				var y := rng.randf_range(16, 48)
				draw_line(o + Vector2(8, y), o + Vector2(56, y + 3), Color(0.72, 0.56, 0.3, 0.3), 2.0)
		"snow":
			if rng.randf() < 0.35:
				var p := o + Vector2(rng.randf_range(8, 56), rng.randf_range(8, 56))
				draw_circle(p, 2.0, Color(1, 1, 1, 0.6))
		"cracks":
			if rng.randf() < 0.2:
				var p := o + Vector2(rng.randf_range(16, 48), rng.randf_range(16, 48))
				var dir := rng.randf_range(0, TAU)
				for i in 3:
					var next := p + Vector2(cos(dir), sin(dir)) * rng.randf_range(8, 14)
					draw_line(p, next, Color(0.1, 0.08, 0.08, 0.45), 2.0)
					p = next
					dir += rng.randf_range(-0.8, 0.8)
		"moss":
			if rng.randf() < 0.3:
				var p := o + Vector2(rng.randf_range(10, 54), rng.randf_range(10, 54))
				draw_circle(p, rng.randf_range(4, 7), Color(0.22, 0.42, 0.2, 0.5))
