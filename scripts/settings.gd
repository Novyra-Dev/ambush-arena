extends Control

const MAIN_MENU := "res://scenes/main_menu.tscn"


func _ready() -> void:
	var box := UI.make_screen(self)
	box.add_child(UI.make_title("Settings"))
	var name_edit := UI.make_line_edit("Your name")
	name_edit.max_length = 12
	name_edit.text = Prefs.player_name
	name_edit.text_changed.connect(func(t: String): Prefs.player_name = Prefs.clean_name(t))
	box.add_child(name_edit)
	_add_slider(box, "Music", 0.0, 1.0, Prefs.music, func(v: float):
		Prefs.music = v
		Net.apply_music())
	_add_slider(box, "Sound", 0.0, 1.0, Prefs.volume, func(v: float):
		Prefs.volume = v
		Prefs.apply_volume())
	_add_slider(box, "Aim sensitivity", 0.5, 2.0, Prefs.sensitivity, func(v: float):
		Prefs.sensitivity = v)
	box.add_child(UI.make_back_button(_on_back_pressed))


func _add_slider(box: VBoxContainer, title: String, low: float, high: float, value: float, changed: Callable) -> void:
	var label := UI.make_label("%s: %d%%" % [title, roundi(value * 100)])
	box.add_child(label)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.05
	slider.value = value
	slider.custom_minimum_size = Vector2(0, UI.BUTTON_HEIGHT)
	slider.value_changed.connect(func(v: float):
		label.text = "%s: %d%%" % [title, roundi(v * 100)]
		changed.call(v))
	box.add_child(slider)


# Saved when leaving the screen, however it is left.
func _exit_tree() -> void:
	Prefs.save_file()


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file(MAIN_MENU)
