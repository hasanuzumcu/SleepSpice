extends Button


func _ready() -> void:
	custom_minimum_size = Vector2(28, 28)
	size = Vector2(28, 28)
	focus_mode = Control.FOCUS_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	text = ""

	var empty := StyleBoxEmpty.new()
	add_theme_stylebox_override("normal", empty)
	add_theme_stylebox_override("hover", empty)
	add_theme_stylebox_override("pressed", empty)
	add_theme_stylebox_override("disabled", empty)
	add_theme_stylebox_override("focus", empty)

	pressed.connect(_on_pressed)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	AudioManager.mute_changed.connect(_on_mute_changed)
	queue_redraw()


func _on_pressed() -> void:
	AudioManager.haptic_light()
	AudioManager.toggle_mute()
	queue_redraw()


func _on_mute_changed(_muted: bool) -> void:
	queue_redraw()


func _draw() -> void:
	# Visual 20x13 pixel badge centered in the 18px top bar while keeping full 28x28 touch target
	var bx := 4
	var by := 2
	var bw := 20
	var bh := 13

	var muted := AudioManager.is_muted
	var border_col := Color("#475263")
	if button_pressed:
		border_col = Color("#E09F3E")
	elif is_hovered():
		border_col = Color("#8A95A6")

	draw_rect(Rect2(bx, by, bw, bh), border_col)
	draw_rect(Rect2(bx + 1, by + 1, bw - 2, bh - 2), Color("#10141D"))

	# Pixel speaker body + cone (aligned to integer pixels)
	var spk_col := Color("#8A95A6") if muted else Color("#E8ECF2")
	var sx := bx + 4
	var sy := by + 3
	draw_rect(Rect2(sx, sy + 2, 2, 3), spk_col)
	draw_rect(Rect2(sx + 2, sy + 1, 2, 5), spk_col)
	draw_rect(Rect2(sx + 4, sy, 1, 7), spk_col)

	if muted:
		# Crisp 5x5 red pixel 'X' mute mark
		var mx := sx + 7
		var my := sy + 1
		var mcol := Color("#FF3B4E")
		draw_rect(Rect2(mx, my, 1, 1), mcol)
		draw_rect(Rect2(mx + 4, my, 1, 1), mcol)
		draw_rect(Rect2(mx + 1, my + 1, 1, 1), mcol)
		draw_rect(Rect2(mx + 3, my + 1, 1, 1), mcol)
		draw_rect(Rect2(mx + 2, my + 2, 1, 1), mcol)
		draw_rect(Rect2(mx + 1, my + 3, 1, 1), mcol)
		draw_rect(Rect2(mx + 3, my + 3, 1, 1), mcol)
		draw_rect(Rect2(mx, my + 4, 1, 1), mcol)
		draw_rect(Rect2(mx + 4, my + 4, 1, 1), mcol)
	else:
		# Two green pixel sound wave arcs
		var wcol := Color("#39D98A")
		var wx := sx + 7
		draw_rect(Rect2(wx, sy + 2, 1, 3), wcol)
		draw_rect(Rect2(wx + 2, sy + 1, 1, 1), wcol)
		draw_rect(Rect2(wx + 3, sy + 2, 1, 3), wcol)
		draw_rect(Rect2(wx + 2, sy + 5, 1, 1), wcol)
