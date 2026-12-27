extends Node2D

# Spawns one player per peer and syncs their positions.
const Player := preload("res://scripts/player.gd")
const Joystick := preload("res://scripts/joystick.gd")
const Bullet := preload("res://scripts/bullet.gd")
const FIRE_DELAY := 0.25
const Bot := preload("res://scripts/bot.gd")
const WIN_KILLS := 10
const ZOMBIE_ID := -100  # lives on the zombie map, whatever the Bots setting
const NEAR := 96.0  # this close, a bush hides nobody
const REVEAL_TIME := 0.7

var spawns: Array[Vector2] = []
# 2 vs 2: two stages of two matches; 3 match wins take it (2-2 goes to a decider).
const ROUND_KILLS := 5
const TEAM_NAMES := ["BLUE", "RED"]
var team_of: Dictionary = {}  # id -> 0 or 1, decided by the host
var rounds := [0, 0]
var round_kills := [0, 0]
var players: Dictionary = {}  # peer_id -> player
var stick: Control
var aim_stick: Control
var bounds := Vector2.ZERO
var camera := Camera2D.new()
var cooldown := 0.0
var scores: Dictionary = {}  # peer_id -> kills, counted by the host
var winner := 0
var score_label := Label.new()
var winner_label := Label.new()
var board := Label.new()
var end_menu := ColorRect.new()
var again_button: Button
var wait_label: Label
var brains: Dictionary = {}  # bot id (negative) -> brain, host only
var grid: AStarGrid2D
var frames := 0
var shake := 0.0
var my_hp := 100
var shot_budget: Dictionary = {}  # peer_id -> [shots allowed, last time in ms]
var last_death: Dictionary = {}  # peer_id -> ms, host only


func _ready() -> void:
	Progress.start_match(Net.current_map, Net.in_room() and Net.player_characters.size() > 1)
	var hud := CanvasLayer.new()
	add_child(hud)
	stick = Joystick.new()
	hud.add_child(stick)
	aim_stick = Joystick.new()
	aim_stick.right_side = true
	aim_stick.radius = Joystick.RADIUS / Prefs.sensitivity
	hud.add_child(aim_stick)
	var back := Button.new()
	back.text = "Back"
	back.position = Vector2(16, 16)
	back.size = Vector2(110, 52)
	back.pressed.connect(_on_back)
	hud.add_child(back)
	score_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	score_label.add_theme_font_size_override("font_size", 26)
	score_label.add_theme_constant_override("outline_size", 8)
	score_label.add_theme_color_override("font_outline_color", Color.BLACK)
	hud.add_child(score_label)
	board.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	board.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	board.position += Vector2(-16, 16)
	board.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_theme_font_size_override("font_size", 18)
	board.add_theme_constant_override("outline_size", 6)
	board.add_theme_color_override("font_outline_color", Color.BLACK)
	hud.add_child(board)
	_build_end_menu(hud)
	_update_players()
	camera.zoom = Vector2(1.8, 1.8)
	camera.limit_right = int(bounds.x)
	camera.limit_bottom = int(bounds.y)
	camera.limit_left = 0
	camera.limit_top = 0
	add_child(camera)
	camera.position = players[multiplayer.get_unique_id()].position
	camera.make_current()
	_show_scores()
	if Net.in_room() and not multiplayer.is_server():
		_ask_scores.rpc_id(1)


func _physics_process(delta: float) -> void:
	if winner == 0:
		Progress.tick(delta)
	_update_players()
	_update_stealth(delta)
	_update_names()
	frames += 1
	if multiplayer.is_server() and (Net.match_teams or Net.match_bots > 0 or players.has(ZOMBIE_ID)) and frames > 3:
		_run_bots(delta)
	var id := multiplayer.get_unique_id()
	if not players.has(id):
		return
	var dir: Vector2 = stick.value
	if dir == Vector2.ZERO:
		dir = Vector2(
			float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if dir == Vector2.ZERO:
		dir = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var me = players[id]
	cooldown -= delta
	var aim := Vector2.ZERO
	if winner != 0:
		dir = Vector2.ZERO
	elif me.hp <= 0:
		dir = Vector2.ZERO
		me.tick_respawn(delta, _safe_spawn)
	else:
		aim = _read_aim(me)
	me.move(dir, aim, delta)
	camera.position = me.position
	# Being hit shakes the screen and buzzes the phone.
	if me.hp < my_hp:
		shake = 9.0
		Input.vibrate_handheld(120 if me.hp <= 0 else 40)
	my_hp = me.hp
	shake = move_toward(shake, 0.0, delta * 45.0)
	camera.offset = Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
	if aim != Vector2.ZERO and cooldown <= 0.0:
		cooldown = FIRE_DELAY
		if Net.in_room():
			_shoot.rpc(me.position, aim)
		_spawn_bullet(me, me.position, aim)
	if Net.in_room():
		_receive.rpc(me.position, dir, aim, me.hp)


# Right joystick on phones; mouse button (or Space) on a computer.
func _read_aim(me: Node2D) -> Vector2:
	if aim_stick.value.length() > 0.3:
		return aim_stick.value.normalized()
	if DisplayServer.is_touchscreen_available():
		return Vector2.ZERO
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and get_viewport().gui_get_hovered_control() == null:
		return me.position.direction_to(get_global_mouse_position())
	if Input.is_physical_key_pressed(KEY_SPACE):
		return Vector2.RIGHT.rotated(me.ROWS.find(me.row) * PI / 4.0)
	return Vector2.ZERO


func _spawn_bullet(shooter: CharacterBody2D, from: Vector2, aim: Vector2) -> void:
	if winner != 0:
		return  # a shot that arrives after the match ended
	var b := Bullet.new()
	b.add_to_group("bullets")
	b.position = from
	if shooter.zombie:
		b.color = Color(0.55, 1.0, 0.2)  # toxic spit
	b.dir = aim
	b.shooter = shooter
	b.mine = players.find_key(shooter) == multiplayer.get_unique_id()
	b.shooter_id = players.find_key(shooter)
	for o in players:
		if o != b.shooter_id and _same_team(o, b.shooter_id):
			b.ignore.append(players[o].get_rid())
	add_child(b)
	shooter.flash = 0.08
	shooter.reveal = REVEAL_TIME
	Sfx.play(self, "spit" if shooter.zombie else "shoot", from)


@rpc("any_peer", "reliable")
func _shoot(from: Vector2, aim: Vector2) -> void:
	var id := multiplayer.get_remote_sender_id()
	var p = players.get(id)
	if not p or p.hp <= 0 or not from.is_finite() or not aim.is_finite():
		return
	if from.distance_to(p.position) > 200.0 or not _may_shoot(id):
		return
	_spawn_bullet(p, from, aim.normalized())


# Same fire rate as ours, with a small reserve for packets that arrive together.
func _may_shoot(id: int) -> bool:
	var now := Time.get_ticks_msec()
	var budget: Array = shot_budget.get(id, [8.0, now])
	var left := minf(budget[0] + (now - budget[1]) / 1000.0 / FIRE_DELAY, 8.0)
	shot_budget[id] = [maxf(left - 1.0, 0.0), now]
	return left >= 1.0


# The spawn point whose nearest living opponent is the farthest away.
func _safe_spawn(who: Node2D) -> Vector2:
	var best: Vector2 = who.spawn
	var best_distance := -1.0
	for point in spawns:
		var nearest := INF
		for p in players.values():
			if p != who and p.hp > 0 and not _same_team(players.find_key(p), players.find_key(who)):
				nearest = minf(nearest, point.distance_to(p.position))
		if nearest > best_distance:
			best_distance = nearest
			best = point
	return best


# Keeps the players on screen matching who is connected.
func _update_players() -> void:
	var ids: Array = [multiplayer.get_unique_id()]
	ids.append_array(multiplayer.get_peers())
	ids.sort()
	for i in (maxi(0, 4 - ids.size()) if Net.match_teams else Net.match_bots):
		ids.append(-(i + 1))
	if get_parent().get("map_id") == "zombie" and not Net.match_teams:
		ids.append(ZOMBIE_ID)
	for id in players.keys():
		if not ids.has(id):
			players[id].queue_free()
			players.erase(id)
			scores.erase(id)
			team_of.erase(id)
			_show_scores()
	for i in ids.size():
		if not players.has(ids[i]):
			var p := Player.new()
			p.position = spawns[i % spawns.size()]
			if ids[i] == ZOMBIE_ID:
				p.position = bounds / 2.0  # it starts in the middle
			p.spawn = p.position
			p.died.connect(_on_local_death.bind(p))
			# The host owns the bots.
			p.is_local = ids[i] == multiplayer.get_unique_id() or (ids[i] < 0 and multiplayer.is_server())
			add_child(p)
			if ids[i] == ZOMBIE_ID:
				p.become_zombie()
			elif ids[i] < 0:
				p.sprite.modulate = Color(1.0, 0.55, 0.55)
			players[ids[i]] = p
	for id in players:
		if id == ZOMBIE_ID:
			continue
		var skin := 0  # bots keep the gunman
		if id == multiplayer.get_unique_id():
			skin = Net.selected_character
		elif id > 0:
			skin = Net.player_characters.get(id, 0)
		players[id].set_skin(skin)
	if Net.match_teams and multiplayer.is_server():
		var changed := false
		for id in ids:
			if not team_of.has(id):
				var blue := team_of.values().count(0)
				team_of[id] = 0 if blue <= team_of.size() - blue else 1
				_place(id)
				changed = true
		if changed and Net.in_room():
			_set_match.rpc(team_of, rounds, round_kills)
	if Net.match_teams:
		for id in players:
			if team_of.has(id):
				players[id].sprite.modulate = Color(0.65, 0.8, 1.0) if team_of[id] == 0 else Color(1.0, 0.6, 0.6)


@rpc("any_peer", "unreliable_ordered")
func _receive(pos: Vector2, dir: Vector2, aim: Vector2, hp: int) -> void:
	var p = players.get(multiplayer.get_remote_sender_id())
	if p and pos.is_finite() and dir.is_finite() and aim.is_finite():
		pos = pos.clamp(Vector2.ZERO, bounds)
		hp = clampi(hp, 0, 100)
		p.position = pos
		if p.hp != hp:
			p.set_hp(hp)
		p.animate(dir, aim, get_physics_process_delta_time())


# Each device decides for itself who it can see inside the bushes.
func _update_stealth(delta: float) -> void:
	var map := get_parent()
	if not map.has_method("is_bush"):
		return
	var me = players.get(multiplayer.get_unique_id())
	for p in players.values():
		p.reveal -= delta
		p.in_bush = p.hp > 0 and map.is_bush(p.position)
		var hidden: bool = p.in_bush and p.reveal <= 0.0
		if p == me:
			p.modulate.a = 0.55 if hidden else 1.0
		else:
			p.visible = not hidden or _same_team(players.find_key(p), multiplayer.get_unique_id()) or (me != null and me.position.distance_to(p.position) < NEAR)


# ---------- Bots (run on the host) ----------

func _run_bots(delta: float) -> void:
	if grid == null:
		_build_grid()
	var humans: Array = []
	for id in players:
		if id > 0:
			humans.append(players[id])
	for id in players:
		if id > 0:
			continue
		var bot = players[id]
		if not brains.has(id):
			brains[id] = Bot.new()
		var brain = brains[id]
		var dir := Vector2.ZERO
		var aim := Vector2.ZERO
		if winner == 0 and bot.hp <= 0:
			bot.tick_respawn(delta, _safe_spawn)
			brains[id] = Bot.new()  # react again like a new bot
		elif winner == 0:
			var targets := humans
			if Net.match_teams:
				targets = players.keys().filter(func(o): return not _same_team(o, id)).map(func(o): return players[o])
			brain.think(bot, targets, grid, delta)
			dir = brain.dir
			aim = brain.aim
			if brain.shot != Vector2.ZERO:
				_spawn_bullet(bot, bot.position, brain.shot)
				if Net.in_room():
					_bot_shoot.rpc(id, bot.position, brain.shot)
		bot.move(dir, aim, delta)
		if Net.in_room():
			_bot_state.rpc(id, bot.position, dir, aim, bot.hp)


# A walkable-cell grid made from the map's walls, used to find paths.
func _build_grid() -> void:
	grid = AStarGrid2D.new()
	grid.region = Rect2i(Vector2i.ZERO, Vector2i(bounds / 32.0))
	grid.cell_size = Vector2(32, 32)
	grid.offset = Vector2(16, 16)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var query := PhysicsShapeQueryParameters2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 12.0
	query.shape = circle
	query.collision_mask = 5
	var space := get_world_2d().direct_space_state
	for y in grid.region.size.y:
		for x in grid.region.size.x:
			query.transform = Transform2D(0.0, Vector2(x, y) * 32.0 + grid.offset)
			if not space.intersect_shape(query, 1).is_empty():
				grid.set_point_solid(Vector2i(x, y))


@rpc("authority", "unreliable_ordered")
func _bot_state(id: int, pos: Vector2, dir: Vector2, aim: Vector2, hp: int) -> void:
	var p = players.get(id)
	if p:
		p.position = pos
		if p.hp != hp:
			p.set_hp(hp)
		p.animate(dir, aim, get_physics_process_delta_time())


@rpc("authority", "reliable")
func _bot_shoot(id: int, from: Vector2, aim: Vector2) -> void:
	var p = players.get(id)
	if p:
		_spawn_bullet(p, from, aim)


# ---------- Score ----------

func _name_of(id: int) -> String:
	if id == ZOMBIE_ID:
		return "Zombie"
	if id < 0:
		return "Bot %d" % -id
	var text: String = Net.player_names.get(id, "")
	if id == multiplayer.get_unique_id():
		text = Prefs.player_name
	if text.is_empty() and id == multiplayer.get_unique_id():
		text = "You"
	if text.is_empty():
		text = "Host" if id == 1 else "Player %d" % (id % 1000)
	return text


# Names over the heads, and the score table (best first).
func _update_names() -> void:
	var ids := players.keys()
	ids.sort_custom(func(a, b): return scores.get(a, 0) > scores.get(b, 0))
	var lines: PackedStringArray = []
	for id in ids:
		players[id].set_title(_name_of(id))
		lines.append("%s   %d" % [_name_of(id), scores.get(id, 0)])
	var text := "\n".join(lines)
	if board.text != text:
		board.text = text

# Runs on the device of the player who died (the host also runs it for bots).
func _on_local_death(killer: int, victim: Node) -> void:
	var victim_id: int = players.find_key(victim)
	if victim_id == multiplayer.get_unique_id():
		Progress.streak(0)  # only our own death ends our streak
	if multiplayer.is_server():
		_add_kill(killer)
	else:
		_report_death.rpc_id(1, killer)


@rpc("any_peer", "reliable")
func _report_death(killer: int) -> void:
	var victim := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or killer == victim or not players.has(victim):
		return
	# Nobody can die twice within the respawn time.
	var now := Time.get_ticks_msec()
	if now - last_death.get(victim, -10000) < 1500:
		return
	last_death[victim] = now
	_add_kill(killer)


@rpc("any_peer", "reliable")
func _ask_scores() -> void:
	if multiplayer.is_server():
		_set_match.rpc_id(multiplayer.get_remote_sender_id(), team_of, rounds, round_kills)
		_set_scores.rpc_id(multiplayer.get_remote_sender_id(), scores, winner)


# Host only.
func _add_kill(killer: int) -> void:
	if winner != 0 or not players.has(killer):
		return
	var updated := scores.duplicate()  # keep the old scores to count new kills
	updated[killer] = updated.get(killer, 0) + 1
	var won: int = killer if updated[killer] >= WIN_KILLS else 0
	if Net.match_teams:
		won = 0
		var t: int = team_of.get(killer, 0)
		round_kills[t] += 1
		if round_kills[t] >= ROUND_KILLS:
			rounds[t] += 1
			round_kills = [0, 0]
			if rounds[t] >= 3:
				won = 100 + t
		if Net.in_room():
			_set_match.rpc(team_of, rounds, round_kills)
		if won == 0 and round_kills == [0, 0]:
			if Net.in_room():
				_new_round.rpc()
			else:
				_new_round()
	_set_scores.rpc(updated, won)


@rpc("authority", "reliable", "call_local")
func _set_scores(new_scores: Dictionary, won: int) -> void:
	var mine := multiplayer.get_unique_id()
	var gained: int = new_scores.get(mine, 0) - scores.get(mine, 0)
	if gained > 0:
		Progress.add("kills", gained)
		Progress.streak(gained)
		Progress.add_xp(gained * 10)
	if won != 0 and winner == 0:
		Progress.add_xp(100 if _is_mine(won) else 30)  # match finished
	if _is_mine(won) and winner == 0:
		Progress.add("wins")
		Progress.coins += 50
		if Net.in_room() and Net.player_characters.size() > 1:
			Progress.add("online_wins")
		Progress.save_file()
	scores = new_scores.duplicate()
	winner = won
	if won != 0:
		_clear_bullets()
	_show_scores()


@rpc("authority", "reliable", "call_local")
func _restart() -> void:
	# "Play again" is a new match for the missions too.
	Progress.start_match(Net.current_map, Net.in_room() and Net.player_characters.size() > 1)
	scores.clear()
	winner = 0
	_clear_bullets()
	brains.clear()
	rounds = [0, 0]
	round_kills = [0, 0]
	for id in players:
		if Net.match_teams:
			_place(id)
		players[id].position = players[id].spawn
		players[id].set_hp(100)
	_show_scores()


func _clear_bullets() -> void:
	for b in get_tree().get_nodes_in_group("bullets"):
		b.queue_free()


func _show_scores() -> void:
	var mine := multiplayer.get_unique_id()
	score_label.text = "\nFirst to %d" % WIN_KILLS
	if Net.match_teams:
		var played: int = rounds[0] + rounds[1]
		var label := "Decider" if played >= 4 else "Stage %d - Match %d" % [played / 2 + 1, played % 2 + 1]
		score_label.text = "\n%s    BLUE %d : %d RED    (kills %d : %d of %d)" % [label, rounds[0], rounds[1], round_kills[0], round_kills[1], ROUND_KILLS]
	# Friends can still join during the match, so keep the online code on screen.
	if multiplayer.multiplayer_peer is RelayPeer and multiplayer.is_server():
		score_label.text += "   -   Code: %s" % Net.room_name
	_update_names()
	var over := winner != 0
	if over and not end_menu.visible:
		Sfx.play(self, "win" if _is_mine(winner) else "lose")
	end_menu.visible = over
	for s in [stick, aim_stick]:
		s.visible = not over
		s.set_process_input(not over)
		if over:
			s.reset()
	if not over:
		return
	var won := _is_mine(winner)
	winner_label.text = "YOU WIN!" if won else "%s WINS" % (TEAM_NAMES[winner - 100] if Net.match_teams and winner >= 100 else _name_of(winner))
	winner_label.add_theme_color_override("font_color", Color(0.4, 1.0, 0.4) if won else Color(1.0, 0.35, 0.35))
	var host := multiplayer.is_server()
	again_button.visible = host
	wait_label.visible = not host


# Win / lose menu shown when a match ends.
func _build_end_menu(hud: CanvasLayer) -> void:
	end_menu.color = Color(0, 0, 0, 0.75)
	end_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	end_menu.visible = false
	end_menu.theme = UI.theme()
	hud.add_child(end_menu)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	end_menu.add_child(center)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(420, 0)
	column.add_theme_constant_override("separation", 16)
	center.add_child(column)
	winner_label = UI.make_title("")
	winner_label.add_theme_font_size_override("font_size", 64)
	column.add_child(winner_label)
	again_button = UI.make_button("Play again", func(): _restart.rpc())
	column.add_child(again_button)
	wait_label = UI.make_label("Waiting for the host...")
	column.add_child(wait_label)
	column.add_child(UI.make_button("Main menu", _on_back))


func _on_back() -> void:
	Net.leave()
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


# ---------- 2 vs 2 ----------

func _same_team(a: int, b: int) -> bool:
	return Net.match_teams and team_of.has(a) and team_of.has(b) and team_of[a] == team_of[b]


func _is_mine(won: int) -> bool:
	if Net.match_teams:
		return won >= 100 and team_of.get(multiplayer.get_unique_id(), -1) == won - 100
	return won == multiplayer.get_unique_id()


# Teams start on opposite sides and swap sides in stage 2.
func _place(id: int) -> void:
	if not players.has(id) or not team_of.has(id):
		return
	var sorted := spawns.duplicate()
	sorted.sort_custom(func(a, b): return a.x < b.x)
	var side: int = team_of[id]
	if rounds[0] + rounds[1] >= 2:
		side = 1 - side
	var mates := team_of.keys().filter(func(o): return team_of[o] == team_of[id])
	mates.sort()
	var k: int = mates.find(id) % sorted.size()
	players[id].spawn = sorted[k] if side == 0 else sorted[sorted.size() - 1 - k]
	players[id].position = players[id].spawn


@rpc("authority", "reliable")
func _set_match(teams: Dictionary, new_rounds: Array, kills: Array) -> void:
	var fresh := teams.keys().filter(func(o): return not team_of.has(o))
	team_of = teams.duplicate()
	rounds = new_rounds.duplicate()
	round_kills = kills.duplicate()
	for id in fresh:
		_place(id)


@rpc("authority", "reliable", "call_local")
func _new_round() -> void:
	_clear_bullets()
	brains.clear()
	for id in players:
		_place(id)
		players[id].set_hp(100)
