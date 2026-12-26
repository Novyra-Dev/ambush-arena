extends Control

const MAIN_MENU := "res://scenes/main_menu.tscn"
const SKIN_COUNT := 8
const SKIN_PATH := "res://assets/skins/char_%02d.png"
const COLUMNS := 4
const SELECTED_TINT := Color(1.0, 0.85, 0.3)

var _buttons: Array[Button] = []


func _ready() -> void:
	var box := UI.make_screen(self)
	box.add_child(UI.make_title("Characters"))
	box.add_child(UI.make_label("Pick your character"))

	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", UI.SEPARATION)
	grid.add_theme_constant_override("v_separation", UI.SEPARATION)
	box.add_child(grid)

	for i in SKIN_COUNT:
		var b := Button.new()
		b.icon = load(SKIN_PATH % i)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(120, 90)
		b.pressed.connect(_on_pick.bind(i))
		grid.add_child(b)
		_buttons.append(b)

	box.add_child(UI.make_back_button(_on_back_pressed))
	_refresh()


func _on_pick(index: int) -> void:
	Net.set_character(index)
	_refresh()


func _refresh() -> void:
	for i in _buttons.size():
		# A frame around the chosen one, so the character keeps its real colors.
		if i == Net.selected_character:
			var frame := StyleBoxFlat.new()
			frame.bg_color = Color(1, 1, 1, 0.08)
			frame.border_color = SELECTED_TINT
			frame.set_border_width_all(4)
			for state in ["normal", "hover", "pressed", "focus"]:
				_buttons[i].add_theme_stylebox_override(state, frame)
		else:
			for state in ["normal", "hover", "pressed", "focus"]:
				_buttons[i].remove_theme_stylebox_override(state)


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file(MAIN_MENU)
