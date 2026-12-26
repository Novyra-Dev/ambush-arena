extends Control

const ROOM_LIST_SCENE := "res://scenes/room_list.tscn"
const CHARACTERS_SCENE := "res://scenes/characters.tscn"
const SETTINGS_SCENE := "res://scenes/settings.tscn"


func _ready() -> void:
	var box := UI.make_screen(self)
	box.add_child(UI.make_title("Ambush Arena"))
	box.add_child(UI.make_button("Play", _on_play_pressed))
	box.add_child(UI.make_button("Characters", _on_characters_pressed))
	box.add_child(UI.make_button("Settings", _on_settings_pressed))
	box.add_child(UI.make_button("Quit", _on_quit_pressed))


func _on_play_pressed() -> void:
	get_tree().change_scene_to_file(ROOM_LIST_SCENE)


func _on_characters_pressed() -> void:
	get_tree().change_scene_to_file(CHARACTERS_SCENE)


func _on_settings_pressed() -> void:
	get_tree().change_scene_to_file(SETTINGS_SCENE)


func _on_quit_pressed() -> void:
	get_tree().quit()
