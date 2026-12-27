extends Node

# Networking autoload: hosting, joining, LAN room discovery, and character sync.
# No dedicated server: the host runs the ENet server itself.

signal rooms_changed
signal status_changed(text: String)

const GAME_PORT := 7777
const DISCOVERY_PORT := 7778
const MAX_PLAYERS := 12
const CHARACTER_COUNT := 18
const BROADCAST_INTERVAL := 1.0
const ROOM_TIMEOUT := 3.0
const MAGIC := "TDS1"

# ip -> {id, name, players, max, last_seen}
var rooms: Dictionary = {}
var room_name := ""
var is_hosting := false
var current_map := ""
var bot_count := 0   # chosen on the Rooms screen
var team_mode := false  # chosen on the Rooms screen
var match_teams := false  # 2 vs 2 in the running match
var match_bots := 0  # bots in the running match, set by the host

# Character chosen on this device (0 to CHARACTER_COUNT - 1), and every player's choice in the room.
var selected_character := 0
var player_characters: Dictionary = {}  # peer_id -> character index
var player_names: Dictionary = {}  # peer_id -> name
var _music := AudioStreamPlayer.new()

var _host_id := 0
var _listener := PacketPeerUDP.new()
var _broadcaster := PacketPeerUDP.new()
var _broadcast_timer := 0.0
var _listening := false


func _ready() -> void:
	Prefs.load_file()
	selected_character = Prefs.character
	var song: AudioStreamOggVorbis = load("res://assets/sounds/music.ogg")
	song.loop = true
	_music.stream = song
	add_child(_music)
	apply_music()
	_music.play()
	_host_id = randi()
	_listening = _listener.bind(DISCOVERY_PORT) == OK
	if not _listening:
		push_warning("Could not bind discovery port %d" % DISCOVERY_PORT)
	_broadcaster.set_broadcast_enabled(true)
	_broadcaster.set_dest_address("255.255.255.255", DISCOVERY_PORT)

	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)


func _process(delta: float) -> void:
	if is_hosting and multiplayer.multiplayer_peer is ENetMultiplayerPeer:  # LAN rooms only
		_broadcast_timer -= delta
		if _broadcast_timer <= 0.0:
			_broadcast_timer = BROADCAST_INTERVAL
			_send_room_info()

	if _listening:
		_read_rooms()
		_expire_rooms()


# ---------- Public API ----------

func apply_music() -> void:
	_music.volume_db = linear_to_db(maxf(Prefs.music, 0.001)) - 8.0
	_music.stream_paused = Prefs.music <= 0.0

# Godot always has an offline peer by default, so only real peers count.
func in_room() -> bool:
	return multiplayer.multiplayer_peer is ENetMultiplayerPeer or multiplayer.multiplayer_peer is RelayPeer

func host_room(name_text: String) -> void:
	if in_room():
		status_changed.emit("Leave the current room first")
		return

	var peer := ENetMultiplayerPeer.new()
	# create_server's limit counts clients only, so the host takes one of the 12 slots.
	var err := peer.create_server(GAME_PORT, MAX_PLAYERS - 1)
	if err != OK:
		status_changed.emit("Failed to create room (%s)" % error_string(err))
		return

	multiplayer.multiplayer_peer = peer
	room_name = name_text.replace("|", " ").strip_edges()
	if room_name.is_empty():
		room_name = "Room"
	is_hosting = true
	_broadcast_timer = 0.0
	player_characters = {1: selected_character}
	player_names = {1: Prefs.player_name}
	status_changed.emit("Hosting '%s'" % room_name)


func join_room(ip: String) -> void:
	if in_room():
		status_changed.emit("Leave the current room first")
		return

	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, GAME_PORT)
	if err != OK:
		status_changed.emit("Failed to connect (%s)" % error_string(err))
		return

	multiplayer.multiplayer_peer = peer
	status_changed.emit("Connecting to %s..." % ip)


# ---------- Online (room code through the relay server) ----------

func host_online(url: String) -> void:
	_open_relay(url, "")


func join_online(url: String, code: String) -> void:
	if code.strip_edges().is_empty():
		status_changed.emit("Enter the room code")
		return
	_open_relay(url, code.strip_edges().to_upper())


func _open_relay(url: String, code: String) -> void:
	if in_room():
		status_changed.emit("Leave the current room first")
		return
	url = url.strip_edges()
	if url.is_empty():
		status_changed.emit("Enter the server address")
		return
	if not url.contains("://"):
		url = "ws://" + url + ("" if url.contains(":") else ":8765")
	Prefs.relay_url = url
	Prefs.save_file()
	var peer := RelayPeer.new()
	var err := peer.open(url, code)
	if err != OK:
		status_changed.emit("Bad server address")
		return
	peer.code_ready.connect(_on_relay_code)
	peer.lost.connect(_on_relay_lost.bind(peer))
	multiplayer.multiplayer_peer = peer
	if code.is_empty():
		is_hosting = true
		room_name = "Online"
		player_characters = {1: selected_character}
		player_names = {1: Prefs.player_name}
	status_changed.emit("Connecting to the server...")


func _on_relay_code(code: String) -> void:
	if is_hosting:
		room_name = code
		status_changed.emit("Room code: %s" % code)


func _on_relay_lost(peer: RelayPeer) -> void:
	if multiplayer.multiplayer_peer == peer:
		status_changed.emit(peer.error)
		_on_server_disconnected()


func leave() -> void:
	if in_room():
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	is_hosting = false
	current_map = ""
	room_name = ""
	player_characters.clear()
	player_names.clear()
	status_changed.emit("Not connected")


# Called from the Characters screen. Works inside a room too.
func set_character(index: int) -> void:
	selected_character = index
	Prefs.character = index
	Prefs.save_file()
	if not in_room():
		return
	if is_hosting:
		player_characters[1] = index
		_sync_characters.rpc(player_characters, player_names)
	elif multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		_register_character.rpc_id(1, index, Prefs.player_name)


# ---------- Match ----------

# Host (or solo player) picks a map; everyone in the room loads it.
func start_match(path: String) -> void:
	if in_room() and multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		status_changed.emit("Still connecting...")
	elif not in_room():
		_load_map(path, bot_count, team_mode)
	elif is_hosting:
		_load_map.rpc(path, bot_count, team_mode)
	else:
		status_changed.emit("Only the host can start")


@rpc("authority", "reliable", "call_local")
func _load_map(path: String, bots: int, teams: bool) -> void:
	if not path.begins_with("res://scenes/map_"):
		return
	match_bots = clampi(bots, 0, 3)
	match_teams = teams
	current_map = path
	get_tree().change_scene_to_file(path)


# ---------- Character sync ----------

# Client -> host: tell the host which character this player uses.
@rpc("any_peer", "reliable")
func _register_character(index: int, player_name: String) -> void:
	if not is_hosting:
		return
	var sender := multiplayer.get_remote_sender_id()
	player_characters[sender] = clampi(index, 0, CHARACTER_COUNT - 1)
	player_names[sender] = Prefs.clean_name(player_name)
	_sync_characters.rpc(player_characters, player_names)


# Host -> everyone: full list of characters in the room.
@rpc("authority", "reliable", "call_local")
func _sync_characters(data: Dictionary, names: Dictionary) -> void:
	player_characters = data
	player_names = names


# ---------- Discovery ----------

func _send_room_info() -> void:
	var players := multiplayer.get_peers().size() + 1
	var msg := "%s|%d|%s|%d|%d" % [MAGIC, _host_id, room_name, players, MAX_PLAYERS]
	_broadcaster.put_packet(msg.to_utf8_buffer())


func _read_rooms() -> void:
	var changed := false
	while _listener.get_available_packet_count() > 0:
		var text := _listener.get_packet().get_string_from_utf8()
		var ip := _listener.get_packet_ip()
		var parts := text.split("|")
		if parts.size() != 5 or parts[0] != MAGIC:
			continue

		var id := parts[1].to_int()
		if id == _host_id:
			continue  # ignore our own broadcast

		var room_label := parts[2]
		var players := parts[3].to_int()
		var max_players := parts[4].to_int()

		var old: Dictionary = rooms.get(ip, {})
		if old.get("name", "") != room_label or old.get("players", -1) != players:
			changed = true

		rooms[ip] = {
			"id": id,
			"name": room_label,
			"players": players,
			"max": max_players,
			"last_seen": Time.get_ticks_msec() / 1000.0,
		}

	if changed:
		rooms_changed.emit()


func _expire_rooms() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var changed := false
	for ip in rooms.keys():
		if now - rooms[ip]["last_seen"] > ROOM_TIMEOUT:
			rooms.erase(ip)
			changed = true
	if changed:
		rooms_changed.emit()


# ---------- Connection callbacks ----------

func _on_connected() -> void:
	_register_character.rpc_id(1, selected_character, Prefs.player_name)
	status_changed.emit("Connected to room")


func _on_connection_failed() -> void:
	var relay := multiplayer.multiplayer_peer as RelayPeer
	status_changed.emit(relay.error if relay else "Connection failed")
	_reset_peer()


func _on_server_disconnected() -> void:
	status_changed.emit("Disconnected from room")
	_reset_peer()
	if current_map != "":
		current_map = ""
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _on_peer_connected(_id: int) -> void:
	if is_hosting:
		_update_host_status()
		if current_map != "":
			_load_map.rpc_id(_id, current_map, match_bots, match_teams)


func _on_peer_disconnected(id: int) -> void:
	if is_hosting:
		player_characters.erase(id)
		player_names.erase(id)
		_sync_characters.rpc(player_characters, player_names)
		_update_host_status()


func _update_host_status() -> void:
	status_changed.emit("Hosting '%s' - %d/%d players" % [room_name, multiplayer.get_peers().size() + 1, MAX_PLAYERS])


func _reset_peer() -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	is_hosting = false
	room_name = ""
	player_characters.clear()
	player_names.clear()
