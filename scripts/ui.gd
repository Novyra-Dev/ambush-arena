class_name UI
extends RefCounted

# Shared look for every menu screen. Change sizes and colors here only.

const COLUMN_WIDTH := 520
const BUTTON_HEIGHT := 52
const ROW_BUTTON_WIDTH := 120
const SEPARATION := 12
const TITLE_SIZE := 40
const SECTION_SIZE := 20
const TEXT_SIZE := 18
const BG_COLOR := Color(0.08, 0.09, 0.12)


# Builds a full-screen background with a centered column and returns the column.
static func make_screen(parent: Control) -> VBoxContainer:
	var bg := ColorRect.new()
	bg.color = BG_COLOR
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(center)

	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(COLUMN_WIDTH, 0)
	column.add_theme_constant_override("separation", SEPARATION)
	center.add_child(column)
	return column


static func make_title(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", TITLE_SIZE)
	return l


static func make_section(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", SECTION_SIZE)
	return l


static func make_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", TEXT_SIZE)
	return l


# Full-width button for a column.
static func make_button(text: String, callback: Callable) -> Button:
	var b := _base_button(text, callback)
	b.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b


# Compact button for use inside an HBox row.
static func make_row_button(text: String, callback: Callable) -> Button:
	var b := _base_button(text, callback)
	b.custom_minimum_size = Vector2(ROW_BUTTON_WIDTH, BUTTON_HEIGHT)
	return b


static func make_back_button(callback: Callable) -> Button:
	return make_button("Back", callback)


static func make_line_edit(placeholder: String) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = placeholder
	e.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.add_theme_font_size_override("font_size", TEXT_SIZE)
	return e


static func _base_button(text: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", TEXT_SIZE)
	b.pressed.connect(func(): Sfx.play(b, "click"))
	b.pressed.connect(callback)
	return b
