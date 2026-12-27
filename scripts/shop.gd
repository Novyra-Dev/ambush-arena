extends Control
# Shop screen: packs, today's offer and missions.

var _list: VBoxContainer
var _wallet: Label
var _message: Label
var _tab := 0  # 0 packs, 1 missions


func _ready() -> void:
	Progress.load_file()
	var column := UI.make_screen(self)
	column.custom_minimum_size.x = 760
	column.add_child(UI.make_title("Shop & Missions"))
	_wallet = UI.make_label("")
	column.add_child(_wallet)
	_message = UI.make_label("")
	column.add_child(_message)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(tabs)
	for i in 2:
		tabs.add_child(UI.make_row_button(["Packs", "Missions"][i], func():
			_tab = i
			_refresh()))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 360
	column.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	column.add_child(UI.make_back_button(func(): get_tree().change_scene_to_file("res://scenes/main_menu.tscn")))
	_refresh()


func _refresh() -> void:
	_wallet.text = "Coins: %d    Free packs: %d" % [Progress.coins, Progress.free_packs]
	for child in _list.get_children():
		child.queue_free()
	if _tab == 0:
		_list.add_child(UI.make_section("Offers"))
		var sale := Progress.offer()
		var sale_price := int(Progress.PACKS[sale][1] * 0.7)
		if not Progress.offer_bought:
			_row("TODAY -30%%: %s (%d coins)" % [Progress.PACKS[sale][0], sale_price], "Buy", func(): _buy(sale, sale_price, true))
		if Progress.free_packs > 0:
			_row("Free Silver Pack", "Open", _open_free)
		_list.add_child(UI.make_section("Packs  (legendary guaranteed within %d)" % (Progress.PITY - Progress.pity)))
		for i in Progress.PACKS.size():
			var price: int = Progress.PACKS[i][1]
			_row("%s (%d coins)" % [Progress.PACKS[i][0], price], "Buy", func(): _buy(i, price, false))
			var p: Array = Progress.PACKS[i]
			_list.add_child(UI.make_label("Common %d%%  Rare %d%%  Legendary %d%%" % [roundi(p[2] * 100), roundi(p[3] * 100), roundi((1.0 - p[2] - p[3]) * 100)]))
			var five := price * 45 / 10
			_row("5x %s (%d coins, -10%%)" % [p[0], five], "Buy", func(): _buy(i, five, false, 5))
	else:
		_list.add_child(UI.make_section("Missions"))
		var ordered := Progress.MISSIONS.duplicate()
		ordered.sort_custom(func(a, b): return int(Progress.value(a[2]) >= a[3]) > int(Progress.value(b[2]) >= b[3]))
		for m in ordered:
			if Progress.claimed.has(m[0]):
				continue
			var done: bool = Progress.value(m[2]) >= m[3]
			var reward: String = "+%d" % m[4] + ("" if m[5] < 0 else " + " + Progress.NAMES[m[5]])
			var now := mini(Progress.value(m[2]), m[3])
			var goal: int = m[3]
			if str(m[2]).ends_with("seconds"):
				now /= 60
				goal /= 60
			var b := _row("%s  %d/%d  (%s)" % [m[1], now, goal, reward], "Claim", func():
				Progress.claim(m)
				_refresh())
			b.disabled = not done
			var bar := ProgressBar.new()
			bar.max_value = m[3]
			bar.value = mini(Progress.value(m[2]), m[3])
			bar.show_percentage = false
			bar.custom_minimum_size.y = 8
			bar.add_theme_stylebox_override("background", UI.box(Color(0, 0, 0, 0.4)))
			bar.add_theme_stylebox_override("fill", UI.box(UI.AMBER))
			_list.add_child(bar)


func _row(text: String, action: String, callback: Callable) -> Button:
	var row := HBoxContainer.new()
	var label := UI.make_label(text)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var b := UI.make_row_button(action, callback)
	row.add_child(b)
	_list.add_child(row)
	return b


func _buy(index: int, price: int, is_offer: bool, count := 1) -> void:
	if is_offer and Progress.coins >= price:
		Progress.offer_bought = true
	_message.text = Progress.open_pack(index, price, count)
	_reveal()
	_refresh()


func _open_free() -> void:
	if Progress.free_packs <= 0:
		return
	Progress.free_packs -= 1
	_message.text = Progress.open_pack(1, 0)
	_reveal()
	_refresh()


# A popup that shows the best character you just got.
func _reveal() -> void:
	var got := Progress.last_got
	if got < 0:
		return
	var box := AcceptDialog.new()
	box.title = Progress.rarity(got)
	var column := VBoxContainer.new()
	var view := UI.make_preview(got, 280)
	column.add_child(view)
	column.add_child(UI.make_label(_message.text))
	box.add_child(column)
	add_child(box)
	box.confirmed.connect(box.queue_free)
	box.canceled.connect(box.queue_free)
	box.popup_centered()
	_message.text = ""
	view.pivot_offset = Vector2(140, 140)
	view.scale = Vector2.ZERO
	var color: Color = {"COMMON": Color.WHITE, "RARE": Color(0.6, 0.8, 1.0), "LEGENDARY": Color(1.0, 0.85, 0.4)}[Progress.rarity(got)]
	view.modulate = color
	view.create_tween().set_trans(Tween.TRANS_BACK).tween_property(view, "scale", Vector2.ONE, 0.5)
