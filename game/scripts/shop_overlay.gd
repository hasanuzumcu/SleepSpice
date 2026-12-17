extends Control

signal next_night_requested()
signal item_purchased_fx(cost: int, anchor_pos: Vector2)

const SleepTokenIconScript: GDScript = preload("res://scripts/sleep_token_icon.gd")

const CARD_RECT := Rect2i(6, 18, 258, 456)
const CONS_START_Y := 63
const CONS_STRIDE := 30
const CONS_HEIGHT := 28
const UPG_START_Y := 198
const UPG_STRIDE := 43
const UPG_HEIGHT := 41

var title_label: Label
var header_token_icon: Control
var credits_label: Label
var subtitle_label: Label
var sec_consumables_label: Label
var sec_upgrades_label: Label
var feedback_label: Label
var next_night_button: Button

var _cons_name_labels: Array[Label] = []
var _cons_desc_labels: Array[Label] = []
var _cons_buttons: Array[Button] = []
var _cons_btn_icons: Array[Control] = []
var _cons_btn_prices: Array[Label] = []

var _upg_name_labels: Array[Label] = []
var _upg_desc_labels: Array[Label] = []
var _upg_buttons: Array[Button] = []
var _upg_btn_icons: Array[Control] = []
var _upg_btn_prices: Array[Label] = []
var _upg_owned_flags: Array[bool] = []
var _upg_locked_flags: Array[bool] = []

var _locked_btn_style: StyleBoxFlat = null
var _displayed_credits: int = 0
var _credit_tween: Tween = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_locked_btn_style = _make_locked_button_style()
	_build_ui()


func _make_locked_button_style() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#201018")
	box.border_color = Color("#8F1D2C")
	box.set_border_width_all(1)
	box.set_corner_radius_all(0)
	box.anti_aliasing = false
	box.content_margin_left = 2.0
	box.content_margin_right = 2.0
	box.content_margin_top = 1.0
	box.content_margin_bottom = 1.0
	return box


func _build_ui() -> void:
	title_label = Label.new()
	title_label.position = Vector2(14, 24)
	title_label.size = Vector2(114, 12)
	title_label.clip_text = true
	title_label.text = tr("SHOP_TITLE")
	title_label.add_theme_color_override("font_color", Color("#F4C95D"))
	add_child(title_label)

	header_token_icon = SleepTokenIconScript.new()
	header_token_icon.position = Vector2(132, 25)
	header_token_icon.call("setup_icon", true)
	add_child(header_token_icon)

	credits_label = Label.new()
	credits_label.position = Vector2(144, 24)
	credits_label.size = Vector2(110, 12)
	credits_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	credits_label.clip_text = true
	credits_label.add_theme_color_override("font_color", Color("#78E8FF"))
	add_child(credits_label)

	subtitle_label = Label.new()
	subtitle_label.position = Vector2(14, 36)
	subtitle_label.size = Vector2(242, 12)
	subtitle_label.clip_text = true
	subtitle_label.add_theme_color_override("font_color", Color("#8A95A6"))
	add_child(subtitle_label)

	sec_consumables_label = Label.new()
	sec_consumables_label.position = Vector2(14, 51)
	sec_consumables_label.size = Vector2(242, 12)
	sec_consumables_label.text = tr("SHOP_SEC_CONSUMABLES")
	sec_consumables_label.add_theme_color_override("font_color", Color("#E09F3E"))
	add_child(sec_consumables_label)

	for i in range(GameState.SHOP_CONSUMABLES.size()):
		var item: Dictionary = GameState.SHOP_CONSUMABLES[i]
		var item_id := String(item["id"])
		var item_name_key := String(item["name_key"])
		var price := int(item.get("price", 0))
		var ry := CONS_START_Y + i * CONS_STRIDE

		var name_lbl := Label.new()
		name_lbl.position = Vector2(15, ry + 2)
		name_lbl.size = Vector2(174, 12)
		name_lbl.clip_text = true
		name_lbl.add_theme_color_override("font_color", Color("#E8ECF2"))
		add_child(name_lbl)
		_cons_name_labels.append(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.position = Vector2(15, ry + 14)
		desc_lbl.size = Vector2(174, 12)
		desc_lbl.clip_text = true
		desc_lbl.add_theme_color_override("font_color", Color("#8A95A6"))
		add_child(desc_lbl)
		_cons_desc_labels.append(desc_lbl)

		var btn := Button.new()
		btn.position = Vector2(192, ry)
		btn.size = Vector2(62, 28)
		btn.custom_minimum_size = Vector2(62, 28)
		btn.focus_mode = Control.FOCUS_NONE
		btn.text = ""
		btn.pressed.connect(_on_buy_item_pressed.bind(item_id, item_name_key, price, btn))
		add_child(btn)
		_cons_buttons.append(btn)

		var icon: Control = SleepTokenIconScript.new()
		icon.position = Vector2(6, 9)
		icon.call("setup_icon", true)
		btn.add_child(icon)
		_cons_btn_icons.append(icon)

		var price_lbl := Label.new()
		price_lbl.position = Vector2(18, 8)
		price_lbl.size = Vector2(40, 12)
		price_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		price_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		price_lbl.clip_text = true
		price_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		price_lbl.add_theme_color_override("font_color", Color("#78E8FF"))
		btn.add_child(price_lbl)
		_cons_btn_prices.append(price_lbl)

	sec_upgrades_label = Label.new()
	sec_upgrades_label.position = Vector2(14, 186)
	sec_upgrades_label.size = Vector2(242, 12)
	sec_upgrades_label.text = tr("SHOP_SEC_UPGRADES")
	sec_upgrades_label.add_theme_color_override("font_color", Color("#E09F3E"))
	add_child(sec_upgrades_label)

	for i in range(GameState.SHOP_UPGRADES.size()):
		var upg: Dictionary = GameState.SHOP_UPGRADES[i]
		var upg_id := String(upg["id"])
		var upg_name_key := String(upg["name_key"])
		var price := int(upg.get("price", 0))
		var ry := UPG_START_Y + i * UPG_STRIDE

		var name_lbl := Label.new()
		name_lbl.position = Vector2(17, ry + 3)
		name_lbl.size = Vector2(159, 12)
		name_lbl.clip_text = true
		name_lbl.add_theme_color_override("font_color", Color("#E8ECF2"))
		add_child(name_lbl)
		_upg_name_labels.append(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.position = Vector2(17, ry + 17)
		desc_lbl.size = Vector2(169, 23)
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.clip_text = true
		desc_lbl.add_theme_constant_override("line_spacing", 0)
		desc_lbl.add_theme_color_override("font_color", Color("#9BA6B8"))
		add_child(desc_lbl)
		_upg_desc_labels.append(desc_lbl)

		var btn := Button.new()
		btn.position = Vector2(190, ry + 6)
		btn.size = Vector2(64, 29)
		btn.custom_minimum_size = Vector2(64, 29)
		btn.focus_mode = Control.FOCUS_NONE
		btn.text = ""
		btn.pressed.connect(_on_buy_item_pressed.bind(upg_id, upg_name_key, price, btn))
		add_child(btn)
		_upg_buttons.append(btn)
		_upg_owned_flags.append(false)
		_upg_locked_flags.append(false)

		var icon: Control = SleepTokenIconScript.new()
		icon.position = Vector2(6, 9)
		icon.call("setup_icon", true)
		btn.add_child(icon)
		_upg_btn_icons.append(icon)

		var price_lbl := Label.new()
		price_lbl.position = Vector2(18, 9)
		price_lbl.size = Vector2(42, 12)
		price_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		price_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		price_lbl.clip_text = true
		price_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		price_lbl.add_theme_color_override("font_color", Color("#78E8FF"))
		btn.add_child(price_lbl)
		_upg_btn_prices.append(price_lbl)

	feedback_label = Label.new()
	feedback_label.position = Vector2(14, 415)
	feedback_label.size = Vector2(242, 12)
	feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback_label.clip_text = true
	feedback_label.add_theme_color_override("font_color", Color("#8A95A6"))
	add_child(feedback_label)

	next_night_button = Button.new()
	next_night_button.position = Vector2(14, 429)
	next_night_button.size = Vector2(242, 38)
	next_night_button.custom_minimum_size = Vector2(242, 38)
	next_night_button.focus_mode = Control.FOCUS_NONE
	next_night_button.pressed.connect(func() -> void:
		AudioManager.play_btn_click()
		AudioManager.haptic_light()
		visible = false
		next_night_requested.emit()
	)
	add_child(next_night_button)


func open_shop() -> void:
	_kill_credit_tween()
	_displayed_credits = GameState.credits
	_set_default_feedback()
	refresh_catalog()
	visible = true
	queue_redraw()


func refresh_catalog() -> void:
	title_label.text = tr("SHOP_TITLE")
	_refresh_credits_header()

	var rank_info: Dictionary = GameState.get_rank_info()
	var level := int(rank_info.get("level", 1))
	var rank_title := tr(String(rank_info.get("title_key", "RANK_1_TITLE")))
	subtitle_label.text = GameState.tr_fmt("SHOP_SUBTITLE", {
		"level": str(level),
		"title": rank_title,
		"trust": str(GameState.trust)
	})

	sec_consumables_label.text = tr("SHOP_SEC_CONSUMABLES")
	sec_upgrades_label.text = tr("SHOP_SEC_UPGRADES")

	for i in range(GameState.SHOP_CONSUMABLES.size()):
		var item: Dictionary = GameState.SHOP_CONSUMABLES[i]
		var kind := String(item.get("kind", "patch"))
		var target := String(item.get("target", ""))
		var price := int(item.get("price", 0))
		var stock := GameState.get_patch_stock(target) if kind == "patch" else GameState.get_coolant_stock()
		var can_buy := GameState.can_afford(price) and (stock < GameState.MAX_CONSUMABLE_STOCK)

		_cons_name_labels[i].text = GameState.tr_fmt("SHOP_ITEM_STOCK", {
			"name": tr(String(item.get("name_key", ""))),
			"count": str(stock)
		})
		_cons_desc_labels[i].text = tr(String(item.get("desc_key", "")))
		_cons_buttons[i].text = ""
		_cons_buttons[i].disabled = not can_buy
		_cons_btn_icons[i].visible = true
		_cons_btn_prices[i].visible = true
		_cons_btn_prices[i].text = GameState.tr_fmt("SHOP_PRICE_BTN", {"price": str(price)})
		_cons_btn_prices[i].add_theme_color_override(
			"font_color",
			Color("#78E8FF") if can_buy else Color("#5B677A")
		)

	for i in range(GameState.SHOP_UPGRADES.size()):
		var upg: Dictionary = GameState.SHOP_UPGRADES[i]
		var uid := String(upg.get("id", ""))
		var price := int(upg.get("price", 0))
		var req_trust := int(upg.get("req_trust", 0))
		var owned := GameState.has_upgrade(uid)
		var unlocked := GameState.meets_trust_requirement(req_trust)
		var locked := (not owned) and (not unlocked)
		_upg_owned_flags[i] = owned
		_upg_locked_flags[i] = locked

		_upg_name_labels[i].text = tr(String(upg.get("name_key", "")))
		if owned:
			_upg_name_labels[i].add_theme_color_override("font_color", Color("#39D98A"))
		elif locked:
			_upg_name_labels[i].add_theme_color_override("font_color", Color("#8A95A6"))
		else:
			_upg_name_labels[i].add_theme_color_override("font_color", Color("#E8ECF2"))

		_upg_desc_labels[i].text = tr(String(upg.get("desc_key", "")))

		var btn := _upg_buttons[i]
		btn.remove_theme_stylebox_override("disabled")
		btn.remove_theme_color_override("font_disabled_color")

		if owned:
			_upg_btn_icons[i].visible = false
			_upg_btn_prices[i].visible = false
			btn.text = tr("SHOP_BTN_OWNED")
			btn.disabled = true
		elif locked:
			_upg_btn_icons[i].visible = false
			_upg_btn_prices[i].visible = false
			btn.text = GameState.tr_fmt("SHOP_BTN_TRUST_LOCKED", {"req": str(req_trust)})
			btn.add_theme_stylebox_override("disabled", _locked_btn_style)
			btn.add_theme_color_override("font_disabled_color", Color("#FF6B7A"))
			btn.disabled = true
		else:
			var can_buy := GameState.can_afford(price)
			btn.text = ""
			btn.disabled = not can_buy
			_upg_btn_icons[i].visible = true
			_upg_btn_prices[i].visible = true
			_upg_btn_prices[i].text = GameState.tr_fmt("SHOP_PRICE_BTN", {"price": str(price)})
			_upg_btn_prices[i].add_theme_color_override(
				"font_color",
				Color("#78E8FF") if can_buy else Color("#5B677A")
			)

	next_night_button.text = GameState.tr_fmt("SHOP_NEXT_NIGHT_BTN", {
		"night": str(GameState.current_night + 1)
	})
	queue_redraw()


func _refresh_credits_header() -> void:
	if credits_label != null:
		credits_label.text = GameState.tr_fmt("HUD_CREDITS", {"cr": str(_displayed_credits)})


func _animate_credits_to(target_cr: int) -> void:
	_kill_credit_tween()
	var start_cr := _displayed_credits
	if header_token_icon != null:
		header_token_icon.call("trigger_pulse", 0.30)
	if credits_label != null:
		credits_label.add_theme_color_override("font_color", Color("#FF7AD9"))
	_credit_tween = create_tween()
	_credit_tween.tween_method(func(val: float) -> void:
		_displayed_credits = roundi(val)
		_refresh_credits_header()
	, float(start_cr), float(target_cr), 0.28)
	_credit_tween.tween_callback(func() -> void:
		_displayed_credits = target_cr
		_refresh_credits_header()
		if credits_label != null:
			credits_label.add_theme_color_override("font_color", Color("#78E8FF"))
	)


func _kill_credit_tween() -> void:
	if _credit_tween != null and _credit_tween.is_valid():
		_credit_tween.kill()
	_credit_tween = null


func _set_default_feedback() -> void:
	if feedback_label == null:
		return
	feedback_label.text = GameState.tr_fmt("SHOP_FEEDBACK_DEFAULT", {
		"owned": str(GameState.purchased_upgrades.size()),
		"total": str(GameState.SHOP_UPGRADES.size())
	})
	feedback_label.add_theme_color_override("font_color", Color("#8A95A6"))


func _on_buy_item_pressed(item_id: String, name_key: String, price: int, btn_ref: Button) -> void:
	var prev_cr := GameState.credits
	if GameState.purchase_shop_item(item_id):
		_displayed_credits = prev_cr
		AudioManager.play_btn_click()
		AudioManager.haptic_light()
		SaveManager.save_game()
		feedback_label.text = GameState.tr_fmt("SHOP_FEEDBACK_BOUGHT", {
			"item": tr(name_key)
		})
		feedback_label.add_theme_color_override("font_color", Color("#39D98A"))
		var fx_pos := btn_ref.position + Vector2(12, 10)
		item_purchased_fx.emit(price, fx_pos)
		refresh_catalog()
		_animate_credits_to(GameState.credits)


func _draw() -> void:
	draw_rect(Rect2(0, 0, size.x, size.y), Color(0.031, 0.043, 0.082, 0.90))

	var x := CARD_RECT.position.x
	var y := CARD_RECT.position.y
	var w := CARD_RECT.size.x
	var h := CARD_RECT.size.y

	draw_rect(Rect2(x + 3, y + 3, w, h), Color("#050810"))
	draw_rect(Rect2(x, y, w, h), Color("#8A95A6"))
	draw_rect(Rect2(x + 1, y + 1, w - 2, h - 2), Color("#181C24"))
	draw_rect(Rect2(x + 3, y + 3, w - 6, h - 6), Color("#475263"))
	draw_rect(Rect2(x + 4, y + 4, w - 8, h - 8), Color("#10141D"))
	draw_rect(Rect2(x + 4, y + 4, w - 8, 3), Color("#F4C95D"))
	draw_rect(Rect2(12, 49, 246, 1), Color("#2A313D"))

	# Consumable rows
	var cons_accents: Array[Color] = [Color("#39D98A"), Color("#F4C95D"), Color("#D4A5FF"), Color("#5BC0EB")]
	for i in range(GameState.SHOP_CONSUMABLES.size()):
		var ry := CONS_START_Y + i * CONS_STRIDE
		var accent: Color = cons_accents[i] if i < cons_accents.size() else Color("#E09F3E")
		draw_rect(Rect2(11, ry, 248, CONS_HEIGHT), Color("#2A313D"))
		draw_rect(Rect2(12, ry + 1, 246, CONS_HEIGHT - 2), Color("#151A24"))
		draw_rect(Rect2(12, ry + 1, 2, CONS_HEIGHT - 2), accent)

	draw_rect(Rect2(12, 183, 246, 1), Color("#2A313D"))

	# Upgrade cards
	for i in range(GameState.SHOP_UPGRADES.size()):
		var ry := UPG_START_Y + i * UPG_STRIDE
		var owned := _upg_owned_flags[i] if i < _upg_owned_flags.size() else false
		var locked := _upg_locked_flags[i] if i < _upg_locked_flags.size() else false
		var border_col := Color("#39D98A") if owned else (Color("#6E283B") if locked else Color("#2A313D"))
		var bg_col := Color("#10201A") if owned else (Color("#15111A") if locked else Color("#151A24"))
		var accent_col := Color("#39D98A") if owned else (Color("#FF3B4E") if locked else Color("#E09F3E"))

		draw_rect(Rect2(11, ry, 248, UPG_HEIGHT), border_col)
		draw_rect(Rect2(12, ry + 1, 246, UPG_HEIGHT - 2), bg_col)
		draw_rect(Rect2(12, ry + 1, 3, UPG_HEIGHT - 2), accent_col)
		draw_rect(Rect2(17, ry + 15, 169, 1), Color("#252D3B"))

		if locked:
			# Crisp 6x8 pixel padlock icon at (178, ry + 4)
			var lx := 178
			var ly := ry + 4
			var lcol := Color("#FF6B7A")
			draw_rect(Rect2(lx + 1, ly, 4, 1), lcol)
			draw_rect(Rect2(lx + 1, ly + 1, 1, 2), lcol)
			draw_rect(Rect2(lx + 4, ly + 1, 1, 2), lcol)
			draw_rect(Rect2(lx, ly + 3, 6, 5), lcol)
			draw_rect(Rect2(lx + 2, ly + 5, 2, 2), Color("#15111A"))
