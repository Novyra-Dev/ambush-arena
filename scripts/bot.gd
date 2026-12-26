extends RefCounted

# The brain of one bot: find the nearest player, walk to them, shoot when visible.
const SIGHT := 380.0
const KEEP_DISTANCE := 150.0
const FIRE_DELAY := 0.8   # higher = easier bot
const REACTION := 0.7     # seconds before the first shot
const SPREAD := 0.15      # aim error in radians

var dir := Vector2.ZERO
var aim := Vector2.ZERO
var shot := Vector2.ZERO  # non-zero on the frame the bot fires

var _cooldown := 0.0
var _seen := 0.0
var _last_seen := Vector2.ZERO


func think(me: CharacterBody2D, targets: Array, grid: AStarGrid2D, delta: float) -> void:
	dir = Vector2.ZERO
	aim = Vector2.ZERO
	shot = Vector2.ZERO
	_cooldown -= delta
	var target: Node2D = null
	for t in targets:
		if t.in_bush and t.reveal <= 0.0 and me.position.distance_to(t.position) >= 96.0:
			continue  # cannot see into the bush
		if t.hp > 0 and (target == null or me.position.distance_to(t.position) < me.position.distance_to(target.position)):
			target = t
	if target == null:
		# Search the last place someone was seen, or the middle of the map.
		_seen = 0.0
		var goal := _last_seen if _last_seen != Vector2.ZERO else Vector2(grid.region.size) * grid.cell_size / 2.0
		if me.position.distance_to(goal) < 40.0:
			_last_seen = Vector2.ZERO
			return
		var search := grid.get_point_path(_cell(grid, me.position), _cell(grid, goal), true)
		if search.size() > 1:
			dir = me.position.direction_to(search[1])
		return
	_last_seen = target.position

	var distance := me.position.distance_to(target.position)
	var query := PhysicsRayQueryParameters2D.create(me.position, target.position, 1)
	var visible := distance < SIGHT and me.get_world_2d().direct_space_state.intersect_ray(query).is_empty()
	if visible:
		_seen += delta
		aim = me.position.direction_to(target.position)
		if distance > KEEP_DISTANCE:
			dir = aim
		if _seen >= REACTION and _cooldown <= 0.0:
			_cooldown = FIRE_DELAY
			shot = aim.rotated(randf_range(-SPREAD, SPREAD))
	else:
		_seen = 0.0

	# Follow the path when the target is hidden, or when a corner blocks the way.
	if not visible or (dir != Vector2.ZERO and me.test_move(me.transform, dir * 8.0)):
		var path := grid.get_point_path(_cell(grid, me.position), _cell(grid, target.position), true)
		if path.size() > 1:
			dir = me.position.direction_to(path[1])


func _cell(grid: AStarGrid2D, pos: Vector2) -> Vector2i:
	var c := Vector2i(pos / grid.cell_size)
	return c.clamp(Vector2i.ZERO, grid.region.size - Vector2i.ONE)
