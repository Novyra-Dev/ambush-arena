extends Node2D

const SPEED := 700.0

var dir := Vector2.RIGHT
var shooter: CollisionObject2D
var life := 1.0
var shooter_id := 0


func _physics_process(delta: float) -> void:
	var next := position + dir * SPEED * delta
	var query := PhysicsRayQueryParameters2D.create(position, next, 3)
	query.hit_from_inside = true
	if is_instance_valid(shooter):
		query.exclude = [shooter.get_rid()]
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if hit:
		# Each device only damages its own player, so a hit counts once.
		var target = hit.collider
		if target.has_method("damage") and target.is_local:
			target.damage(20, shooter_id)
		queue_free()
		return
	position = next
	life -= delta
	if life <= 0.0:
		queue_free()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 3.0, Color(1.0, 0.8, 0.2))
