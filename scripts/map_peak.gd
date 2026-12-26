extends Node2D

# Frostpeak: 4-player map. Symmetric, every spawn reaches the center.
# Legend:  # wall   R rock (blocks)   = stone path   . snow   S spawn

const DISPLAY_NAME := "Frostpeak"
const TILE_TEXTURE := "res://assets/tiles.png"
const SOURCE_ID := 0
const TILE_PX := 256
const CELL_PX := 64
const TILE_SCALE := 0.25  # 256px tiles drawn at 64px per cell

const SNOW_TILES := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]
const PATH_TILES := [Vector2i(0, 2), Vector2i(1, 3)]
const WALL_TILE := Vector2i(9, 2)
const ROCK_TILE := Vector2i(6, 3)

const MAP := [
	"########################",
	"#......................#",
	"#.S..................S.#",
	"#.====================.#",
	"#.=.......R..R.......=.#",
	"#.=....R........R....=.#",
	"#.=..................=.#",
	"#.====================.#",
	"#.====================.#",
	"#.=..................=.#",
	"#.=....R........R....=.#",
	"#.=.......R..R.......=.#",
	"#.====================.#",
	"#.S..................S.#",
	"#......................#",
	"########################",
]

var spawn_points: Array[Vector2] = []


func _ready() -> void:
	var layer := TileMapLayer.new()
	layer.tile_set = _build_tileset()
	layer.scale = Vector2(TILE_SCALE, TILE_SCALE)
	add_child(layer)
	_paint(layer)

	var map_w: int = MAP[0].length()
	var map_h: int = MAP.size()
	var cam := Camera2D.new()
	cam.position = Vector2(map_w * CELL_PX / 2.0, map_h * CELL_PX / 2.0)
	cam.zoom = Vector2(0.68, 0.68)
	add_child(cam)
	cam.make_current()

	var players := preload("res://scripts/players.gd").new()
	players.name = "Players"
	players.spawns = spawn_points
	players.bounds = Vector2(MAP[0].length(), MAP.size()) * CELL_PX
	add_child(players)


func get_spawn_points() -> Array[Vector2]:
	return spawn_points


func _build_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE_PX, TILE_PX)
	ts.add_physics_layer()

	var src := TileSetAtlasSource.new()
	src.texture = load(TILE_TEXTURE)
	src.texture_region_size = Vector2i(TILE_PX, TILE_PX)
	ts.add_source(src, SOURCE_ID)

	var all_tiles: Array[Vector2i] = []
	all_tiles.append_array(SNOW_TILES)
	all_tiles.append_array(PATH_TILES)
	all_tiles.append(WALL_TILE)
	all_tiles.append(ROCK_TILE)
	for coords in all_tiles:
		src.create_tile(coords)

	# Solid collision for walls and rocks
	var half := TILE_PX / 2.0
	var poly := PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half),
		Vector2(half, half), Vector2(-half, half),
	])
	for coords in [WALL_TILE, ROCK_TILE]:
		var td := src.get_tile_data(coords, 0)
		td.add_collision_polygon(0)
		td.set_collision_polygon_points(0, 0, poly)

	return ts


func _paint(layer: TileMapLayer) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42  # same map every time

	for y in MAP.size():
		var row: String = MAP[y]
		for x in row.length():
			var cell := Vector2i(x, y)
			var ch: String = row[x]
			match ch:
				"#":
					layer.set_cell(cell, SOURCE_ID, WALL_TILE)
				"R":
					layer.set_cell(cell, SOURCE_ID, ROCK_TILE)
				"=":
					layer.set_cell(cell, SOURCE_ID, PATH_TILES[rng.randi() % PATH_TILES.size()])
				"S":
					layer.set_cell(cell, SOURCE_ID, SNOW_TILES[rng.randi() % SNOW_TILES.size()])
					spawn_points.append(Vector2((x + 0.5) * CELL_PX, (y + 0.5) * CELL_PX))
				_:
					layer.set_cell(cell, SOURCE_ID, SNOW_TILES[rng.randi() % SNOW_TILES.size()])
