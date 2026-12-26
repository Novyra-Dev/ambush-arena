class_name RelayPeer
extends MultiplayerPeerExtension

# Lets the normal RPC code run through relay_server/relay.py with a room code.

const TIMEOUT_MS := 10000

signal code_ready(code: String)
signal lost  # the host's link to the relay dropped

var code := ""
var error := ""

var _ws := WebSocketPeer.new()
var _status := MultiplayerPeer.CONNECTION_DISCONNECTED
var _hosting := false
var _id := 1
var _hello := {}
var _hello_sent := false
var _started := 0
var _inbox: Array = []  # [sender, bytes]
var _target := 0
var _mode := MultiplayerPeer.TRANSFER_MODE_RELIABLE
var _channel := 0
var _refuse := false


func open(url: String, join_code: String = "") -> Error:
	_hosting = join_code.is_empty()
	if _hosting:
		_hello = {"host": true}
	else:
		_id = randi_range(2, 2147483646)
		_hello = {"join": join_code, "id": _id}
	_ws.inbound_buffer_size = 1 << 20
	_ws.outbound_buffer_size = 1 << 20
	var err := _ws.connect_to_url(url)
	if err == OK:
		_status = MultiplayerPeer.CONNECTION_CONNECTING
		_started = Time.get_ticks_msec()
	return err


func _poll() -> void:
	if _status == MultiplayerPeer.CONNECTION_DISCONNECTED:
		return
	_ws.poll()
	var state := _ws.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN and not _hello_sent:
		_hello_sent = true
		_ws.send_text(JSON.stringify(_hello))
	while _ws.get_available_packet_count() > 0:
		var data := _ws.get_packet()
		if _ws.was_string_packet():
			_control(data.get_string_from_utf8())
		elif data.size() >= 4:
			_inbox.append([data.decode_s32(0), data.slice(4)])
		if _status == MultiplayerPeer.CONNECTION_DISCONNECTED:
			return
	if state == WebSocketPeer.STATE_CLOSED:
		_drop("Lost connection to the server")
	elif _status == MultiplayerPeer.CONNECTION_CONNECTING and Time.get_ticks_msec() - _started > TIMEOUT_MS:
		_drop("Server did not answer")


func _control(text: String) -> void:
	var msg: Variant = JSON.parse_string(text)
	if not msg is Dictionary:
		return
	if msg.has("error"):
		_drop(str(msg["error"]))
	elif msg.has("code"):
		code = str(msg["code"])
		_status = MultiplayerPeer.CONNECTION_CONNECTED
		if not _hosting:
			peer_connected.emit(1)
		code_ready.emit(code)
	elif msg.has("joined") and _hosting:
		peer_connected.emit(int(msg["joined"]))
	elif msg.has("left") and _hosting:
		peer_disconnected.emit(int(msg["left"]))


func _drop(reason: String) -> void:
	var was_hosting := _hosting and _status != MultiplayerPeer.CONNECTION_DISCONNECTED
	error = reason
	_close()
	if was_hosting:
		lost.emit.call_deferred()


func _close() -> void:
	_status = MultiplayerPeer.CONNECTION_DISCONNECTED
	_inbox.clear()
	_ws.close()
	_ws.poll()


func _disconnect_peer(peer: int, _force: bool) -> void:
	_ws.send_text(JSON.stringify({"kick": peer}))


func _put_packet_script(buffer: PackedByteArray) -> Error:
	if _status != MultiplayerPeer.CONNECTION_CONNECTED:
		return ERR_UNCONFIGURED
	var data := PackedByteArray([0, 0, 0, 0])
	data.encode_s32(0, _target)
	data.append_array(buffer)
	return _ws.send(data)


func _get_packet_script() -> PackedByteArray:
	return _inbox.pop_front()[1] if not _inbox.is_empty() else PackedByteArray()


func _get_available_packet_count() -> int:
	return _inbox.size()


func _get_packet_peer() -> int:
	return _inbox[0][0] if not _inbox.is_empty() else 0


func _get_packet_mode() -> MultiplayerPeer.TransferMode:
	return MultiplayerPeer.TRANSFER_MODE_RELIABLE


func _get_packet_channel() -> int:
	return 0


func _get_max_packet_size() -> int:
	return 16000  # the server refuses messages over 16 KB


func _set_target_peer(peer: int) -> void:
	_target = peer


func _set_transfer_mode(mode: MultiplayerPeer.TransferMode) -> void:
	_mode = mode


func _get_transfer_mode() -> MultiplayerPeer.TransferMode:
	return _mode


func _set_transfer_channel(channel: int) -> void:
	_channel = channel


func _get_transfer_channel() -> int:
	return _channel


func _set_refuse_new_connections(enable: bool) -> void:
	_refuse = enable


func _is_refusing_new_connections() -> bool:
	return _refuse


func _is_server() -> bool:
	return _hosting


func _is_server_relay_supported() -> bool:
	return true


func _get_unique_id() -> int:
	return _id


func _get_connection_status() -> MultiplayerPeer.ConnectionStatus:
	return _status
