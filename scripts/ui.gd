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
const BG_TOP := Color(0.05, 0.09, 0.10)
const BG_BOTTOM := Color(0.10, 0.20, 0.14)
const PANEL := Color(0.10, 0.18, 0.15, 0.96)
const MOSS := Color(0.24, 0.40, 0.25)
const AMBER := Color(1.0, 0.76, 0.28)
const BONE := Color(0.95, 0.92, 0.84)
const INK := Color(0.07, 0.10, 0.07)

static var _theme: Theme


static func box(fill: Color, edge := Color.TRANSPARENT, width := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(width)
	s.set_corner_radius_all(10)
	s.set_content_margin_all(8)
	return s


# Colors and shapes of every button and text field.
static func theme() -> Theme:
	if _theme:
		return _theme
	_theme = Theme.new()
	var normal := box(MOSS)
	normal.border_width_bottom = 4
	normal.border_color = Color(0.11, 0.21, 0.12)
	_theme.set_stylebox("normal", "Button", normal)
	_theme.set_stylebox("hover", "Button", box(MOSS.lightened(0.12)))
	_theme.set_stylebox("pressed", "Button", box(MOSS.darkened(0.25), AMBER, 2))
	_theme.set_stylebox("focus", "Button", box(Color.TRANSPARENT, BONE, 2))
	for color in ["font_color", "font_hover_color", "font_focus_color"]:
		_theme.set_color(color, "Button", BONE)
	_theme.set_color("font_pressed_color", "Button", AMBER)
	_theme.set_color("font_color", "Label", BONE)
	_theme.set_stylebox("normal", "LineEdit", box(Color(0, 0, 0, 0.4), MOSS, 2))
	_theme.set_stylebox("focus", "LineEdit", box(Color.TRANSPARENT, AMBER, 2))
	_theme.set_stylebox("panel", "PanelContainer", box(PANEL, MOSS, 2))
	return _theme


# The main action of a screen.
static func highlight(b: Button) -> Button:
	var normal := box(AMBER)
	normal.border_width_bottom = 4
	normal.border_color = AMBER.darkened(0.4)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", box(AMBER.lightened(0.15)))
	b.add_theme_stylebox_override("pressed", box(AMBER.darkened(0.2)))
	for color in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		b.add_theme_color_override(color, INK)
	return b


static func make_background(parent: Control) -> void:
	parent.theme = theme()
	parent.modulate.a = 0.0
	parent.ready.connect(func(): parent.create_tween().tween_property(parent, "modulate:a", 1.0, 0.25), CONNECT_ONE_SHOT)
	var gradient := Gradient.new()
	gradient.set_color(0, BG_TOP)
	gradient.set_color(1, BG_BOTTOM)
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_to = Vector2(0, 1)
	var bg := TextureRect.new()
	bg.texture = texture
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(bg)
	# A row of bushes along the bottom edge.
	var bushes := Control.new()
	bushes.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bushes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bushes.draw.connect(func():
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		for i in int(bushes.size.x / 14.0):
			var shade := rng.randf_range(0.14, 0.28)
			var at := Vector2(i * 14.0 + rng.randf_range(-8, 8), bushes.size.y + rng.randf_range(-6, 8))
			bushes.draw_circle(at, rng.randf_range(14, 30), Color(shade * 0.4, shade, shade * 0.4)))
	parent.add_child(bushes)


# A framed area; returns the column inside it.
static func make_panel(parent: Control, width: float) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(width, 0)
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", SEPARATION)
	panel.add_child(column)
	return column


# The chosen character, big and walking in place.
static func make_preview(index: int, side: float) -> TextureRect:
	var view := TextureRect.new()
	view.custom_minimum_size = Vector2(side, side)
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var atlas := AtlasTexture.new()
	view.texture = atlas
	set_preview(view, index)
	var timer := Timer.new()
	timer.wait_time = 0.1
	timer.autostart = true
	timer.timeout.connect(func():
		var frame_px: float = atlas.region.size.x
		atlas.region.position.x = fmod(atlas.region.position.x + frame_px, frame_px * 8.0))
	view.add_child(timer)
	return view


static func set_preview(view: TextureRect, index: int) -> void:
	var sheets: Array = load("res://scripts/player.gd").SHEETS
	var atlas: AtlasTexture = view.texture
	atlas.atlas = sheets[clampi(index, 0, sheets.size() - 1)]
	var frame_px := atlas.atlas.get_height() / 8.0
	atlas.region = Rect2(0, frame_px * 6.0, frame_px, frame_px)  # facing the player


# Builds a full-screen background with a centered column and returns the column.
static func make_screen(parent: Control) -> VBoxContainer:
	make_background(parent)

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
	l.add_theme_color_override("font_color", AMBER)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 10)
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
	b.button_down.connect(func():
		b.pivot_offset = b.size / 2.0
		b.create_tween().tween_property(b, "scale", Vector2(0.95, 0.95), 0.06))
	b.button_up.connect(func(): b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.1))
	return b
