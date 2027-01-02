extends Control

## Mobile inventory popup with tabs per item category (equipment / medicine / gather / special).
## Each item card also shows which characters currently equip that item.

signal toast_requested(message: String)

const CATEGORIES := [
	{ "id": "equipment", "label": "Trang bị", "type": "equipment", "empty": "Chưa có trang bị nào." },
	{ "id": "consumable", "label": "Thuốc", "type": "consumable", "empty": "Chưa có thuốc nào." },
	{ "id": "material", "label": "Thu thập", "type": "material", "empty": "Chưa có nguyên liệu nào." },
	{ "id": "special", "label": "Đặc biệt", "type": "special", "empty": "Chưa có vật phẩm đặc biệt." }
]

var _inventory_manager: InventoryManager = null
var _zone_manager: ZoneManager = null
var _selected_char_id: String = ""
var _active_category: String = "equipment"
var _armed_sell: Dictionary = {}

@onready var btn_close: Button = $Panel/Margin/VBox/HeaderRow/BtnClose
@onready var char_selector: OptionButton = $Panel/Margin/VBox/TargetRow/CharOption
@onready var tabs: TabStrip = $Panel/Margin/VBox/Tabs
@onready var equipped_title: Label = $Panel/Margin/VBox/EquippedTitle
@onready var equipped_list: VBoxContainer = $Panel/Margin/VBox/EquippedList
@onready var item_list: VBoxContainer = $Panel/Margin/VBox/Scroll/ItemList
@onready var dim_bg: ColorRect = $DimBg


func _ready() -> void:
	visible = false
	btn_close.pressed.connect(close)
	dim_bg.gui_input.connect(_on_dim_input)
	char_selector.item_selected.connect(_on_char_selected)
	var tab_defs: Array = []
	for cat in CATEGORIES:
		tab_defs.append({ "id": str(cat["id"]), "label": str(cat["label"]) })
	tabs.set_tabs(tab_defs, _active_category)
	tabs.tab_changed.connect(_on_category_changed)


func setup(p_inventory_manager: InventoryManager, p_zone_manager: ZoneManager) -> void:
	_inventory_manager = p_inventory_manager
	_zone_manager = p_zone_manager
	if _inventory_manager != null and not _inventory_manager.inventory_action.is_connected(_on_inventory_action):
		_inventory_manager.inventory_action.connect(_on_inventory_action)


func open() -> void:
	visible = true
	_rebuild_char_selector()
	refresh()


func close() -> void:
	visible = false


func _on_category_changed(cat_id: String) -> void:
	_active_category = cat_id
	refresh()


func _active_type() -> String:
	for cat in CATEGORIES:
		if str(cat["id"]) == _active_category:
			return str(cat["type"])
	return "equipment"


func _empty_text() -> String:
	for cat in CATEGORIES:
		if str(cat["id"]) == _active_category:
			return str(cat["empty"])
	return "Túi đồ trống."


func _rebuild_char_selector() -> void:
	char_selector.clear()
	var selected_idx := 0
	var idx := 0
	for entry in GameManager.characters:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var cid := str(entry.get("id", ""))
		var class_id := str(entry.get("class", "nun"))
		var cls_name := str(DataLoader.get_class_data(class_id).get("name", class_id))
		char_selector.add_item("%s (%s)" % [cls_name, cid], idx)
		char_selector.set_item_metadata(idx, cid)
		if cid == _selected_char_id:
			selected_idx = idx
		idx += 1
	if char_selector.item_count > 0:
		char_selector.select(selected_idx)
		_selected_char_id = str(char_selector.get_item_metadata(selected_idx))


func _on_char_selected(index: int) -> void:
	_selected_char_id = str(char_selector.get_item_metadata(index))
	refresh()


func refresh() -> void:
	_armed_sell.clear()
	_refresh_equipped()
	if item_list == null:
		return
	for child in item_list.get_children():
		child.queue_free()

	var category_type := _active_type()
	var has_any := false
	var keys := GameManager.inventory.keys()
	keys.sort()
	for k in keys:
		var item_id := str(k)
		var qty := GameManager.get_item_count(item_id)
		if qty <= 0:
			continue
		var item_data := DataLoader.get_item_data(item_id)
		var item_type := str(item_data.get("type", "material"))
		if item_type != category_type:
			continue
		has_any = true
		item_list.add_child(_build_item_row(item_id, qty))

	if not has_any:
		var empty_lbl := Label.new()
		empty_lbl.add_theme_font_size_override("font_size", 24)
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.text = _empty_text()
		item_list.add_child(empty_lbl)


func _refresh_equipped() -> void:
	if equipped_list == null or equipped_title == null:
		return
	for child in equipped_list.get_children():
		child.queue_free()

	if _selected_char_id.is_empty():
		equipped_title.text = "Đang trang bị (0/%d):" % GameManager.MAX_EQUIP_SLOTS
		return

	var char_entry := GameManager.get_character(_selected_char_id)
	var cls_name := _get_char_display_name(char_entry)
	var equipped: Array = []
	var raw_eq: Variant = char_entry.get("equipped_items", [])
	if typeof(raw_eq) == TYPE_ARRAY:
		equipped = raw_eq

	equipped_title.text = "%s (%s) đang trang bị (%d/%d):" % [cls_name, _selected_char_id, equipped.size(), GameManager.MAX_EQUIP_SLOTS]
	if equipped.is_empty():
		var none_lbl := Label.new()
		none_lbl.add_theme_font_size_override("font_size", 18)
		none_lbl.add_theme_color_override("font_color", Color(0.65, 0.68, 0.74, 1.0))
		none_lbl.text = "  (Chưa gắn trang bị nào)"
		equipped_list.add_child(none_lbl)
		return

	for raw_id in equipped:
		var item_id := str(raw_id)
		var data := DataLoader.get_item_data(item_id)
		var item_name := str(data.get("name", item_id))
		var rarity := str(data.get("rarity", "common"))
		var effect_text: String = _format_item_effect(data.get("effect", {}))

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 20)
		var col: Color = _inventory_manager.get_rarity_color(rarity) if _inventory_manager != null else Color.WHITE
		lbl.add_theme_color_override("font_color", col)
		lbl.text = "• %s%s  [%s đang dùng]" % [item_name, (" (" + effect_text + ")") if not effect_text.is_empty() else "", _selected_char_id]
		row.add_child(lbl)

		var btn_unequip := Button.new()
		btn_unequip.custom_minimum_size = Vector2(120.0, 48.0)
		btn_unequip.add_theme_font_size_override("font_size", 18)
		btn_unequip.text = "Tháo"
		btn_unequip.pressed.connect(func() -> void:
			if _inventory_manager != null and _inventory_manager.unequip_item(item_id, _selected_char_id, _zone_manager):
				toast_requested.emit("Đã tháo %s khỏi %s" % [item_name, _selected_char_id])
				refresh()
		)
		row.add_child(btn_unequip)
		equipped_list.add_child(row)


func _get_char_display_name(entry: Dictionary) -> String:
	if entry.is_empty():
		return "?"
	var class_id := str(entry.get("class", "nun"))
	return str(DataLoader.get_class_data(class_id).get("name", class_id))


func _get_item_owners(item_id: String) -> Array[String]:
	var owners: Array[String] = []
	for entry in GameManager.characters:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var raw_eq: Variant = entry.get("equipped_items", [])
		if typeof(raw_eq) != TYPE_ARRAY:
			continue
		if not (raw_eq as Array).has(item_id):
			continue
		var cid := str(entry.get("id", ""))
		owners.append("%s (%s)" % [_get_char_display_name(entry), cid])
	return owners


func _build_item_row(item_id: String, qty: int) -> Control:
	var data := DataLoader.get_item_data(item_id)
	var item_name := str(data.get("name", item_id))
	var item_type := str(data.get("type", "material"))
	var rarity := str(data.get("rarity", "common"))
	var sell_value := int(data.get("sell_value", 5))
	var desc := str(data.get("description", ""))
	var effect_text: String = _format_item_effect(data.get("effect", {}))

	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.19, 0.22, 0.30, 1.0)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(12)
	card.add_theme_stylebox_override("panel", sb)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	card.add_child(vbox)

	var title := Label.new()
	title.add_theme_font_size_override("font_size", 24)
	var color: Color = _inventory_manager.get_rarity_color(rarity) if _inventory_manager != null else Color.WHITE
	title.add_theme_color_override("font_color", color)
	title.text = "%s  ×%d  (%dV/cái)" % [item_name, qty, sell_value]
	vbox.add_child(title)

	var owners := _get_item_owners(item_id)
	if not owners.is_empty():
		var owner_lbl := Label.new()
		owner_lbl.add_theme_font_size_override("font_size", 18)
		owner_lbl.add_theme_color_override("font_color", Color(0.55, 0.9, 0.65, 1.0))
		owner_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		owner_lbl.text = "Đang trang bị bởi: %s" % ", ".join(owners)
		vbox.add_child(owner_lbl)

	var detail := desc
	if not effect_text.is_empty():
		detail = "[%s] %s" % [effect_text, desc] if not desc.is_empty() else effect_text
	if not detail.is_empty():
		var desc_lbl := Label.new()
		desc_lbl.add_theme_font_size_override("font_size", 18)
		desc_lbl.add_theme_color_override("font_color", Color(0.8, 0.82, 0.88, 1.0))
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.text = detail
		vbox.add_child(desc_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	vbox.add_child(btn_row)

	if item_type == "consumable" and not _selected_char_id.is_empty():
		var btn_use := Button.new()
		btn_use.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_use.custom_minimum_size = Vector2(0.0, 58.0)
		btn_use.add_theme_font_size_override("font_size", 20)
		btn_use.text = "Dùng"
		btn_use.pressed.connect(func() -> void:
			if _inventory_manager != null and _inventory_manager.use_consumable(item_id, _selected_char_id, _zone_manager):
				refresh()
		)
		btn_row.add_child(btn_use)
	elif item_type == "equipment" and not _selected_char_id.is_empty():
		var btn_eq := Button.new()
		btn_eq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_eq.custom_minimum_size = Vector2(0.0, 58.0)
		btn_eq.add_theme_font_size_override("font_size", 20)
		btn_eq.text = "Trang bị"
		btn_eq.pressed.connect(func() -> void:
			if _inventory_manager != null and _inventory_manager.equip_item(item_id, _selected_char_id, _zone_manager):
				refresh()
		)
		btn_row.add_child(btn_eq)

	var btn_sell_one := Button.new()
	btn_sell_one.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_sell_one.custom_minimum_size = Vector2(0.0, 58.0)
	btn_sell_one.add_theme_font_size_override("font_size", 20)
	btn_sell_one.text = "Bán 1 (+%dV)" % sell_value
	btn_sell_one.pressed.connect(func() -> void:
		if _inventory_manager == null:
			return
		# Special items (e.g. Cổ vật thánh) need a second tap to confirm.
		if item_type == "special" and not _armed_sell.has(item_id):
			_armed_sell[item_id] = true
			btn_sell_one.text = "Bấm lại để bán!"
			return
		_armed_sell.erase(item_id)
		_inventory_manager.sell_item(item_id, 1)
		refresh()
	)
	btn_row.add_child(btn_sell_one)

	if qty > 1:
		var btn_sell_all := Button.new()
		btn_sell_all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_sell_all.custom_minimum_size = Vector2(0.0, 58.0)
		btn_sell_all.add_theme_font_size_override("font_size", 20)
		btn_sell_all.text = "Bán hết (+%dV)" % (sell_value * qty)
		btn_sell_all.pressed.connect(func() -> void:
			if _inventory_manager == null:
				return
			var all_key := item_id + "_all"
			if item_type == "special" and not _armed_sell.has(all_key):
				_armed_sell[all_key] = true
				btn_sell_all.text = "Bấm lại để bán hết!"
				return
			_armed_sell.erase(all_key)
			_inventory_manager.sell_item(item_id, qty)
			refresh()
		)
		btn_row.add_child(btn_sell_all)

	return card


func _format_item_effect(raw_effect: Variant) -> String:
	if typeof(raw_effect) != TYPE_DICTIONARY:
		return ""
	var effect: Dictionary = raw_effect
	var parts: Array[String] = []
	if effect.has("purify_power"):
		parts.append("Thanh tẩy +%d" % int(effect["purify_power"]))
	if effect.has("purify_bonus"):
		parts.append("Thưởng tịnh +%d" % int(effect["purify_bonus"]))
	if effect.has("max_stamina"):
		parts.append("TL tối đa +%d" % int(effect["max_stamina"]))
	if effect.has("stamina_restore"):
		parts.append("Hồi TL +%d" % int(effect["stamina_restore"]))
	if effect.has("rest_rate"):
		parts.append("Tốc hồi +%d/s" % int(effect["rest_rate"]))
	if effect.has("buff_multiplier"):
		parts.append("Buff +%d%%" % int(round(float(effect["buff_multiplier"]) * 100.0)))
	return ", ".join(parts)


func _on_inventory_action(message: String) -> void:
	toast_requested.emit(message)


func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		close()
	elif event is InputEventScreenTouch and event.pressed:
		close()
