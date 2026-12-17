extends Control

signal next_night_requested()

const CARD_RECT := Rect2i(6, 20, 258, 454)
const CONS_START_Y := 69
const CONS_STRIDE := 34
const CONS_HEIGHT := 32
const UPG_START_Y := 223
const UPG_STRIDE := 63
const UPG_HEIGHT := 60

var title_label: Label
var credits_label: Label
var subtitle_label: Label
var sec_consumables_label: Label
var sec_upgrades_label: Label
var feedback_label: Label
var next_night_button: Button

var _cons_name_labels: Array[Label] = []
var _cons_desc_labels: Array[Label] = []
var _cons_buttons: Array[Button] = []

var _upg_name_labels: Array[Label] = []
var _upg_desc_labels: Array[Label] = []
var _upg_buttons: Array[Button] = []
var _upg_owned_flags: Array[bool] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_ui()


func _build_ui() -> void:
	title_label = Label.new()
	title_label.position = Vector2(14, 27)
	title_label.size = Vector2(140, 12)
	title_label.text = tr("SHOP_TITLE")
	title_label.add_theme_color_override("font_color", Color("#F4C95D"))
	add_child(title_label)

	credits_label = Label.new()
	credits_label.position = Vector2(156, 27)
	credits_label.size = Vector2(100, 12)
	credits_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	credits_label.clip_text = true
	credits_label.add_theme_color_override("font_color", Color("#F4C95D"))
	add_child(credits_label)

	subtitle_label = Label.new()
	subtitle_label.position = Vector2(14, 39)
	subtitle_label.size = Vector2(242, 12)
	subtitle_label.clip_text = true
	subtitle_label.add_theme_color_override("font_color", Color("#8A95A6"))
	add_child(subtitle_label)

	sec_consumables_label = Label.new()
	sec_consumables_label.position = Vector2(14, 56)
	sec_consumables_label.size = Vector2(242, 12)
	sec_consumables_label.text = tr("SHOP_SEC_CONSUMABLES")
	sec_consumables_label.add_theme_color_override("font_color", Color("#E09F3E"))
	add_child(sec_consumables_label)

	for i in range(GameState.SHOP_CONSUMABLES.size()):
		var item: Dictionary = GameState.SHOP_CONSUMABLES[i]
		var item_id := String(item["id"])
		var item_name_key := String(item["name_key"])
		var ry := CONS_START_Y + i * CONS_STRIDE

		var name_lbl := Label.new()
		name_lbl.position = Vector2(15, ry + 3)
		name_lbl.size = Vector2(180, 12)
		name_lbl.clip_text = true
		name_lbl.add_theme_color_override("font_color", Color("#E8ECF2"))
		add_child(name_lbl)
		_cons_name_labels.append(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.position = Vector2(15, ry + 16)
		desc_lbl.size = Vector2(180, 13)
		desc_lbl.clip_text = true
		desc_lbl.add_theme_color_override("font_color", Color("#8A95A6"))
		add_child(desc_lbl)
		_cons_desc_labels.append(desc_lbl)

		var btn := Button.new()
		btn.position = Vector2(196, ry + 2)
		btn.size = Vector2(56, 28)
		btn.custom_minimum_size = Vector2(56, 28)
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(_on_buy_item_pressed.bind(item_id, item_name_key))
		add_child(btn)
		_cons_buttons.append(btn)

	sec_upgrades_label = Label.new()
	sec_upgrades_label.position = Vector2(14, 210)
	sec_upgrades_label.size = Vector2(242, 12)
	sec_upgrades_label.text = tr("SHOP_SEC_UPGRADES")
	sec_upgrades_label.add_theme_color_override("font_color", Color("#E09F3E"))
	add_child(sec_upgrades_label)

	for i in range(GameState.SHOP_UPGRADES.size()):
		var upg: Dictionary = GameState.SHOP_UPGRADES[i]
		var upg_id := String(upg["id"])
		var upg_name_key := String(upg["name_key"])
		var ry := UPG_START_Y + i * UPG_STRIDE

		var name_lbl := Label.new()
		name_lbl.position = Vector2(17, ry + 5)
		name_lbl.size = Vector2(174, 12)
		name_lbl.clip_text = true
		name_lbl.add_theme_color_override("font_color", Color("#E8ECF2"))
		add_child(name_lbl)
		_upg_name_labels.append(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.position = Vector2(17, ry + 21)
		desc_lbl.size = Vector2(174, 34)
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.clip_text = true
		desc_lbl.add_theme_constant_override("line_spacing", 1)
		desc_lbl.add_theme_color_override("font_color", Color("#9BA6B8"))
		add_child(desc_lbl)
		_upg_desc_labels.append(desc_lbl)

		var btn := Button.new()
		btn.position = Vector2(194, ry + 14)
		btn.size = Vector2(58, 32)
		btn.custom_minimum_size = Vector2(58, 32)
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(_on_buy_item_pressed.bind(upg_id, upg_name_key))
		add_child(btn)
		_upg_buttons.append(btn)
		_upg_owned_flags.append(false)

	feedback_label = Label.new()
	feedback_label.position = Vector2(14, 413)
	feedback_label.size = Vector2(242, 12)
	feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback_label.clip_text = true
	feedback_label.add_theme_color_override("font_color", Color("#8A95A6"))
	add_child(feedback_label)

	next_night_button = Button.new()
	next_night_button.position = Vector2(14, 428)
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
	_set_default_feedback()
	refresh_catalog()
	visible = true
	queue_redraw()


func refresh_catalog() -> void:
	title_label.text = tr("SHOP_TITLE")
	credits_label.text = GameState.tr_fmt("HUD_CREDITS", {"cr": str(GameState.credits)})

	var rank_info: Dictionary = GameState.get_rank_info()
	var level := int(rank_info.get("level", 1))
	var rank_title := tr(String(rank_info.get("title_key", "RANK_1_TITLE")))
	subtitle_label.text = GameState.tr_fmt("SHOP_SUBTITLE", {
		"level": str(level),
		"title": rank_title,
		"night": str(GameState.current_night)
	})

	sec_consumables_label.text = tr("SHOP_SEC_CONSUMABLES")
	sec_upgrades_label.text = tr("SHOP_SEC_UPGRADES")

	for i in range(GameState.SHOP_CONSUMABLES.size()):
		var item: Dictionary = GameState.SHOP_CONSUMABLES[i]
		var kind := String(item.get("kind", "patch"))
		var target := String(item.get("target", ""))
		var price := int(item.get("price", 0))
		var stock := GameState.get_patch_stock(target) if kind == "patch" else GameState.get_coolant_stock()

		_cons_name_labels[i].text = GameState.tr_fmt("SHOP_ITEM_STOCK", {
			"name": tr(String(item.get("name_key", ""))),
			"count": str(stock)
		})
		_cons_desc_labels[i].text = tr(String(item.get("desc_key", "")))
		_cons_buttons[i].text = GameState.tr_fmt("SHOP_PRICE_BTN", {"price": str(price)})
		_cons_buttons[i].disabled = (not GameState.can_afford(price)) or (stock >= GameState.MAX_CONSUMABLE_STOCK)

	for i in range(GameState.SHOP_UPGRADES.size()):
		var upg: Dictionary = GameState.SHOP_UPGRADES[i]
		var uid := String(upg.get("id", ""))
		var price := int(upg.get("price", 0))
		var owned := GameState.has_upgrade(uid)
		_upg_owned_flags[i] = owned

		_upg_name_labels[i].text = tr(String(upg.get("name_key", "")))
		_upg_name_labels[i].add_theme_color_override(
			"font_color",
			Color("#39D98A") if owned else Color("#E8ECF2")
		)
		_upg_desc_labels[i].text = tr(String(upg.get("desc_key", "")))

		if owned:
			_upg_buttons[i].text = tr("SHOP_BTN_OWNED")
			_upg_buttons[i].disabled = true
		else:
			_upg_buttons[i].text = GameState.tr_fmt("SHOP_PRICE_BTN", {"price": str(price)})
			_upg_buttons[i].disabled = not GameState.can_afford(price)

	next_night_button.text = GameState.tr_fmt("SHOP_NEXT_NIGHT_BTN", {
		"night": str(GameState.current_night + 1)
	})
	queue_redraw()


func _set_default_feedback() -> void:
	if feedback_label == null:
		return
	feedback_label.text = GameState.tr_fmt("SHOP_FEEDBACK_DEFAULT", {
		"owned": str(GameState.purchased_upgrades.size()),
		"total": str(GameState.SHOP_UPGRADES.size())
	})
	feedback_label.add_theme_color_override("font_color", Color("#8A95A6"))


func _on_buy_item_pressed(item_id: String, name_key: String) -> void:
	if GameState.purchase_shop_item(item_id):
		AudioManager.play_btn_click()
		AudioManager.haptic_light()
		SaveManager.save_game()
		feedback_label.text = GameState.tr_fmt("SHOP_FEEDBACK_BOUGHT", {
			"item": tr(name_key)
		})
		feedback_label.add_theme_color_override("font_color", Color("#39D98A"))
		refresh_catalog()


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
	draw_rect(Rect2(12, 53, 246, 1), Color("#2A313D"))

	# Consumable rows
	var cons_accents := [Color("#39D98A"), Color("#F4C95D"), Color("#D4A5FF"), Color("#5BC0EB")]
	for i in range(GameState.SHOP_CONSUMABLES.size()):
		var ry := CONS_START_Y + i * CONS_STRIDE
		var accent: Color = cons_accents[i] if i < cons_accents.size() else Color("#E09F3E")
		draw_rect(Rect2(11, ry, 248, CONS_HEIGHT), Color("#2A313D"))
		draw_rect(Rect2(12, ry + 1, 246, CONS_HEIGHT - 2), Color("#151A24"))
		draw_rect(Rect2(12, ry + 1, 2, CONS_HEIGHT - 2), accent)

	draw_rect(Rect2(12, 206, 246, 1), Color("#2A313D"))

	# Upgrade cards
	for i in range(GameState.SHOP_UPGRADES.size()):
		var ry := UPG_START_Y + i * UPG_STRIDE
		var owned := _upg_owned_flags[i] if i < _upg_owned_flags.size() else false
		var border_col := Color("#39D98A") if owned else Color("#2A313D")
		var bg_col := Color("#10201A") if owned else Color("#151A24")
		var accent_col := Color("#39D98A") if owned else Color("#E09F3E")

		draw_rect(Rect2(11, ry, 248, UPG_HEIGHT), border_col)
		draw_rect(Rect2(12, ry + 1, 246, UPG_HEIGHT - 2), bg_col)
		draw_rect(Rect2(12, ry + 1, 3, UPG_HEIGHT - 2), accent_col)
		draw_rect(Rect2(17, ry + 18, 174, 1), Color("#252D3B"))
