extends Node2D

# One script for the arena maps. Each layout is the top-left quarter of the map,
# mirrored sideways and downwards, so every side is equal.
# Legend:  # wall   C crate   B barrel   S spawn   . floor
#          G bush (hides you)   ~ water (blocks walking, not bullets)

const TILE_TEXTURE := "res://assets/tiles.png"
const TILE_PX := 256
const CELL_PX := 64
const Decor := preload("res://scripts/decor.gd")
const WATER_LAYER := 4

const WALL := Vector2i(9, 2)
const CRATE := Vector2i(0, 6)
const BARREL := Vector2i(1, 6)

const MAPS := {
	"jungle": {
		"theme": "moss",
		"floor": [Vector2i(0, 0), Vector2i(1, 0)],
		"tint": Color(0.45, 0.62, 0.32),
		"quarter": [
			"##############",
			"#.....GG......",
			"#.S..........G",
			"#....##..GG..G",
			"#GG..#...GG...",
			"#GG.......C...",
			"#....C......#.",
			"#..GG.....B...",
			"#~~..~~~~~....",
		],
	},
	"base": {
		"theme": "",
		"floor": [Vector2i(4, 2), Vector2i(5, 3)],
		"tint": Color(0.75, 0.72, 0.62),
		"quarter": [
			"##############",
			"#.....#.......",
			"#.S...#...CC..",
			"#.........C...",
			"###.###......#",
			"#GG....B..#...",
			"#GG...##..#...",
			"#........G....",
			"#..CC.....GG.B",
		],
	},
	"dunes": {
		"theme": "sand",
		"floor": [Vector2i(1, 2), Vector2i(0, 3)],
		"quarter": [
			"############",
			"#...........",
			"#.S...C.....",
			"#.....C..B..",
			"#..CC.......",
			"#......S....",
			"#...B....CC.",
			"#...........",
		],
	},
	"warehouse": {
		"theme": "cracks",
		"floor": [Vector2i(0, 2), Vector2i(1, 3)],
		"quarter": [
			"############",
			"#S....#.....",
			"#.CC..#.S...",
			"#.CC........",
			"#.....#..CC.",
			"###.###....#",
			"#.....B.....",
			"#...........",
		],
	},
	"lava": {
		"theme": "cracks",
		"floor": [Vector2i(3, 2), Vector2i(2, 3)],
		"quarter": [
			"############",
			"#S..........",
			"#..##...S...",
			"#..#........",
			"#......#####",
			"#...B..#....",
			"#..BB..#....",
			"#...........",
		],
	},
	"beach": {
		"theme": "sand",
		"floor": [Vector2i(0, 0), Vector2i(1, 0)],
		"tint": Color(0.93, 0.8, 0.52),
		"quarter": [
			"~~~~~~~~~~~~~~",
			"~~~...........",
			"~~.S......GG..",
			"~....C........",
			"~.......~~....",
			"~..GG...~~...C",
			"~..GG.........",
			"~.....B...S...",
			"~...C.......~~",
			"~..........~~~",
		],
	},
	"city": {
		"theme": "cracks",
		"floor": [Vector2i(4, 2), Vector2i(5, 3)],
		"tint": Color(0.5, 0.52, 0.58),
		"quarter": [
			"##############",
			"#.............",
			"#.S....C......",
			"#...####...###",
			"#...####...#..",
			"#...##........",
			"#.........B...",
			"#..C...S......",
			"###...####..C.",
			"#.....####....",
		],
	},
	"swamp": {
		"theme": "moss",
		"floor": [Vector2i(0, 0), Vector2i(1, 0)],
		"tint": Color(0.3, 0.38, 0.27),
		"quarter": [
			"##############",
			"#...GG....~~..",
			"#.S.GG....~~..",
			"#.....~~......",
			"#GG...~~...GG.",
			"#GG.......BGG.",
			"#...~~........",
			"#...~~..S..~~~",
			"#.GG.......~~~",
			"#.GG..C.......",
		],
	},
	"ice": {
		"theme": "snow",
		"floor": [Vector2i(1, 1), Vector2i(0, 1)],
		"tint": Color(0.72, 0.86, 1.0),
		"quarter": [
			"##############",
			"#.............",
			"#.S....##.....",
			"#......##..C..",
			"#..##.........",
			"#..##...~~~~..",
			"#.......~~~~..",
			"#....S........",
			"#.C....##.....",
			"#......##....B",
		],
	},
	"temple": {
		"theme": "cracks",
		"floor": [Vector2i(4, 2), Vector2i(5, 3)],
		"tint": Color(0.82, 0.62, 0.4),
		"quarter": [
			"##############",
			"#.............",
			"#.S..#..#..#..",
			"#.............",
			"#..GG....#####",
			"#..GG....#....",
			"#....#...#.S..",
			"#.............",
			"#....#...#..C.",
			"#..B.....#....",
		],
	},
	"castle": {
		"theme": "cracks",
		"floor": [Vector2i(4, 2), Vector2i(5, 3)],
		"tint": Color(0.62, 0.62, 0.7),
		"quarter": [
			"##############",
			"#.............",
			"#.S...........",
			"#...###.###...",
			"#...#.....C...",
			"#...#..S......",
			"#.......##.###",
			"#...#...#.....",
			"#...###.#..B..",
			"#GG...........",
		],
	},
	"graveyard": {
		"theme": "cracks",
		"floor": [Vector2i(0, 0), Vector2i(1, 0)],
		"tint": Color(0.36, 0.36, 0.44),
		"quarter": [
			"##############",
			"#.....GG......",
			"#.S...........",
			"#...#..#..#..#",
			"#.............",
			"#GG.#..#..#...",
			"#GG......S....",
			"#...#..#..#..#",
			"#.............",
			"#..C....GG....",
		],
	},
	"farm": {
		"theme": "",
		"floor": [Vector2i(0, 0), Vector2i(1, 0)],
		"tint": Color(0.72, 0.6, 0.32),
		"quarter": [
			"##############",
			"#.............",
			"#.S..GGGG.....",
			"#....GGGG..CC.",
			"#.............",
			"#.####....GGGG",
			"#.#..B....GGGG",
			"#.......S.....",
			"#..GGG.....#..",
			"#..GGG..B..#..",
		],
	},
	"islands": {
		"theme": "sand",
		"floor": [Vector2i(1, 2), Vector2i(0, 3)],
		"tint": Color(0.95, 0.86, 0.6),
		"quarter": [
			"~~~~~~~~~~~~~~",
			"~.....~~~~....",
			"~.S...~~~~..C.",
			"~.............",
			"~.....~~~~.S..",
			"~~~.~~~~~~....",
			"~~~.~~~~~~~.~~",
			"~........~~.~~",
			"~..GG.........",
			"~..GG..C......",
		],
	},
	"maze": {
		"theme": "",
		"floor": [Vector2i(0, 2), Vector2i(1, 3)],
		"tint": Color(0.7, 0.78, 0.7),
		"quarter": [
			"##############",
			"#.............",
			"#.S..#....#...",
			"#....#....#...",
			"#..###..###..#",
			"#.............",
			"#....#..S.#...",
			"###..#....###.",
			"#....##.......",
			"#.........G#..",
		],
	},
	"oasis": {
		"theme": "sand",
		"floor": [Vector2i(1, 2), Vector2i(0, 3)],
		"tint": Color(1.0, 0.9, 0.7),
		"quarter": [
			"############",
			"#...........",
			"#.S.....C...",
			"#....##.....",
			"#...........",
			"#.C.....GGGG",
			"#......GG~~~",
			"#..S...G~~~~",
		],
	},
	"zombie": {
		"theme": "cracks",
		"floor": [Vector2i(0, 0), Vector2i(1, 0)],
		"tint": Color(0.36, 0.42, 0.36),
		"quarter": [
			"##############",
			"#.....GG......",
			"#.S...........",
			"#...####...C..",
			"#...#.........",
			"#.......GG....",
			"#GG..B..GG....",
			"#GG...........",
			"#...###..S....",
			"#.............",
		],
	},
}

@export var map_id := "dunes"

var spawn_points: Array[Vector2] = []
var bushes: Dictionary = {}  # cell -> true


func _ready() -> void:
	var data: Dictionary = MAPS[map_id]
	var rows: Array[String] = []
	for line: String in data["quarter"]:
		rows.append(line + line.reverse())
	for i in range(rows.size() - 1, -1, -1):
		rows.append(rows[i])

	var tiles := _build_tileset(data["floor"])
	var ground := _add_layer(tiles)
	var decor := Decor.new()
	decor.theme = data.get("theme", "")
	add_child(decor)
	var objects := _add_layer(tiles)
	ground.modulate = data.get("tint", Color.WHITE)
	var water := StaticBody2D.new()
	water.collision_layer = WATER_LAYER
	add_child(water)
	for y in rows.size():
		for x in rows[y].length():
			var cell := Vector2i(x, y)
			ground.set_cell(cell, 0, data["floor"][(x + y) % 2])
			if rows[y][x] in ["#", "C", "B"]:
				decor.blocks.append(cell)
			match rows[y][x]:
				"#": objects.set_cell(cell, 0, WALL)
				"C": objects.set_cell(cell, 0, CRATE)
				"B": objects.set_cell(cell, 0, BARREL)
				"G": bushes[cell] = true
				"~":
					decor.water.append(cell)
					_add_water(water, cell)
				".":
					decor.plain.append(cell)
				"S": spawn_points.append(Vector2((x + 0.5) * CELL_PX, (y + 0.5) * CELL_PX))

	var leaves := Decor.new()
	leaves.bushes = bushes.keys()
	leaves.z_index = 1  # drawn over players

	var players := preload("res://scripts/players.gd").new()
	players.name = "Players"
	players.spawns = spawn_points
	players.bounds = Vector2(rows[0].length(), rows.size()) * CELL_PX
	add_child(players)
	add_child(leaves)


func is_bush(pos: Vector2) -> bool:
	return bushes.has(Vector2i((pos / CELL_PX).floor()))


func _add_water(body: StaticBody2D, cell: Vector2i) -> void:
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(CELL_PX, CELL_PX)
	shape.shape = rect
	shape.position = (Vector2(cell) + Vector2(0.5, 0.5)) * CELL_PX
	body.add_child(shape)


func _add_layer(tiles: TileSet) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.tile_set = tiles
	layer.scale = Vector2.ONE * CELL_PX / TILE_PX
	add_child(layer)
	return layer


func _build_tileset(floors: Array) -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE_PX, TILE_PX)
	ts.add_physics_layer()
	var src := TileSetAtlasSource.new()
	src.texture = load(TILE_TEXTURE)
	src.texture_region_size = Vector2i(TILE_PX, TILE_PX)
	ts.add_source(src, 0)
	for coords in floors:
		src.create_tile(coords)
	var half := TILE_PX / 2.0
	var square := PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half),
		Vector2(half, half), Vector2(-half, half),
	])
	for coords in [WALL, CRATE, BARREL]:
		src.create_tile(coords)
		var td := src.get_tile_data(coords, 0)
		td.add_collision_polygon(0)
		td.set_collision_polygon_points(0, 0, square)
	return ts
