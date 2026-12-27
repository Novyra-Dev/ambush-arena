extends Control

const MAIN_MENU := "res://scenes/main_menu.tscn"
const Arena := preload("res://scripts/map_arena.gd")
const Peak := preload("res://scripts/map_peak.gd")
const MAP_LIST := [["Frostpeak", "peak"], ["Dunes", "dunes"], ["Warehouse", "warehouse"],
		["Lava Fort", "lava"], ["Jungle", "jungle"], ["Outpost", "base"], ["Beach", "beach"],
		["City", "city"], ["Swamp", "swamp"], ["Frozen Lake", "ice"], ["Temple", "temple"],
		["Castle", "castle"], ["Graveyard", "graveyard"], ["Farm", "farm"],
		["Islands", "islands"], ["Maze", "maze"], ["Oasis", "oasis"],
		["Zombie Town", "zombie"]]

var _status: Label
var _name_edit: LineEdit
var _ip_edit: LineEdit
var _list_box: VBoxContainer
var _leave_button: Button
var _online := false
var _lan_box := VBoxContainer.new()
var _online_box := VBoxContainer.new()
var _url_edit: LineEdit
var _code_edit: LineEdit


func _ready() -> void:
	UI.make_background(self)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 20)
	center.add_child(columns)

	# Start a match (solo, or as the host)
	var left := UI.make_panel(columns, 0)
	var header := HBoxContainer.new()
	left.add_child(header)
	var heading := UI.make_section("Pick a map to start")
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	var match_button := UI.make_row_button("Mode: 2v2" if Net.team_mode else "Mode: 10 kills", func(): pass)
	match_button.pressed.connect(func():
		Net.team_mode = not Net.team_mode
		match_button.text = "Mode: 2v2" if Net.team_mode else "Mode: 10 kills")
	header.add_child(match_button)
	var bots := UI.make_row_button("Bots: %d" % Net.bot_count, func(): pass)
	bots.pressed.connect(func():
		Net.bot_count = (Net.bot_count + 1) % 4
		bots.text = "Bots: %d" % Net.bot_count)
	header.add_child(bots)
	var maps_grid := GridContainer.new()
	maps_grid.columns = 5
	maps_grid.add_theme_constant_override("h_separation", 8)
	maps_grid.add_theme_constant_override("v_separation", 8)
	left.add_child(maps_grid)
	for map in MAP_LIST:
		var path := "res://scenes/map_%s.tscn" % map[1]
		var card := UI.make_row_button(map[0], Net.start_match.bind(path))
		card.icon = _thumbnail(map[1])
		card.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		card.custom_minimum_size = Vector2(132, 130)
		card.add_theme_font_size_override("font_size", 16)
		maps_grid.add_child(card)

	# Playing with friends
	var box := UI.make_panel(columns, 420)
	box.add_child(UI.make_section("Play with friends"))
	_status = UI.make_label("")
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", UI.AMBER)
	box.add_child(_status)

	# Host row
	var host_row := HBoxContainer.new()
	host_row.add_theme_constant_override("separation", UI.SEPARATION)
	box.add_child(host_row)
	_name_edit = UI.make_line_edit("Room name")
	host_row.add_child(_name_edit)
	host_row.add_child(UI.highlight(UI.make_row_button("Host", _on_host_pressed)))

	_lan_box.add_theme_constant_override("separation", UI.SEPARATION)
	_online_box.add_theme_constant_override("separation", UI.SEPARATION)
	box.add_child(_lan_box)
	box.add_child(_online_box)

	# Rooms on the local network
	_lan_box.add_child(UI.make_section("Rooms on your network"))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 130)
	_lan_box.add_child(scroll)
	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", UI.SEPARATION)
	scroll.add_child(_list_box)

	# Manual IP join
	_lan_box.add_child(UI.make_section("Join by IP"))
	var ip_row := HBoxContainer.new()
	ip_row.add_theme_constant_override("separation", UI.SEPARATION)
	_lan_box.add_child(ip_row)
	_ip_edit = UI.make_line_edit("192.168.1.x")
	ip_row.add_child(_ip_edit)
	ip_row.add_child(UI.make_row_button("Join", _on_join_ip_pressed))

	# Internet play: the top Host button creates a room code.
	_online_box.add_child(UI.make_section("Server address"))
	_url_edit = UI.make_line_edit("example.com:8765")
	_url_edit.text = Prefs.relay_url
	_online_box.add_child(_url_edit)
	_online_box.add_child(UI.make_section("Join with a code"))
	var code_row := HBoxContainer.new()
	code_row.add_theme_constant_override("separation", UI.SEPARATION)
	_online_box.add_child(code_row)
	_code_edit = UI.make_line_edit("Room code")
	_code_edit.max_length = 6
	code_row.add_child(_code_edit)
	code_row.add_child(UI.make_row_button("Join", func(): Net.join_online(_url_edit.text, _code_edit.text)))
	_online_box.visible = false

	# Side by side, so Back stays on screen while in a room.
	var bottom_row := HBoxContainer.new()
	bottom_row.add_theme_constant_override("separation", UI.SEPARATION)
	box.add_child(bottom_row)
	_leave_button = UI.make_button("Leave room", _on_leave_pressed)
	_leave_button.visible = Net.in_room()
	bottom_row.add_child(_leave_button)
	var mode := UI.make_button("Play online", func(): pass)
	mode.pressed.connect(func():
		if Net.in_room():
			_status.text = "Leave the current room first"
			return
		_online = not _online
		_lan_box.visible = not _online
		_online_box.visible = _online
		_name_edit.editable = not _online
		mode.text = "Play on Wi-Fi" if _online else "Play online")
	bottom_row.add_child(mode)
	bottom_row.add_child(UI.make_back_button(_on_back_pressed))

	Net.rooms_changed.connect(_refresh_rooms)
	Net.status_changed.connect(_on_status_changed)
	_refresh_rooms()


func _exit_tree() -> void:
	if Net.rooms_changed.is_connected(_refresh_rooms):
		Net.rooms_changed.disconnect(_refresh_rooms)
	if Net.status_changed.is_connected(_on_status_changed):
		Net.status_changed.disconnect(_on_status_changed)


func _refresh_rooms() -> void:
	for child in _list_box.get_children():
		child.queue_free()

	if Net.rooms.is_empty():
		_list_box.add_child(UI.make_label("No rooms found yet"))
		return

	for ip in Net.rooms:
		var r: Dictionary = Net.rooms[ip]
		var text: String = "%s   %d/%d   (%s)" % [r["name"], r["players"], r["max"], ip]
		_list_box.add_child(UI.make_button(text, _on_room_pressed.bind(ip)))


func _on_status_changed(text: String) -> void:
	_status.text = text
	_leave_button.visible = Net.in_room()


func _on_host_pressed() -> void:
	if _online:
		Net.host_online(_url_edit.text)
	else:
		Net.host_room(_name_edit.text)


func _on_room_pressed(ip: String) -> void:
	Net.join_room(ip)


func _on_join_ip_pressed() -> void:
	var ip := _ip_edit.text.strip_edges()
	if ip.is_empty():
		_status.text = "Enter an IP address"
		return
	Net.join_room(ip)


func _on_leave_pressed() -> void:
	Net.leave()


func _on_back_pressed() -> void:
	Net.leave()
	get_tree().change_scene_to_file(MAIN_MENU)


# A small picture of the map, made from its layout.
func _thumbnail(id: String) -> ImageTexture:
	var rows: Array = []
	var floor_color := Color(0.8, 0.86, 0.92)  # snow
	if id == "peak":
		rows = Peak.MAP
	else:
		var data: Dictionary = Arena.MAPS[id]
		floor_color = data.get("tint", Color(0.72, 0.58, 0.4))
		for line: String in data["quarter"]:
			rows.append(line + line.reverse())
		for i in range(rows.size() - 1, -1, -1):
			rows.append(rows[i])
	var colors := {"#": Color(0.16, 0.2, 0.26), "R": Color(0.35, 0.38, 0.44), "C": Color(0.7, 0.45, 0.2),
			"B": Color(0.85, 0.8, 0.65), "G": Color(0.15, 0.55, 0.18), "~": Color(0.13, 0.42, 0.68)}
	var image := Image.create(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in rows[y].length():
			image.set_pixel(x, y, colors.get(rows[y][x], floor_color))
	image.resize(112, roundi(112.0 * image.get_height() / image.get_width()), Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(image)
