extends Control

signal start_shift_requested()
signal workbench_requested()
signal item_purchased_fx(cost: int, anchor_pos: Vector2)

const SleepTokenIconScript: GDScript = preload("res://scripts/sleep_token_icon.gd")

const DRAWER_RECT := Rect2i(6, 214, 258, 260)
const DRAWER_ROW_START_Y := 35
const DRAWER_ROW_STRIDE := 46
const DRAWER_ROW_HEIGHT := 44

const COL_HUD_BG := Color("#090C18")
const COL_HUD_BORDER := Color("#214552")
const COL_ASPHALT_0 := Color("#0C0E1C")
const COL_ASPHALT_1 := Color("#121528")
const COL_ASPHALT_2 := Color("#181D34")
const COL_ASPHALT_3 := Color("#222845")
const COL_TEAL_0 := Color("#0F242A")
const COL_TEAL_1 := Color("#17313B")
const COL_TEAL_2 := Color("#214552")
const COL_TEAL_3 := Color("#2F5F6E")
const COL_CYAN := Color("#78E8FF")
const COL_CYAN_MID := Color("#3698C4")
const COL_CYAN_DARK := Color("#1A4F6E")
const COL_PINK := Color("#FF7AD9")
const COL_PINK_MID := Color("#A8388B")
const COL_PINK_DARK := Color("#4D1A47")
const COL_AMBER := Color("#FFB347")
const COL_AMBER_BRIGHT := Color("#FFE099")
const COL_AMBER_MID := Color("#B86F24")
const COL_AMBER_DARK := Color("#6E4318")
const COL_AMBER_HAZE := Color("#3D2816")
const COL_LAVENDER := Color("#C9A0FF")
const COL_TURQ := Color("#4CE0D2")
const COL_PALE_PINK := Color("#FF9CEE")
const COL_CRIMSON := Color("#8F1D2C")
const COL_METAL_DARK := Color("#181C24")
const COL_METAL_MID := Color("#2A313D")
const COL_METAL_LIGHT := Color("#475263")
const COL_WHITE := Color("#E8ECF2")
const COL_GREEN := Color("#39D98A")
const COL_RED := Color("#FF3B4E")

const RAIN_STREAK_COUNT := 34

var night_label: Label = null
var hud_token_icon: Control = null
var credits_label: Label = null
var hud_trust_icon: Control = null
var trust_label: Label = null
var tier_label: Label = null
var debug_boost_button: Button = null

var bottom_bar: Control = null
var expand_button: Button = null
var workbench_button: Button = null
var start_shift_button: Button = null

var drawer_panel: DrawerPanelView = null
var drawer_title_label: Label = null
var drawer_feedback_label: Label = null
var drawer_close_x_btn: Button = null
var drawer_close_bottom_btn: Button = null

var _row_name_labels: Array[Label] = []
var _row_desc_labels: Array[Label] = []
var _row_buttons: Array[Button] = []
var _row_btn_icons: Array[Control] = []
var _row_btn_prices: Array[Label] = []
var _row_states: Array[int] = [0, 0, 0, 0] # 0=buyable, 1=owned/max, 2=trust_locked, 3=no_tokens

var _locked_trust_style: StyleBoxFlat = null
var _locked_tokens_style: StyleBoxFlat = null
var _start_btn_normal: StyleBoxFlat = null
var _start_btn_hover: StyleBoxFlat = null
var _start_btn_pressed: StyleBoxFlat = null
var _expand_btn_normal: StyleBoxFlat = null
var _expand_btn_hover: StyleBoxFlat = null

var _displayed_credits: int = 0
var _credit_tween: Tween = null
var _hud_pulse_timer: float = 0.0
var _drawer_open: bool = false
var _trust_color: Color = Color("#E09F3E")

var _rain_streaks: Array[Vector2i] = []
var _rain_accum: float = 0.0
var _anim_accum: float = 0.0
var _anim_step: int = 0
var _neon_time: float = 0.0
var _neon_redraw_accum: float = 0.0
var _upgrade_flash_timer: float = 0.0
var _upgrade_sparkles: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


class StreetTrustIcon extends Control:
	var icon_color: Color = Color("#E09F3E")

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		size = Vector2(9, 10)

	func set_icon_color(col: Color) -> void:
		icon_color = col
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(2, 1, 5, 8), Color("#0B1020"))
		draw_rect(Rect2(1, 2, 7, 6), Color("#0B1020"))
		draw_rect(Rect2(0, 4, 9, 2), Color("#0B1020"))
		draw_rect(Rect2(2, 2, 5, 1), icon_color)
		draw_rect(Rect2(1, 3, 2, 1), icon_color)
		draw_rect(Rect2(6, 3, 2, 1), icon_color)
		draw_rect(Rect2(1, 4, 1, 2), icon_color)
		draw_rect(Rect2(7, 4, 1, 2), icon_color)
		draw_rect(Rect2(1, 6, 2, 1), icon_color)
		draw_rect(Rect2(6, 6, 2, 1), icon_color)
		draw_rect(Rect2(2, 7, 5, 1), icon_color)
		draw_rect(Rect2(3, 4, 3, 2), Color("#E8ECF2"))
		draw_rect(Rect2(4, 4, 1, 2), Color("#0B1020"))


class DrawerPanelView extends Control:
	var row_states: Array[int] = [0, 0, 0, 0]

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func set_row_states(states: Array[int]) -> void:
		row_states = states.duplicate()
		queue_redraw()

	func _draw() -> void:
		var w: int = int(size.x)
		var h: int = int(size.y)
		draw_rect(Rect2(2, 2, w, h), Color("#050810"))
		draw_rect(Rect2(0, 0, w, h), Color("#78E8FF"))
		draw_rect(Rect2(1, 1, w - 2, h - 2), Color("#181C24"))
		draw_rect(Rect2(2, 2, w - 4, h - 4), Color("#214552"))
		draw_rect(Rect2(3, 3, w - 6, h - 6), Color("#0F1422"))
		draw_rect(Rect2(3, 3, w - 6, 2), Color("#FF7AD9"))
		draw_rect(Rect2(7, 32, w - 14, 1), Color("#2A313D"))

		for i in range(4):
			var ry: int = DRAWER_ROW_START_Y + i * DRAWER_ROW_STRIDE
			var st: int = row_states[i] if i < row_states.size() else 0
			var border_col: Color = Color("#2F5F6E")
			var bg_col: Color = Color("#131A29")
			var accent_col: Color = Color("#78E8FF") if i == 0 else Color("#FF7AD9")
			if st == 1:
				border_col = Color("#39D98A")
				bg_col = Color("#10201A")
				accent_col = Color("#39D98A")
			elif st == 2:
				border_col = Color("#6E283B")
				bg_col = Color("#16111B")
				accent_col = Color("#FF3B4E")
			elif st == 3:
				border_col = Color("#475263")
				bg_col = Color("#121622")
				accent_col = Color("#FFB347")

			draw_rect(Rect2(6, ry, w - 12, DRAWER_ROW_HEIGHT), border_col)
			draw_rect(Rect2(7, ry + 1, w - 14, DRAWER_ROW_HEIGHT - 2), bg_col)
			draw_rect(Rect2(7, ry + 1, 3, DRAWER_ROW_HEIGHT - 2), accent_col)
			draw_rect(Rect2(12, ry + 15, 164, 1), Color("#232C3D"))

			if st == 2:
				var lx: int = 172
				var ly: int = ry + 4
				var lcol: Color = Color("#FF6B7A")
				draw_rect(Rect2(lx + 1, ly, 4, 1), lcol)
				draw_rect(Rect2(lx + 1, ly + 1, 1, 2), lcol)
				draw_rect(Rect2(lx + 4, ly + 1, 1, 2), lcol)
				draw_rect(Rect2(lx, ly + 3, 6, 5), lcol)
				draw_rect(Rect2(lx + 2, ly + 5, 2, 2), Color("#16111B"))


func _ready() -> void:
	_rng.randomize()
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_init_styles()
	_init_rain()
	_build_ui()
	GameState.credits_changed.connect(_on_credits_changed)
	GameState.trust_changed.connect(_on_trust_changed)
	GameState.shop_tier_changed.connect(_on_shop_tier_changed)
	GameState.street_upgrades_changed.connect(_on_street_upgrades_changed)


func _init_styles() -> void:
	_locked_trust_style = _make_pixel_box(Color("#201018"), Color("#8F1D2C"))
	_locked_tokens_style = _make_pixel_box(Color("#1A1822"), Color("#6E5434"))
	_start_btn_normal = _make_pixel_box(Color("#122B22"), Color("#39D98A"))
	_start_btn_hover = _make_pixel_box(Color("#1A3D30"), Color("#78E8FF"))
	_start_btn_pressed = _make_pixel_box(Color("#0B1A15"), Color("#F4C95D"))
	_expand_btn_normal = _make_pixel_box(Color("#162338"), Color("#78E8FF"))
	_expand_btn_hover = _make_pixel_box(Color("#20334F"), Color("#FF7AD9"))


func _make_pixel_box(bg: Color, border: Color) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(0)
	box.anti_aliasing = false
	box.content_margin_left = 2.0
	box.content_margin_right = 2.0
	box.content_margin_top = 1.0
	box.content_margin_bottom = 1.0
	return box


func _init_rain() -> void:
	_rain_streaks.clear()
	for i in range(RAIN_STREAK_COUNT):
		var rx: int = (i * 37 + 11) % 270
		var ry: int = 34 + ((i * 53 + 19) % 440)
		_rain_streaks.append(Vector2i(rx, ry))


func _build_ui() -> void:
	# Top HUD labels (y: 0..33; x: 242..270 reserved for MuteToggleButton)
	night_label = Label.new()
	night_label.position = Vector2(6, 3)
	night_label.size = Vector2(64, 12)
	night_label.clip_text = true
	night_label.add_theme_color_override("font_color", Color("#F4C95D"))
	add_child(night_label)

	hud_token_icon = SleepTokenIconScript.new()
	hud_token_icon.position = Vector2(76, 4)
	hud_token_icon.call("setup_icon", true)
	add_child(hud_token_icon)

	credits_label = Label.new()
	credits_label.position = Vector2(89, 3)
	credits_label.size = Vector2(64, 12)
	credits_label.clip_text = true
	credits_label.add_theme_color_override("font_color", COL_CYAN)
	add_child(credits_label)

	hud_trust_icon = StreetTrustIcon.new()
	hud_trust_icon.position = Vector2(162, 4)
	add_child(hud_trust_icon)

	trust_label = Label.new()
	trust_label.position = Vector2(174, 3)
	trust_label.size = Vector2(62, 12)
	trust_label.clip_text = true
	add_child(trust_label)

	tier_label = Label.new()
	tier_label.position = Vector2(6, 18)
	tier_label.size = Vector2(232, 12)
	tier_label.clip_text = true
	tier_label.add_theme_color_override("font_color", COL_CYAN)
	add_child(tier_label)

	if OS.is_debug_build():
		debug_boost_button = Button.new()
		debug_boost_button.position = Vector2(142, 36)
		debug_boost_button.size = Vector2(122, 28)
		debug_boost_button.custom_minimum_size = Vector2(122, 28)
		debug_boost_button.focus_mode = Control.FOCUS_NONE
		debug_boost_button.clip_text = true
		debug_boost_button.text = tr("STREET_DBG_BOOST_BTN")
		debug_boost_button.add_theme_stylebox_override("normal", _make_pixel_box(Color("#191326"), COL_LAVENDER))
		debug_boost_button.add_theme_stylebox_override("hover", _make_pixel_box(Color("#241B38"), COL_WHITE))
		debug_boost_button.add_theme_stylebox_override("pressed", _make_pixel_box(Color("#110D1B"), COL_CYAN))
		debug_boost_button.add_theme_color_override("font_color", COL_LAVENDER)
		debug_boost_button.add_theme_color_override("font_hover_color", COL_WHITE)
		debug_boost_button.add_theme_color_override("font_pressed_color", COL_CYAN)
		debug_boost_button.pressed.connect(_on_debug_boost_pressed)
		add_child(debug_boost_button)

	# Bottom control bar (visible when drawer is closed)
	bottom_bar = Control.new()
	bottom_bar.position = Vector2(0, 428)
	bottom_bar.size = Vector2(270, 52)
	bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bottom_bar)

	expand_button = Button.new()
	expand_button.position = Vector2(6, 7)
	expand_button.size = Vector2(94, 37)
	expand_button.custom_minimum_size = Vector2(94, 37)
	expand_button.focus_mode = Control.FOCUS_NONE
	expand_button.clip_text = true
	expand_button.add_theme_stylebox_override("normal", _expand_btn_normal)
	expand_button.add_theme_stylebox_override("hover", _expand_btn_hover)
	expand_button.add_theme_color_override("font_color", COL_CYAN)
	expand_button.pressed.connect(_on_expand_pressed)
	bottom_bar.add_child(expand_button)

	workbench_button = Button.new()
	workbench_button.position = Vector2(103, 7)
	workbench_button.size = Vector2(64, 37)
	workbench_button.custom_minimum_size = Vector2(64, 37)
	workbench_button.focus_mode = Control.FOCUS_NONE
	workbench_button.clip_text = true
	workbench_button.pressed.connect(_on_workbench_pressed)
	bottom_bar.add_child(workbench_button)

	start_shift_button = Button.new()
	start_shift_button.position = Vector2(170, 7)
	start_shift_button.size = Vector2(94, 37)
	start_shift_button.custom_minimum_size = Vector2(94, 37)
	start_shift_button.focus_mode = Control.FOCUS_NONE
	start_shift_button.clip_text = true
	start_shift_button.add_theme_stylebox_override("normal", _start_btn_normal)
	start_shift_button.add_theme_stylebox_override("hover", _start_btn_hover)
	start_shift_button.add_theme_stylebox_override("pressed", _start_btn_pressed)
	start_shift_button.add_theme_color_override("font_color", COL_GREEN)
	start_shift_button.pressed.connect(_on_start_shift_pressed)
	bottom_bar.add_child(start_shift_button)

	# Lower-half upgrade drawer (y: 214..474 — leaves top building completely visible)
	drawer_panel = DrawerPanelView.new()
	drawer_panel.position = Vector2(DRAWER_RECT.position.x, DRAWER_RECT.position.y)
	drawer_panel.size = Vector2(DRAWER_RECT.size.x, DRAWER_RECT.size.y)
	drawer_panel.visible = false
	add_child(drawer_panel)

	drawer_title_label = Label.new()
	drawer_title_label.position = Vector2(8, 5)
	drawer_title_label.size = Vector2(210, 12)
	drawer_title_label.clip_text = true
	drawer_title_label.add_theme_color_override("font_color", COL_AMBER_BRIGHT)
	drawer_panel.add_child(drawer_title_label)

	drawer_feedback_label = Label.new()
	drawer_feedback_label.position = Vector2(8, 18)
	drawer_feedback_label.size = Vector2(210, 12)
	drawer_feedback_label.clip_text = true
	drawer_feedback_label.add_theme_color_override("font_color", Color("#9BA6B8"))
	drawer_panel.add_child(drawer_feedback_label)

	drawer_close_x_btn = Button.new()
	drawer_close_x_btn.position = Vector2(224, 4)
	drawer_close_x_btn.size = Vector2(28, 28)
	drawer_close_x_btn.custom_minimum_size = Vector2(28, 28)
	drawer_close_x_btn.focus_mode = Control.FOCUS_NONE
	drawer_close_x_btn.text = tr("PATCH_BTN_CLOSE")
	drawer_close_x_btn.pressed.connect(_close_drawer)
	drawer_panel.add_child(drawer_close_x_btn)

	for i in range(4):
		var ry: int = DRAWER_ROW_START_Y + i * DRAWER_ROW_STRIDE

		var n_lbl: Label = Label.new()
		n_lbl.position = Vector2(12, ry + 3)
		n_lbl.size = Vector2(160, 12)
		n_lbl.clip_text = true
		n_lbl.add_theme_color_override("font_color", COL_WHITE)
		drawer_panel.add_child(n_lbl)
		_row_name_labels.append(n_lbl)

		var d_lbl: Label = Label.new()
		d_lbl.position = Vector2(12, ry + 17)
		d_lbl.size = Vector2(168, 24)
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d_lbl.clip_text = true
		d_lbl.add_theme_constant_override("line_spacing", 0)
		d_lbl.add_theme_color_override("font_color", Color("#9BA6B8"))
		drawer_panel.add_child(d_lbl)
		_row_desc_labels.append(d_lbl)

		var btn: Button = Button.new()
		btn.position = Vector2(183, ry + 6)
		btn.size = Vector2(67, 32)
		btn.custom_minimum_size = Vector2(67, 32)
		btn.focus_mode = Control.FOCUS_NONE
		btn.clip_text = true
		btn.pressed.connect(_on_drawer_row_pressed.bind(i, btn))
		drawer_panel.add_child(btn)
		_row_buttons.append(btn)

		var b_icon: Control = SleepTokenIconScript.new()
		b_icon.position = Vector2(7, 11)
		b_icon.call("setup_icon", true)
		btn.add_child(b_icon)
		_row_btn_icons.append(b_icon)

		var b_price: Label = Label.new()
		b_price.position = Vector2(19, 10)
		b_price.size = Vector2(43, 12)
		b_price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b_price.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b_price.clip_text = true
		b_price.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b_price.add_theme_color_override("font_color", COL_CYAN)
		btn.add_child(b_price)
		_row_btn_prices.append(b_price)

	drawer_close_bottom_btn = Button.new()
	drawer_close_bottom_btn.position = Vector2(8, 222)
	drawer_close_bottom_btn.size = Vector2(242, 32)
	drawer_close_bottom_btn.custom_minimum_size = Vector2(242, 32)
	drawer_close_bottom_btn.focus_mode = Control.FOCUS_NONE
	drawer_close_bottom_btn.pressed.connect(_close_drawer)
	drawer_panel.add_child(drawer_close_bottom_btn)


func open_street_hub(open_drawer: bool = false) -> void:
	_kill_credit_tween()
	_displayed_credits = GameState.credits
	_drawer_open = open_drawer
	_sync_drawer_visibility()
	_set_default_drawer_feedback()
	refresh_hub()
	visible = true
	queue_redraw()


func refresh_hub() -> void:
	if night_label != null:
		night_label.text = GameState.tr_fmt("STREET_HUD_NIGHT", {"night": str(GameState.current_night)})

	var tier_info: Dictionary = GameState.get_shop_tier_info()
	var tier_name: String = tr(String(tier_info.get("name_key", "SHOP_TIER_1_NAME")))
	var cases_cnt: int = GameState.get_cases_per_night()
	if tier_label != null:
		tier_label.text = GameState.tr_fmt("STREET_HUD_TIER_LINE", {
			"tier": str(GameState.shop_tier),
			"name": tier_name,
			"cases": str(cases_cnt)
		})

	_refresh_credits_label()
	_refresh_trust_label()

	if expand_button != null:
		expand_button.text = tr("STREET_BTN_EXPAND")
	if workbench_button != null:
		workbench_button.text = tr("STREET_BTN_WORKBENCH")
	if start_shift_button != null:
		start_shift_button.text = tr("STREET_BTN_START_SHIFT")
	if debug_boost_button != null:
		debug_boost_button.text = tr("STREET_DBG_BOOST_BTN")

	if drawer_title_label != null:
		drawer_title_label.text = tr("STREET_DRAWER_TITLE")
	if drawer_close_bottom_btn != null:
		drawer_close_bottom_btn.text = tr("STREET_DRAWER_CLOSE_BTN")

	_refresh_drawer_rows()
	queue_redraw()


func _refresh_credits_label() -> void:
	if credits_label != null:
		credits_label.text = GameState.tr_fmt("HUD_TOKENS_SHORT", {"cr": str(_displayed_credits)})


func _refresh_trust_label() -> void:
	if trust_label == null:
		return
	var trust_tier: Dictionary = GameState.get_trust_tier_info()
	_trust_color = Color(String(trust_tier.get("color", "#E09F3E")))
	trust_label.text = GameState.tr_fmt("HUD_TRUST_PCT", {"trust": str(GameState.trust)})
	trust_label.add_theme_color_override("font_color", _trust_color)
	if hud_trust_icon != null:
		hud_trust_icon.call("set_icon_color", _trust_color)


func _refresh_drawer_rows() -> void:
	if _row_buttons.size() < 4:
		return

	# Row 0: Physical Shop Tier Upgrade
	var next_tier: Dictionary = GameState.get_next_shop_tier_info()
	if next_tier.is_empty():
		_row_states[0] = 1
		_row_name_labels[0].text = tr("SHOP_TIER_MAX_CARD")
		_row_name_labels[0].add_theme_color_override("font_color", COL_GREEN)
		_row_desc_labels[0].text = tr("SHOP_TIER_MAX_DESC")
		_apply_row_button_state(0, true, false, false, 0, 0, tr("STREET_BTN_MAX_TIER"))
	else:
		var t_price: int = int(next_tier.get("price", 0))
		var t_req: int = int(next_tier.get("req_trust", 0))
		var t_unlocked: bool = GameState.meets_trust_requirement(t_req)
		var t_afford: bool = GameState.can_afford(t_price)
		_row_states[0] = 2 if not t_unlocked else (0 if t_afford else 3)
		_row_name_labels[0].text = tr(String(next_tier.get("card_key", "SHOP_TIER_2_CARD")))
		_row_name_labels[0].add_theme_color_override("font_color", COL_WHITE if t_unlocked else Color("#8A95A6"))
		_row_desc_labels[0].text = tr(String(next_tier.get("desc_key", "SHOP_TIER_2_DESC")))
		_apply_row_button_state(0, false, not t_unlocked, not t_afford, t_price, t_req, "")

	# Rows 1..3: Street & Visual Upgrades
	for idx in range(GameState.STREET_UPGRADES.size()):
		var row_i: int = idx + 1
		if row_i >= _row_buttons.size():
			break
		var upg: Dictionary = GameState.STREET_UPGRADES[idx] as Dictionary
		var uid: String = String(upg.get("id", ""))
		var price: int = int(upg.get("price", 0))
		var req_trust: int = int(upg.get("req_trust", 0))
		var owned: bool = GameState.has_street_upgrade(uid)
		var unlocked: bool = GameState.meets_trust_requirement(req_trust)
		var afford: bool = GameState.can_afford(price)

		if owned:
			_row_states[row_i] = 1
			_row_name_labels[row_i].add_theme_color_override("font_color", COL_GREEN)
		elif not unlocked:
			_row_states[row_i] = 2
			_row_name_labels[row_i].add_theme_color_override("font_color", Color("#8A95A6"))
		else:
			_row_states[row_i] = 0 if afford else 3
			_row_name_labels[row_i].add_theme_color_override("font_color", COL_WHITE)

		_row_name_labels[row_i].text = tr(String(upg.get("name_key", "")))
		_row_desc_labels[row_i].text = tr(String(upg.get("desc_key", "")))
		_apply_row_button_state(row_i, owned, (not owned) and (not unlocked), not afford, price, req_trust, tr("SHOP_BTN_OWNED"))

	if drawer_panel != null:
		drawer_panel.set_row_states(_row_states)


func _apply_row_button_state(
	row_i: int,
	is_owned_or_max: bool,
	is_trust_locked: bool,
	is_insufficient: bool,
	price: int,
	req_trust: int,
	owned_text: String
) -> void:
	var btn: Button = _row_buttons[row_i]
	var icon: Control = _row_btn_icons[row_i]
	var price_lbl: Label = _row_btn_prices[row_i]

	btn.remove_theme_stylebox_override("disabled")
	btn.remove_theme_color_override("font_disabled_color")

	if is_owned_or_max:
		icon.visible = false
		price_lbl.visible = false
		btn.text = owned_text
		btn.disabled = true
	elif is_trust_locked:
		icon.visible = false
		price_lbl.visible = false
		btn.text = GameState.tr_fmt("SHOP_BTN_TRUST_LOCKED", {"req": str(req_trust)})
		btn.add_theme_stylebox_override("disabled", _locked_trust_style)
		btn.add_theme_color_override("font_disabled_color", Color("#FF6B7A"))
		btn.disabled = true
	elif is_insufficient:
		icon.visible = false
		price_lbl.visible = false
		btn.text = GameState.tr_fmt("STREET_BTN_NO_TOKENS", {"price": str(price)})
		btn.add_theme_stylebox_override("disabled", _locked_tokens_style)
		btn.add_theme_color_override("font_disabled_color", Color("#C9A573"))
		btn.disabled = true
	else:
		btn.text = ""
		btn.disabled = false
		icon.visible = true
		price_lbl.visible = true
		price_lbl.text = GameState.tr_fmt("SHOP_PRICE_BTN", {"price": str(price)})
		price_lbl.add_theme_color_override("font_color", COL_CYAN)


func _set_default_drawer_feedback() -> void:
	if drawer_feedback_label == null:
		return
	drawer_feedback_label.text = GameState.tr_fmt("STREET_DRAWER_SUB_DEFAULT", {
		"pct": str(GameState.get_shop_tier_bonus_pct()),
		"cases": str(GameState.get_cases_per_night())
	})
	drawer_feedback_label.add_theme_color_override("font_color", Color("#9BA6B8"))


func _sync_drawer_visibility() -> void:
	if drawer_panel != null:
		drawer_panel.visible = _drawer_open
	if bottom_bar != null:
		bottom_bar.visible = not _drawer_open


func _on_expand_pressed() -> void:
	AudioManager.play_btn_click()
	AudioManager.haptic_light()
	_drawer_open = true
	_sync_drawer_visibility()
	_set_default_drawer_feedback()
	refresh_hub()


func _close_drawer() -> void:
	AudioManager.play_btn_click()
	AudioManager.haptic_light()
	_drawer_open = false
	_sync_drawer_visibility()


func _on_workbench_pressed() -> void:
	AudioManager.play_btn_click()
	AudioManager.haptic_light()
	workbench_requested.emit()


func _on_start_shift_pressed() -> void:
	AudioManager.play_btn_click()
	AudioManager.haptic_light()
	visible = false
	start_shift_requested.emit()


func _on_debug_boost_pressed() -> void:
	if not OS.is_debug_build():
		return
	var prev_cr: int = GameState.credits
	GameState.debug_grant_street_test_boost(250, 20)
	_displayed_credits = prev_cr
	AudioManager.play_token_chime(1.06)
	AudioManager.haptic_light()
	SaveManager.save_game()
	if drawer_feedback_label != null:
		drawer_feedback_label.text = tr("STREET_FEEDBACK_DBG_BOOST")
		drawer_feedback_label.add_theme_color_override("font_color", COL_LAVENDER)
	refresh_hub()
	_animate_credits_to(GameState.credits)


func _on_drawer_row_pressed(row_i: int, btn_ref: Button) -> void:
	var prev_cr: int = GameState.credits
	if row_i == 0:
		var next_tier: Dictionary = GameState.get_next_shop_tier_info()
		if next_tier.is_empty():
			return
		var price: int = int(next_tier.get("price", 0))
		var tier_name: String = tr(String(next_tier.get("name_key", "SHOP_TIER_2_NAME")))
		if GameState.purchase_next_shop_tier():
			_displayed_credits = prev_cr
			_handle_purchase_success(price, btn_ref, GameState.tr_fmt("STREET_FEEDBACK_TIER_UP", {"item": tier_name}))
		return

	var upg_idx: int = row_i - 1
	if upg_idx < 0 or upg_idx >= GameState.STREET_UPGRADES.size():
		return
	var upg: Dictionary = GameState.STREET_UPGRADES[upg_idx] as Dictionary
	var uid: String = String(upg.get("id", ""))
	var u_price: int = int(upg.get("price", 0))
	var u_name: String = tr(String(upg.get("name_key", "")))
	if GameState.purchase_street_upgrade(uid):
		_displayed_credits = prev_cr
		_handle_purchase_success(u_price, btn_ref, GameState.tr_fmt("SHOP_FEEDBACK_BOUGHT", {"item": u_name}))


func _handle_purchase_success(cost: int, btn_ref: Button, feedback_msg: String) -> void:
	AudioManager.play_btn_click()
	AudioManager.play_result_tone(true)
	AudioManager.haptic_light()
	SaveManager.save_game()
	if drawer_feedback_label != null:
		drawer_feedback_label.text = feedback_msg
		drawer_feedback_label.add_theme_color_override("font_color", COL_GREEN)
	var fx_pos: Vector2 = drawer_panel.position + btn_ref.position + Vector2(18, 12)
	item_purchased_fx.emit(cost, fx_pos)
	_trigger_building_upgrade_flash()
	refresh_hub()
	_animate_credits_to(GameState.credits)


func _trigger_building_upgrade_flash() -> void:
	_upgrade_flash_timer = 0.85
	_upgrade_sparkles.clear()
	for i in range(16):
		var sx: float = float(72 + (i * 19) % 126)
		var sy: float = float(96 + (i * 23) % 78)
		var col: Color = COL_CYAN if (i % 3 == 0) else (COL_PINK if (i % 3 == 1) else COL_AMBER_BRIGHT)
		_upgrade_sparkles.append({
			"pos": Vector2(sx, sy),
			"vel_y": _rng.randf_range(-28.0, -14.0),
			"elapsed": 0.0,
			"dur": 0.72,
			"col": col,
			"size": 2 if (i % 2 == 0) else 1
		})
	queue_redraw()


func _animate_credits_to(target_cr: int) -> void:
	_kill_credit_tween()
	var start_cr: int = _displayed_credits
	if hud_token_icon != null:
		hud_token_icon.call("trigger_pulse", 0.30)
	_hud_pulse_timer = 0.30
	if credits_label != null:
		credits_label.add_theme_color_override("font_color", COL_PINK)
	_credit_tween = create_tween()
	_credit_tween.tween_method(func(val: float) -> void:
		_displayed_credits = roundi(val)
		_refresh_credits_label()
	, float(start_cr), float(target_cr), 0.28)
	_credit_tween.tween_callback(func() -> void:
		_displayed_credits = target_cr
		_refresh_credits_label()
		if credits_label != null:
			credits_label.add_theme_color_override("font_color", COL_CYAN)
	)


func _kill_credit_tween() -> void:
	if _credit_tween != null and _credit_tween.is_valid():
		_credit_tween.kill()
	_credit_tween = null


func _on_credits_changed(_new_credits: int) -> void:
	if _credit_tween == null or not _credit_tween.is_valid():
		_displayed_credits = GameState.credits
		_refresh_credits_label()


func _on_trust_changed(_new_trust: int, _delta: int) -> void:
	_refresh_trust_label()
	if visible:
		_refresh_drawer_rows()


func _on_shop_tier_changed(_new_tier: int) -> void:
	if visible:
		refresh_hub()


func _on_street_upgrades_changed() -> void:
	if visible:
		refresh_hub()


func _process(delta: float) -> void:
	if not visible:
		return

	var dirty: bool = false
	if _hud_pulse_timer > 0.0:
		_hud_pulse_timer = maxf(0.0, _hud_pulse_timer - delta)
		if _hud_pulse_timer <= 0.0 and credits_label != null:
			credits_label.add_theme_color_override("font_color", COL_CYAN)

	if _upgrade_flash_timer > 0.0:
		_upgrade_flash_timer = maxf(0.0, _upgrade_flash_timer - delta)
		dirty = true

	if not _upgrade_sparkles.is_empty():
		var next_sp: Array[Dictionary] = []
		for sp in _upgrade_sparkles:
			var el: float = float(sp["elapsed"]) + delta
			var dur: float = float(sp["dur"])
			if el < dur:
				sp["elapsed"] = el
				var p: Vector2 = sp["pos"] as Vector2
				p.y += float(sp["vel_y"]) * delta
				sp["pos"] = p
				next_sp.append(sp)
		_upgrade_sparkles = next_sp
		dirty = true

	_rain_accum += delta
	if _rain_accum >= 0.06:
		_rain_accum = fmod(_rain_accum, 0.06)
		for i in range(_rain_streaks.size()):
			var pt: Vector2i = _rain_streaks[i]
			pt.x = posmod(pt.x - 1, 270)
			pt.y += 4
			if pt.y >= 476:
				pt.y = 34 + ((i * 19) % 24)
			_rain_streaks[i] = pt
		dirty = true

	_anim_accum += delta
	if _anim_accum >= 0.28:
		_anim_accum = fmod(_anim_accum, 0.28)
		_anim_step = (_anim_step + 1) % 8
		dirty = true

	_neon_time += delta
	_neon_redraw_accum += delta
	if _neon_redraw_accum >= 0.08:
		_neon_redraw_accum = fmod(_neon_redraw_accum, 0.08)
		dirty = true

	if dirty:
		queue_redraw()


func _get_street_neon_pulse() -> float:
	var wave: float = 0.85 + 0.15 * sin(_neon_time * 3.1)
	var flicker_slot: int = int(floor(_neon_time * 11.0)) % 53
	if flicker_slot == 0 or flicker_slot == 2:
		return wave * 0.64
	return wave


func _draw() -> void:
	# Base night street background (deep violet/indigo asphalt)
	draw_rect(Rect2(0, 0, 270, 480), COL_ASPHALT_0)
	_draw_wet_asphalt_and_puddles()
	_draw_surrounding_apartments()
	_draw_sidewalks_and_streetlamps()
	_draw_sleepsplice_building()
	_draw_rain_streaks()
	_draw_upgrade_sparkles()
	_draw_top_hud_bar()


func _draw_wet_asphalt_and_puddles() -> void:
	# Main roadway y: 204..400
	draw_rect(Rect2(42, 204, 186, 196), COL_ASPHALT_1)
	# Subtle indigo road grain bands
	for ry in range(210, 396, 16):
		draw_rect(Rect2(46, ry, 178, 2), COL_ASPHALT_2)

	# Crosswalk stripes on upper-left & right
	for cx in range(52, 84, 7):
		draw_rect(Rect2(cx, 209, 4, 11), COL_ASPHALT_3)
	for cx in range(188, 220, 7):
		draw_rect(Rect2(cx, 209, 4, 11), COL_ASPHALT_3)

	# Dashed night lane centerline
	for ly in range(228, 392, 18):
		draw_rect(Rect2(134, ly, 2, 10), COL_TEAL_2)

	# Neon-lit wet puddles on asphalt (intensity scales with shop_tier & street_upgrades)
	var tier: int = GameState.shop_tier
	var has_neon: bool = GameState.has_street_upgrade("neon_sign")
	var has_awning: bool = GameState.has_street_upgrade("warm_awning")
	var ripple_frame: int = _anim_step % 3

	# Puddle 1: Cyan puddle left-center (y: 234..252)
	_draw_neon_puddle(76, 236, 36 + tier * 6, 12, COL_CYAN_DARK, COL_CYAN_MID if (tier >= 2 or has_neon) else COL_CYAN_DARK, COL_CYAN if has_neon else COL_CYAN_MID, ripple_frame)
	# Puddle 2: Pink puddle right-center (y: 256..274)
	_draw_neon_puddle(148, 256, 34 + tier * 6, 13, COL_PINK_DARK, COL_PINK_MID if (tier >= 2 or has_neon) else COL_PINK_DARK, COL_PINK if has_neon else COL_PINK_MID, (ripple_frame + 1) % 3)
	# Puddle 3: Warm amber / cyan reflection puddle mid-street (y: 302..320)
	var p3_hi: Color = COL_AMBER if has_awning else COL_CYAN_MID
	var p3_mid: Color = COL_AMBER_MID if has_awning else COL_CYAN_DARK
	_draw_neon_puddle(104, 304, 48 + tier * 4, 12, COL_ASPHALT_3, p3_mid, p3_hi, (ripple_frame + 2) % 3)
	# Puddle 4: Lower cyan/pink twin puddle (y: 350..374)
	_draw_neon_puddle(68, 352, 40, 11, COL_CYAN_DARK, COL_CYAN_MID, COL_CYAN if tier >= 3 else COL_CYAN_MID, ripple_frame)
	_draw_neon_puddle(154, 356, 38, 11, COL_PINK_DARK, COL_PINK_MID, COL_PINK if (tier >= 3 or has_neon) else COL_PINK_MID, (ripple_frame + 1) % 3)


func _draw_neon_puddle(x: int, y: int, w: int, h: int, edge_col: Color, mid_col: Color, core_col: Color, ripple_step: int) -> void:
	var npulse: float = 0.82 + 0.18 * sin(_neon_time * 2.6 + float(x) * 0.07)
	# Outer wet asphalt neon reflection sheen (pixel-stepped halo)
	draw_rect(Rect2(x - 2, y + 1, w + 4, h - 2), Color(core_col.r, core_col.g, core_col.b, 0.13 * npulse))
	draw_rect(Rect2(x + 2, y - 1, w - 4, h + 2), Color(core_col.r, core_col.g, core_col.b, 0.10 * npulse))
	draw_rect(Rect2(x + 3, y, w - 6, h), edge_col)
	draw_rect(Rect2(x, y + 2, w, h - 4), edge_col)
	draw_rect(Rect2(x + 5, y + 2, w - 10, h - 4), mid_col)
	draw_rect(Rect2(x + 9, y + 4, maxi(4, w - 18), maxi(2, h - 8)), core_col)
	# Bright specular shimmer bar inside wet reflection
	var shimmer_w: int = maxi(3, int((w - 22) / 2))
	draw_rect(Rect2(x + 11 + ripple_step, y + 4, shimmer_w, 1), Color(COL_WHITE.r, COL_WHITE.g, COL_WHITE.b, 0.45 * npulse))
	# Crisp 1px raindrop ripple ring
	var rx: int = x + int(w / 2) - 4 + ripple_step
	var ry: int = y + int(h / 2) - 1
	var rw: int = 4 + ripple_step * 3
	draw_rect(Rect2(rx, ry, rw, 1), COL_WHITE)


func _draw_surrounding_apartments() -> void:
	# North-left block (x: 0..72, y: 34..98) & North-right block (x: 198..270, y: 34..98)
	_draw_apartment_block(0, 34, 72, 66, 48, 0)
	_draw_apartment_block(198, 34, 72, 66, 48, 4)

	# Left flank sleeping apartments (x: 0..42, y: 100..394)
	_draw_apartment_block(0, 100, 42, 146, 114, 8)
	_draw_apartment_block(0, 248, 42, 146, 114, 12)

	# Right flank sleeping apartments (x: 228..270, y: 100..394)
	_draw_apartment_block(228, 100, 42, 146, 114, 16)
	_draw_apartment_block(228, 248, 42, 146, 114, 20)

	# Lower corner blocks framing street exit (y: 394..432)
	_draw_apartment_block(0, 394, 88, 38, 24, 24)
	_draw_apartment_block(182, 394, 88, 38, 24, 28)

	# Flickering multi-colored dream windows (amber, lavender, turquoise, pale pink)
	var dream_windows: Array[Array] = [
		[10, 84, 7, 8, COL_AMBER], [26, 84, 7, 8, COL_LAVENDER], [48, 84, 7, 8, COL_TURQ],
		[206, 84, 7, 8, COL_PALE_PINK], [224, 84, 7, 8, COL_AMBER], [244, 84, 7, 8, COL_TURQ],
		[10, 218, 7, 8, COL_LAVENDER], [24, 218, 7, 8, COL_AMBER],
		[10, 366, 7, 8, COL_TURQ], [24, 366, 7, 8, COL_PALE_PINK],
		[236, 218, 7, 8, COL_AMBER], [250, 218, 7, 8, COL_LAVENDER],
		[236, 366, 7, 8, COL_PALE_PINK], [250, 366, 7, 8, COL_TURQ],
		[16, 419, 8, 7, COL_AMBER], [44, 419, 8, 7, COL_LAVENDER],
		[206, 419, 8, 7, COL_TURQ], [234, 419, 8, 7, COL_PALE_PINK]
	]
	for idx in range(dream_windows.size()):
		var winfo: Array = dream_windows[idx] as Array
		var wx: int = int(winfo[0])
		var wy: int = int(winfo[1])
		var ww: int = int(winfo[2])
		var wh: int = int(winfo[3])
		var wcol: Color = winfo[4] as Color
		var phase: int = (_anim_step + idx * 3) % 8
		var brightness: float = 0.50 if phase == 0 else (0.95 if phase == 4 else 0.75)
		draw_rect(Rect2(wx - 1, wy - 1, ww + 2, wh + 2), COL_ASPHALT_0)
		draw_rect(Rect2(wx, wy, ww, wh), Color(wcol.r * brightness, wcol.g * brightness, wcol.b * brightness, 1.0))
		draw_rect(Rect2(wx + int(ww / 2), wy, 1, wh), Color("#15192B"))
		if phase == 4:
			# Subtle 1px rising dream mote above active sleeping window
			draw_rect(Rect2(wx + 2, wy - 3, 1, 1), wcol)


func _draw_apartment_block(x: int, y: int, w: int, h: int, roof_h: int, seed_offset: int) -> void:
	draw_rect(Rect2(x, y, w, h), COL_ASPHALT_0)
	# Roof slab (dark emerald/teal rooftop)
	draw_rect(Rect2(x + 1, y + 1, w - 2, roof_h - 2), COL_TEAL_0)
	draw_rect(Rect2(x + 3, y + 3, w - 6, roof_h - 6), COL_TEAL_1)
	draw_rect(Rect2(x + 1, y + 1, w - 2, 1), COL_TEAL_3)
	draw_rect(Rect2(x + 1, y + roof_h - 2, w - 2, 1), COL_TEAL_2)

	# Rooftop AC / vent unit
	var vx: int = x + 8 + ((seed_offset * 5) % maxi(6, w - 20))
	var vy: int = y + 8
	if vx + 10 < x + w - 4 and vy + 8 < y + roof_h - 4:
		draw_rect(Rect2(vx, vy, 10, 7), COL_METAL_DARK)
		draw_rect(Rect2(vx + 1, vy + 1, 8, 5), COL_TEAL_2)
		draw_rect(Rect2(vx + 2, vy + 2, 2, 3), COL_TEAL_0)
		draw_rect(Rect2(vx + 6, vy + 2, 2, 3), COL_TEAL_0)

	# Front facade wall below roof
	var fac_y: int = y + roof_h
	var fac_h: int = h - roof_h
	if fac_h > 2:
		draw_rect(Rect2(x + 1, fac_y, w - 2, fac_h - 1), COL_ASPHALT_2)
		draw_rect(Rect2(x + 1, fac_y, w - 2, 2), COL_TEAL_2)


func _draw_sidewalks_and_streetlamps() -> void:
	# Main shop sidewalk (x: 42..228, y: 176..204) & side alley sidewalks
	draw_rect(Rect2(42, 176, 186, 28), COL_TEAL_1)
	draw_rect(Rect2(42, 202, 186, 2), COL_TEAL_3)
	draw_rect(Rect2(42, 204, 186, 2), COL_ASPHALT_0)

	# Sidewalk paving tiles
	for tx in range(44, 226, 14):
		draw_rect(Rect2(tx, 178, 1, 24), COL_TEAL_0)
	draw_rect(Rect2(42, 190, 186, 1), COL_TEAL_0)

	# Flanking narrow sidewalks
	draw_rect(Rect2(42, 204, 10, 190), COL_TEAL_1)
	draw_rect(Rect2(52, 204, 1, 190), COL_TEAL_3)
	draw_rect(Rect2(218, 204, 10, 190), COL_TEAL_1)
	draw_rect(Rect2(217, 204, 1, 190), COL_TEAL_3)

	# 4 Warm orange-amber streetlamps with stepped pixel halos (zero smooth gradients)
	var lamps: Array[Vector2i] = [
		Vector2i(50, 186),
		Vector2i(220, 186),
		Vector2i(48, 366),
		Vector2i(222, 366)
	]
	for lamp_pt in lamps:
		_draw_streetlamp(lamp_pt.x, lamp_pt.y)


func _draw_streetlamp(cx: int, cy: int) -> void:
	var lamp_pulse: float = 0.88 + 0.12 * sin(_neon_time * 2.2 + float(cx + cy) * 0.03)
	# Multi-layered stepped pixel octagonal halo on wet pavement/sidewalk (zero smooth gradients)
	draw_rect(Rect2(cx - 16, cy - 10, 32, 20), Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.11 * lamp_pulse))
	draw_rect(Rect2(cx - 12, cy - 13, 24, 26), Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.11 * lamp_pulse))
	draw_rect(Rect2(cx - 12, cy - 8, 24, 16), Color(COL_AMBER_HAZE.r, COL_AMBER_HAZE.g, COL_AMBER_HAZE.b, 0.50 * lamp_pulse))
	draw_rect(Rect2(cx - 9, cy - 11, 18, 22), Color(COL_AMBER_HAZE.r, COL_AMBER_HAZE.g, COL_AMBER_HAZE.b, 0.50 * lamp_pulse))
	draw_rect(Rect2(cx - 7, cy - 6, 14, 12), Color(COL_AMBER_DARK.r, COL_AMBER_DARK.g, COL_AMBER_DARK.b, 0.62 * lamp_pulse))
	draw_rect(Rect2(cx - 4, cy - 4, 8, 8), Color(COL_AMBER_MID.r, COL_AMBER_MID.g, COL_AMBER_MID.b, 0.78 * lamp_pulse))

	# Lamp pole & warm amber bulb head with multi-layer pixel halo + bright core
	draw_rect(Rect2(cx - 1, cy - 14, 2, 16), COL_METAL_DARK)
	draw_rect(Rect2(cx, cy - 13, 1, 14), COL_METAL_LIGHT)
	draw_rect(Rect2(cx - 6, cy - 20, 12, 10), Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.18 * lamp_pulse))
	draw_rect(Rect2(cx - 4, cy - 18, 8, 6), Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.34 * lamp_pulse))
	draw_rect(Rect2(cx - 3, cy - 17, 6, 4), COL_AMBER_MID)
	draw_rect(Rect2(cx - 2, cy - 16, 4, 3), COL_AMBER)
	draw_rect(Rect2(cx - 1, cy - 15, 2, 2), COL_AMBER_BRIGHT)
	draw_rect(Rect2(cx - 1, cy - 15, 1, 1), Color("#FFF7DC"))


func _draw_sleepsplice_building() -> void:
	var tier: int = GameState.shop_tier
	var has_neon: bool = GameState.has_street_upgrade("neon_sign")
	var has_awning: bool = GameState.has_street_upgrade("warm_awning")
	var has_rem_ant: bool = GameState.has_street_upgrade("roof_rem_antenna")

	# Dimensions scale cleanly across Kademe 1 -> 2 -> 3
	var bx: int = 98 if tier == 1 else (80 if tier == 2 else 60)
	var bw: int = 74 if tier == 1 else (110 if tier == 2 else 150)
	var roof_y: int = 100 if tier == 1 else (88 if tier == 2 else 76)
	var roof_h: int = 34 if tier == 1 else (42 if tier == 2 else 50)
	var fac_y: int = roof_y + roof_h
	var fac_h: int = 180 - fac_y
	var cx: int = 135

	# Building ground drop shadow
	draw_rect(Rect2(bx + 2, 179, bw, 4), COL_ASPHALT_0)

	# Outer silhouette & roof
	draw_rect(Rect2(bx - 1, roof_y - 1, bw + 2, (180 - roof_y) + 2), COL_ASPHALT_0)
	draw_rect(Rect2(bx, roof_y, bw, roof_h), COL_TEAL_0)
	draw_rect(Rect2(bx + 2, roof_y + 2, bw - 4, roof_h - 4), COL_TEAL_1 if tier == 1 else COL_TEAL_2)
	draw_rect(Rect2(bx + 1, roof_y, bw - 2, 2), COL_TEAL_3)

	# Tier-specific roof details
	if tier >= 2:
		# Workshop skylight with faint cyan/amber interior bounce
		draw_rect(Rect2(bx + 14, roof_y + 10, 22, 12), COL_METAL_DARK)
		draw_rect(Rect2(bx + 15, roof_y + 11, 20, 10), COL_CYAN_DARK if has_neon else COL_AMBER_DARK)
		draw_rect(Rect2(bx + 24, roof_y + 11, 2, 10), COL_METAL_LIGHT)
	if tier >= 3:
		# Double-bay clinic upper roof terrace & secondary relay mast
		draw_rect(Rect2(bx + 26, roof_y + 4, bw - 52, 16), COL_TEAL_3)
		draw_rect(Rect2(bx + 28, roof_y + 6, bw - 56, 12), COL_TEAL_1)
		draw_rect(Rect2(bx + bw - 26, roof_y + 10, 14, 10), COL_METAL_DARK)
		draw_rect(Rect2(bx + bw - 25, roof_y + 11, 12, 8), COL_PINK_DARK if has_neon else COL_TEAL_3)
		draw_rect(Rect2(bx + 12, roof_y - 10, 2, 12), COL_METAL_LIGHT)
		draw_rect(Rect2(bx + 12, roof_y - 11, 2, 2), COL_CYAN if (_anim_step % 2 == 0) else COL_PINK)

	# Facade body
	draw_rect(Rect2(bx, fac_y, bw, fac_h), Color("#1A2033"))
	draw_rect(Rect2(bx, fac_y, bw, 3), COL_TEAL_3)

	# Tier 1: sunken basement steps on left
	if tier == 1:
		draw_rect(Rect2(bx + 6, fac_y + 14, 14, fac_h - 14), COL_ASPHALT_0)
		for sy in range(fac_y + 17, 179, 5):
			draw_rect(Rect2(bx + 7, sy, 12, 2), COL_METAL_MID)

	# Main storefront windows & entrance door
	var win_col: Color = COL_AMBER if has_awning else (COL_CYAN_MID if has_neon else Color("#E09F3E"))
	var win_hi: Color = COL_AMBER_BRIGHT if has_awning else (COL_CYAN if has_neon else COL_AMBER)

	if tier == 1:
		# Single dim shop window + narrow door
		draw_rect(Rect2(bx + 26, fac_y + 13, 24, 20), COL_METAL_DARK)
		draw_rect(Rect2(bx + 28, fac_y + 15, 20, 16), win_col)
		draw_rect(Rect2(bx + 29, fac_y + 16, 6, 4), win_hi)
		draw_rect(Rect2(bx + 54, fac_y + 14, 12, fac_h - 14), COL_METAL_DARK)
		draw_rect(Rect2(bx + 55, fac_y + 15, 10, fac_h - 16), COL_METAL_MID)
		draw_rect(Rect2(bx + 57, fac_y + 18, 6, 8), COL_AMBER_DARK)
	elif tier == 2:
		# Side-facade window + wider repair window + brass entrance canopy
		draw_rect(Rect2(bx + 8, fac_y + 16, 16, 18), COL_METAL_DARK)
		draw_rect(Rect2(bx + 10, fac_y + 18, 12, 14), win_col)
		draw_rect(Rect2(bx + 32, fac_y + 14, 38, 22), COL_METAL_DARK)
		draw_rect(Rect2(bx + 34, fac_y + 16, 34, 18), win_col)
		draw_rect(Rect2(bx + 36, fac_y + 18, 10, 5), win_hi)
		# Entrance canopy & door on right
		draw_rect(Rect2(bx + 76, fac_y + 14, 22, fac_h - 14), COL_METAL_DARK)
		draw_rect(Rect2(bx + 78, fac_y + 17, 18, fac_h - 18), COL_METAL_MID)
		draw_rect(Rect2(bx + 81, fac_y + 20, 12, 12), win_hi)
		draw_rect(Rect2(bx + 74, fac_y + 11, 26, 4), COL_TEAL_3)
	else:
		# Tier 3: Double-bay clinic with panoramic windows & grand central entrance
		draw_rect(Rect2(bx + 8, fac_y + 14, 42, 24), COL_METAL_DARK)
		draw_rect(Rect2(bx + 10, fac_y + 16, 38, 20), win_col)
		draw_rect(Rect2(bx + 12, fac_y + 18, 12, 6), win_hi)
		draw_rect(Rect2(bx + bw - 50, fac_y + 14, 42, 24), COL_METAL_DARK)
		draw_rect(Rect2(bx + bw - 48, fac_y + 16, 38, 20), win_col)
		draw_rect(Rect2(bx + bw - 46, fac_y + 18, 12, 6), win_hi)
		# Grand center doorway
		draw_rect(Rect2(cx - 14, fac_y + 14, 28, fac_h - 14), COL_METAL_DARK)
		draw_rect(Rect2(cx - 12, fac_y + 17, 24, fac_h - 18), COL_METAL_MID)
		draw_rect(Rect2(cx - 9, fac_y + 20, 8, 14), COL_CYAN if has_neon else win_hi)
		draw_rect(Rect2(cx + 1, fac_y + 20, 8, 14), COL_PINK if has_neon else win_hi)
		# Bright sidewalk bollard lights (Tier 3)
		for lx in range(bx + 4, bx + bw - 2, 18):
			draw_rect(Rect2(lx - 2, 181, 6, 4), Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, 0.35))
			draw_rect(Rect2(lx, 182, 2, 2), COL_CYAN if ((lx / 18) % 2 == 0) else COL_AMBER_BRIGHT)

	# Upgrade 1: Warm Storefront & Striped Awning
	if has_awning:
		var aw_x: int = bx + 4
		var aw_w: int = bw - 8
		var aw_y: int = fac_y + 5
		draw_rect(Rect2(aw_x - 1, aw_y - 1, aw_w + 2, 9), COL_ASPHALT_0)
		for sx in range(aw_x, aw_x + aw_w, 6):
			var sw: int = mini(6, aw_x + aw_w - sx)
			var stripe: Color = COL_CRIMSON if (((sx - aw_x) / 6) % 2 == 0) else COL_AMBER
			draw_rect(Rect2(sx, aw_y, sw, 6), stripe)
			draw_rect(Rect2(sx, aw_y + 6, sw, 2), COL_AMBER_BRIGHT if stripe == COL_AMBER else Color("#5E111B"))
		# Warm golden spill on sidewalk directly in front of storefront
		draw_rect(Rect2(bx + 6, 181, bw - 12, 9), Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.24))

	# Upgrade 2: Glowing Cyan/Pink Neon Signboard (multi-layer halo + bright inner core + flicker)
	if has_neon:
		var sw: int = 44 if tier == 1 else 54
		var sx: int = cx - int(sw / 2)
		var sy: int = roof_y + roof_h - 9
		var npulse: float = _get_street_neon_pulse()
		var bright_tick: bool = (npulse > 0.78)
		var pulse_a: Color = COL_CYAN if bright_tick else COL_CYAN_MID
		var pulse_b: Color = COL_PINK if bright_tick else COL_PINK_MID

		# Multi-layer outer neon halo around signboard
		draw_rect(Rect2(sx - 5, sy - 4, int(sw / 2) + 5, 20), Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, 0.14 * npulse))
		draw_rect(Rect2(cx, sy - 4, int(sw / 2) + 5, 20), Color(COL_PINK.r, COL_PINK.g, COL_PINK.b, 0.14 * npulse))
		draw_rect(Rect2(sx - 3, sy - 2, int(sw / 2) + 3, 16), Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, 0.24 * npulse))
		draw_rect(Rect2(cx, sy - 2, int(sw / 2) + 3, 16), Color(COL_PINK.r, COL_PINK.g, COL_PINK.b, 0.24 * npulse))

		draw_rect(Rect2(sx - 1, sy - 1, sw + 2, 14), COL_ASPHALT_0)
		draw_rect(Rect2(sx, sy, sw, 12), COL_METAL_DARK)
		draw_rect(Rect2(sx + 1, sy + 1, int(sw / 2), 1), pulse_a)
		draw_rect(Rect2(sx + 1 + int(sw / 2), sy + 1, sw - 2 - int(sw / 2), 1), pulse_b)
		draw_rect(Rect2(sx + 1, sy + 10, sw - 2, 1), pulse_b)
		draw_rect(Rect2(sx + 1, sy + 1, 1, 10), pulse_a)
		draw_rect(Rect2(sx + sw - 2, sy + 1, 1, 10), pulse_b)
		if bright_tick:
			draw_rect(Rect2(sx + 4, sy + 1, 8, 1), COL_WHITE)
			draw_rect(Rect2(sx + sw - 12, sy + 10, 8, 1), COL_WHITE)
		# Neon crescent + twin tape reels inside signboard with bright inner cores
		draw_rect(Rect2(cx - 12, sy + 4, 4, 1), COL_CYAN)
		draw_rect(Rect2(cx - 13, sy + 5, 2, 3), COL_CYAN)
		draw_rect(Rect2(cx - 12, sy + 8, 4, 1), COL_CYAN)
		if bright_tick:
			draw_rect(Rect2(cx - 13, sy + 6, 1, 1), COL_WHITE)
		draw_rect(Rect2(cx - 4, sy + 4, 14, 5), COL_ASPHALT_0)
		draw_rect(Rect2(cx - 2, sy + 5, 3, 3), COL_PINK)
		draw_rect(Rect2(cx + 5, sy + 5, 3, 3), COL_CYAN)
		if bright_tick:
			draw_rect(Rect2(cx - 1, sy + 6, 1, 1), COL_WHITE)
			draw_rect(Rect2(cx + 6, sy + 6, 1, 1), COL_WHITE)
		# Layered neon sidewalk glow reflection
		draw_rect(Rect2(sx - 8, 180, int(sw / 2) + 8, 11), Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, 0.13 * npulse))
		draw_rect(Rect2(cx, 180, int(sw / 2) + 8, 11), Color(COL_PINK.r, COL_PINK.g, COL_PINK.b, 0.13 * npulse))
		draw_rect(Rect2(sx - 4, 181, int(sw / 2) + 4, 6), Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, 0.26 * npulse))
		draw_rect(Rect2(cx, 181, int(sw / 2) + 4, 6), Color(COL_PINK.r, COL_PINK.g, COL_PINK.b, 0.26 * npulse))

	# Upgrade 3: Rotating / Pulsing Rooftop REM Antenna
	if has_rem_ant:
		var ax: int = cx
		var ay: int = roof_y - 12
		draw_rect(Rect2(ax - 5, roof_y + 4, 10, 6), COL_METAL_DARK)
		draw_rect(Rect2(ax - 4, roof_y + 5, 8, 4), COL_METAL_MID)
		draw_rect(Rect2(ax - 1, ay + 4, 2, 12), COL_METAL_LIGHT)
		var rot_frame: int = _anim_step % 4
		var dish_w: int = 12 if (rot_frame % 2 == 0) else 6
		var dish_x: int = ax - int(dish_w / 2) + (-2 if rot_frame == 1 else (2 if rot_frame == 3 else 0))
		draw_rect(Rect2(dish_x, ay + 2, dish_w, 3), COL_LAVENDER)
		draw_rect(Rect2(ax - 1, ay, 2, 2), COL_CYAN if (rot_frame < 2) else COL_PINK)
		# Stepped expanding REM pulse arc above antenna
		if rot_frame == 0 or rot_frame == 2:
			draw_rect(Rect2(ax - 8, ay - 4, 16, 1), Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, 0.65))
		else:
			draw_rect(Rect2(ax - 12, ay - 7, 24, 1), Color(COL_LAVENDER.r, COL_LAVENDER.g, COL_LAVENDER.b, 0.55))

	# Purchase celebration flash border on building
	if _upgrade_flash_timer > 0.0 and int(floor(_upgrade_flash_timer * 14.0)) % 2 == 0:
		var flash_col: Color = COL_CYAN if (_anim_step % 2 == 0) else COL_PINK
		draw_rect(Rect2(bx - 2, roof_y - 2, bw + 4, 2), flash_col)
		draw_rect(Rect2(bx - 2, 180, bw + 4, 2), flash_col)
		draw_rect(Rect2(bx - 2, roof_y - 2, 2, 184 - roof_y), flash_col)
		draw_rect(Rect2(bx + bw, roof_y - 2, 2, 184 - roof_y), flash_col)


func _draw_rain_streaks() -> void:
	var rain_col: Color = Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, 0.28)
	for pt in _rain_streaks:
		draw_rect(Rect2(pt.x, pt.y, 1, 2), rain_col)
		draw_rect(Rect2(pt.x - 1, pt.y + 2, 1, 2), rain_col)


func _draw_upgrade_sparkles() -> void:
	for sp in _upgrade_sparkles:
		var pos: Vector2 = sp["pos"] as Vector2
		var sz: int = int(sp["size"])
		var col: Color = sp["col"] as Color
		draw_rect(Rect2(roundi(pos.x), roundi(pos.y), sz, sz), col)


func _draw_top_hud_bar() -> void:
	draw_rect(Rect2(0, 0, 270, 33), COL_HUD_BG)
	draw_rect(Rect2(0, 33, 270, 1), COL_HUD_BORDER)
	draw_rect(Rect2(0, 16, 240, 1), Color("#151C2C"))
