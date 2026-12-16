extends Control

signal patch_selected(patch_id: String)
signal selector_closed()

var title_label: Label
var close_button: Button
var _patch_buttons: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_ui()
	GameState.patch_inventory_changed.connect(refresh_stock)
	refresh_stock()


func _build_ui() -> void:
	title_label = Label.new()
	title_label.position = Vector2(8, 8)
	title_label.size = Vector2(218, 12)
	title_label.text = tr("PATCH_BAR_TITLE")
	title_label.add_theme_color_override("font_color", Color("#E09F3E"))
	add_child(title_label)

	close_button = Button.new()
	close_button.position = Vector2(231, 2)
	close_button.size = Vector2(28, 28)
	close_button.custom_minimum_size = Vector2(28, 28)
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.text = tr("PATCH_BTN_CLOSE")
	close_button.pressed.connect(func() -> void:
		AudioManager.play_btn_click()
		AudioManager.haptic_light()
		visible = false
		selector_closed.emit()
	)
	add_child(close_button)

	var btn_x := [4, 90, 176]
	for i in range(GameState.PATCH_DEFS.size()):
		var def: Dictionary = GameState.PATCH_DEFS[i]
		var pid := String(def["id"])
		var btn := Button.new()
		btn.position = Vector2(btn_x[i], 31)
		btn.size = Vector2(82, 32)
		btn.custom_minimum_size = Vector2(82, 32)
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(func() -> void:
			if GameState.get_patch_stock(pid) > 0:
				AudioManager.play_btn_click()
				visible = false
				patch_selected.emit(pid)
		)
		add_child(btn)
		_patch_buttons[pid] = btn


func refresh_stock() -> void:
	for def in GameState.PATCH_DEFS:
		var pid := String(def["id"])
		if not _patch_buttons.has(pid):
			continue
		var btn: Button = _patch_buttons[pid]
		var stock := GameState.get_patch_stock(pid)
		var name_str := tr(String(def["name_key"]))
		btn.text = GameState.tr_fmt("PATCH_STOCK_FMT", {
			"name": name_str,
			"count": str(stock)
		})
		btn.disabled = (stock <= 0)
	queue_redraw()


func _draw() -> void:
	var w := int(size.x)
	var h := int(size.y)

	# Crisp noir popup bar housing (262x66)
	draw_rect(Rect2(2, 2, w, h), Color("#070A12"))
	draw_rect(Rect2(0, 0, w, h), Color("#E09F3E"))
	draw_rect(Rect2(1, 1, w - 2, h - 2), Color("#181C24"))
	draw_rect(Rect2(2, 2, w - 4, h - 4), Color("#10141D"))
	draw_rect(Rect2(4, 29, w - 8, 1), Color("#2A313D"))

	# Small 4px colored symbol indicator dots above each button
	var accents := [Color("#39D98A"), Color("#F4C95D"), Color("#D4A5FF")]
	var centers := [45, 131, 217]
	for i in range(mini(centers.size(), GameState.PATCH_DEFS.size())):
		var pid := String(GameState.PATCH_DEFS[i]["id"])
		var has_stock := GameState.get_patch_stock(pid) > 0
		var col: Color = accents[i] if has_stock else Color("#475263")
		draw_rect(Rect2(centers[i] - 6, 28, 12, 2), col)
