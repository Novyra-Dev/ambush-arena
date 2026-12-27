extends Control

const MAIN_MENU := "res://scenes/main_menu.tscn"
const SKIN_PATH := "res://assets/skins/char_%02d.png"
const COLUMNS := 5

var _buttons: Array[Button] = []
var _preview: TextureRect
var _name: Label


func _ready() -> void:
	Progress.load_file()
	UI.make_background(self)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 32)
	center.add_child(row)

	var side := UI.make_panel(row, 340)
	side.add_child(UI.make_title("Characters"))
	_preview = UI.make_preview(Net.selected_character, 320)
	side.add_child(_preview)
	_name = UI.make_label("")
	side.add_child(_name)
	side.add_child(UI.make_back_button(_on_back_pressed))

	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", UI.SEPARATION)
	grid.add_theme_constant_override("v_separation", UI.SEPARATION)
	row.add_child(grid)

	for i in Net.CHARACTER_COUNT:
		var b := Button.new()
		b.icon = load(SKIN_PATH % i)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(132, 132)
		b.pressed.connect(_on_pick.bind(i))
		if not Progress.owned.has(i):
			b.disabled = true
			b.modulate = Color(0.3, 0.3, 0.3)
			b.text = "LOCKED"
		grid.add_child(b)
		_buttons.append(b)
	_refresh()


func _on_pick(index: int) -> void:
	Sfx.play(self, "click")
	Net.set_character(index)
	UI.set_preview(_preview, index)
	_refresh()


func _refresh() -> void:
	var sel := Net.selected_character
	_name.text = "%s  -  %s" % [Progress.NAMES[sel], Progress.rarity(sel)]
	for i in _buttons.size():
		var chosen := i == Net.selected_character
		var edge: Color = {"COMMON": Color(0.6, 0.65, 0.6), "RARE": Color(0.4, 0.65, 1.0), "LEGENDARY": Color(1.0, 0.6, 0.15)}[Progress.rarity(i)]
		var frame := UI.box(Color(1, 1, 1, 0.16 if chosen else 0.05), UI.AMBER if chosen else edge, 5 if chosen else 2)
		for state in ["normal", "hover", "pressed", "disabled"]:
			_buttons[i].add_theme_stylebox_override(state, frame)


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file(MAIN_MENU)
