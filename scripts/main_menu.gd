extends Control

const ROOM_LIST_SCENE := "res://scenes/room_list.tscn"
const CHARACTERS_SCENE := "res://scenes/characters.tscn"
const SETTINGS_SCENE := "res://scenes/settings.tscn"


func _ready() -> void:
	Progress.load_file()
	if not Progress.owned.has(Net.selected_character):
		Net.set_character(0)
	UI.make_background(self)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 96)
	center.add_child(row)

	var menu := VBoxContainer.new()
	menu.custom_minimum_size = Vector2(440, 0)
	menu.alignment = BoxContainer.ALIGNMENT_CENTER
	menu.add_theme_constant_override("separation", 18)
	row.add_child(menu)
	var title := UI.make_title("Ambush Arena")
	title.add_theme_font_size_override("font_size", 56)
	menu.add_child(title)
	var wallet := UI.make_label("Coins %d   |   Free packs %d   |   Characters %d/%d" % [Progress.coins, Progress.free_packs, Progress.owned.size(), Net.CHARACTER_COUNT])
	wallet.add_theme_color_override("font_color", UI.AMBER)
	menu.add_child(wallet)
	menu.add_child(UI.make_label("Level %d   -   %d / %d XP" % [Progress.level, Progress.xp, Progress.xp_needed()]))
	var bar := ProgressBar.new()
	bar.max_value = Progress.xp_needed()
	bar.value = Progress.xp
	bar.show_percentage = false
	bar.custom_minimum_size.y = 10
	bar.add_theme_stylebox_override("background", UI.box(Color(0, 0, 0, 0.4)))
	bar.add_theme_stylebox_override("fill", UI.box(UI.AMBER))
	menu.add_child(bar)
	if Progress.login_reward_day() > 0:
		_show_login.call_deferred()
	var play := UI.highlight(UI.make_button("Play", _on_play_pressed))
	play.custom_minimum_size.y = 84
	play.add_theme_font_size_override("font_size", 32)
	menu.add_child(play)
	menu.add_child(UI.make_button("Characters", _on_characters_pressed))
	var ready_count := 0
	for m in Progress.MISSIONS:
		if not Progress.claimed.has(m[0]) and Progress.value(m[2]) >= m[3]:
			ready_count += 1
	var shop_text := "Shop & Missions"
	if ready_count > 0:
		shop_text += "  (%d ready!)" % ready_count
	menu.add_child(UI.make_button(shop_text, func(): get_tree().change_scene_to_file("res://scenes/shop.tscn")))
	menu.add_child(UI.make_button("Settings", _on_settings_pressed))
	menu.add_child(UI.make_button("Quit", _on_quit_pressed))

	# Tapping the character also opens the Characters screen.
	var hero := UI.make_preview(Net.selected_character, 340)
	hero.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_on_characters_pressed())
	row.add_child(hero)


func _on_play_pressed() -> void:
	get_tree().change_scene_to_file(ROOM_LIST_SCENE)


func _on_characters_pressed() -> void:
	get_tree().change_scene_to_file(CHARACTERS_SCENE)


func _on_settings_pressed() -> void:
	get_tree().change_scene_to_file(SETTINGS_SCENE)


func _on_quit_pressed() -> void:
	get_tree().quit()


func _show_login() -> void:
	var today := Progress.login_reward_day()
	var box := AcceptDialog.new()
	box.title = "Daily reward"
	box.ok_button_text = "Claim"
	var lines: Array[String] = []
	for i in 7:
		var line := "Day %d:  %d coins%s" % [i + 1, Progress.LOGIN_REWARDS[i], " + free pack" if i == 6 else ""]
		if i + 1 == today:
			line = ">  " + line + "  <"
		lines.append(line)
	box.dialog_text = "\n".join(lines)
	add_child(box)
	# Closing the window also takes the reward, then the menu reloads with the new totals.
	var take := func():
		Progress.claim_login()
		get_tree().reload_current_scene()
	box.confirmed.connect(take)
	box.canceled.connect(take)
	box.popup_centered(Vector2i(420, 360))
