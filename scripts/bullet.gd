extends Node2D

const SPEED := 700.0
const Effect := preload("res://scripts/effect.gd")

var dir := Vector2.RIGHT
var shooter: CollisionObject2D
var ignore: Array[RID] = []  # teammates
var life := 1.0
var shooter_id := 0
var color := Color(1.0, 0.8, 0.2)
var mine := false  # fired by the player on this device
var _travelled := 0.0


func _physics_process(delta: float) -> void:
	var next := position + dir * SPEED * delta
	var query := PhysicsRayQueryParameters2D.create(position, next, 3)
	query.hit_from_inside = true
	if is_instance_valid(shooter):
		var skip: Array[RID] = [shooter.get_rid()]
		skip.append_array(ignore)
		query.exclude = skip
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if hit:
		# Each device only damages its own player, so a hit counts once.
		var target = hit.collider
		if target.has_method("damage"):
			if mine and target.protect <= 0.0:
				Sfx.play(self, "marker")
			if target.is_local:
				target.damage(20, shooter_id)
		else:
			var sparks := Effect.new()
			sparks.position = hit.position
			sparks.color = color
			sparks.count = 6
			get_parent().add_child(sparks)
			Sfx.play(self, "impact", hit.position)
		queue_free()
		return
	position = next
	_travelled += SPEED * delta
	queue_redraw()
	life -= delta
	if life <= 0.0:
		queue_free()


func _draw() -> void:
	draw_line(-dir * minf(_travelled, 26.0), Vector2.ZERO, Color(color, 0.45), 4.0)
	draw_circle(Vector2.ZERO, 6.0, Color(color, 0.3))
	draw_circle(Vector2.ZERO, 3.0, color.lightened(0.5))
