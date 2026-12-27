extends CharacterBody2D

const SHEET := preload("res://assets/skins/sheets/gunman_sheet.png")
# Same order as the Characters screen.
const SHEETS := [SHEET, preload("res://assets/skins/sheets/scifi_sheet.png"), preload("res://assets/skins/sheets/desert_mercenary_sheet.png"), preload("res://assets/skins/sheets/half_dragon_sheet.png"), preload("res://assets/skins/sheets/cyber_ninja_sheet.png"), preload("res://assets/skins/sheets/plague_doctor_sheet.png"), preload("res://assets/skins/sheets/eclipse_king_sheet.png"), preload("res://assets/skins/sheets/ashen_king_sheet.png"), preload("res://assets/skins/sheets/mephistopheles_sheet.png"), preload("res://assets/skins/sheets/dracula_sheet.png"), preload("res://assets/skins/sheets/lab_monster_sheet.png"), preload("res://assets/skins/sheets/desert_mechanic_sheet.png"), preload("res://assets/skins/sheets/forest_guardian_sheet.png"), preload("res://assets/skins/sheets/shadow_dancer_sheet.png"), preload("res://assets/skins/sheets/frost_huntress_sheet.png"), preload("res://assets/skins/sheets/lantern_revenant_sheet.png"), preload("res://assets/skins/sheets/sorceress_sheet.png"), preload("res://assets/skins/sheets/warlord_sheet.png")]
const ZOMBIE_SHEET := preload("res://assets/skins/sheets/zombie_sheet.png")
const Effect := preload("res://scripts/effect.gd")
const DEATH_FRAME := 13  # frames 13-17 are the death animation
const SPEED := 160.0
const WALK_FRAMES := 8
const PROTECT_TIME := 2.0  # no damage right after respawning
# Sheet rows are E, NE, N, NW, W, SW, S, SE
const ROWS := [0, 7, 6, 5, 4, 3, 2, 1]

var sprite := Sprite2D.new()
var row := 6
var speed := SPEED
var zombie := false
signal died(killer_id: int)

var frame_time := 0.0
var hp := 100
var is_local := false
var spawn := Vector2.ZERO
var flash := 0.0
var hurt := 0.0  # seconds left of the red flash after being hit
var respawn_in := 0.0
var death_time := 0.0
var protect := 0.0
var title := ""  # name shown above the head
var in_bush := false
var reveal := 0.0  # seconds a shooter stays visible after firing


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	sprite.texture = SHEET
	sprite.scale = Vector2(1.5, 1.5)
	sprite.hframes = 18
	sprite.vframes = 8
	sprite.frame_coords = Vector2i(0, row)
	sprite.show_behind_parent = true  # keeps the health bar on top
	add_child(sprite)
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 12.0
	shape.shape = circle
	add_child(shape)
	collision_layer = 2  # players do not block each other
	collision_mask = 5  # walls (1) and water (4)


func set_skin(index: int) -> void:
	sprite.texture = SHEETS[clampi(index, 0, SHEETS.size() - 1)]
	# Sheets with bigger frames are drawn at the same size on screen.
	sprite.scale = Vector2.ONE * (96.0 * sprite.vframes / sprite.texture.get_height())


func become_zombie() -> void:
	zombie = true
	speed = SPEED * 0.7  # it shambles
	sprite.texture = ZOMBIE_SHEET
	sprite.scale = Vector2.ONE * 0.75


func move(dir: Vector2, aim: Vector2, delta: float) -> void:
	velocity = dir.limit_length() * speed
	move_and_slide()
	animate(dir, aim, delta)


func damage(amount: int, attacker: int) -> void:
	if hp <= 0 or protect > 0.0:
		return
	set_hp(hp - amount)
	if hp == 0:
		respawn_in = 2.0
		died.emit(attacker)


func set_hp(value: int) -> void:
	if value < hp:
		var sound := "hit"
		if value <= 0:
			sound = "growl" if zombie else "death"
		Sfx.play(self, sound, global_position)
		hurt = 0.15
		var burst := Effect.new()
		burst.color = Color(0.45, 0.9, 0.15) if zombie else Color(0.9, 0.12, 0.1)
		burst.count = 24 if value <= 0 else 8
		burst.text = "-%d" % (hp - maxi(value, 0))
		add_child(burst)
	if hp <= 0 and value > 0:
		Sfx.play(self, "respawn", global_position)
		protect = PROTECT_TIME
	hp = maxi(value, 0)
	collision_layer = 2 if hp > 0 else 0
	queue_redraw()


func tick_respawn(delta: float, pick_spawn: Callable) -> void:
	respawn_in -= delta
	if respawn_in <= 0.0:
		position = pick_spawn.call(self)
		set_hp(100)


func set_title(text: String) -> void:
	if text != title:
		title = text
		queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_string_outline(font, Vector2(-50, -39), title, HORIZONTAL_ALIGNMENT_CENTER, 100, 11, 4, Color.BLACK)
	draw_string(font, Vector2(-50, -39), title, HORIZONTAL_ALIGNMENT_CENTER, 100, 11)
	draw_rect(Rect2(-18, -34, 36, 5), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(-18, -34, 36.0 * hp / 100.0, 5), Color(0.3, 0.9, 0.3))


func animate(dir: Vector2, aim: Vector2, delta: float) -> void:
	flash -= delta
	hurt -= delta
	var shade := 0.35 if hurt > 0.0 else 1.0
	sprite.self_modulate.g = shade
	sprite.self_modulate.b = shade
	protect = maxf(protect - delta, 0.0)
	sprite.self_modulate.a = 0.35 if int(protect * 8.0) % 2 == 1 else 1.0
	var facing := aim if aim != Vector2.ZERO else dir
	if facing.length() > 0.1:
		row = ROWS[posmod(roundi(facing.angle() / (PI / 4.0)), 8)]
	frame_time = frame_time + delta * 12.0 if dir.length() > 0.1 else 0.0
	var frame := int(frame_time) % WALK_FRAMES
	if flash > 0.0:
		frame = 8  # muzzle flash
	death_time = death_time + delta if hp <= 0 else 0.0
	if hp <= 0:
		frame = mini(DEATH_FRAME + int(death_time * 8.0), 17)
	sprite.frame_coords = Vector2i(frame, row)
