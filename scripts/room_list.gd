extends Control

const MAIN_MENU := "res://scenes/main_menu.tscn"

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
	var box := UI.make_screen(self)
	box.add_child(UI.make_title("Rooms"))

	_status = UI.make_label("")
	box.add_child(_status)

	# Host row
	var host_row := HBoxContainer.new()
	host_row.add_theme_constant_override("separation", UI.SEPARATION)
	box.add_child(host_row)
	_name_edit = UI.make_line_edit("Room name")
	host_row.add_child(_name_edit)
	host_row.add_child(UI.make_row_button("Host", _on_host_pressed))

	# Start a match (solo, or as the host)
	var maps_row := GridContainer.new()
	maps_row.columns = 4
	maps_row.add_theme_constant_override("h_separation", UI.SEPARATION)
	maps_row.add_theme_constant_override("v_separation", UI.SEPARATION)
	box.add_child(UI.make_section("Start a match"))
	box.add_child(maps_row)
	for map in [["Frostpeak", "peak"], ["Dunes", "dunes"],
			["Warehouse", "warehouse"], ["Lava Fort", "lava"],
			["Jungle", "jungle"], ["Outpost", "base"],
			["Beach", "beach"], ["City", "city"], ["Swamp", "swamp"],
			["Frozen Lake", "ice"], ["Temple", "temple"]]:
		var path := "res://scenes/map_%s.tscn" % map[1]
		maps_row.add_child(UI.make_button(map[0], Net.start_match.bind(path)))
	var bots := UI.make_button("Bots: %d" % Net.bot_count, func(): pass)
	bots.pressed.connect(func():
		Net.bot_count = (Net.bot_count + 1) % 4
		bots.text = "Bots: %d" % Net.bot_count)
	maps_row.add_child(bots)

	_lan_box.add_theme_constant_override("separation", UI.SEPARATION)
	_online_box.add_theme_constant_override("separation", UI.SEPARATION)
	box.add_child(_lan_box)
	box.add_child(_online_box)

	# Rooms on the local network
	_lan_box.add_child(UI.make_section("Rooms on your network"))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 80)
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
