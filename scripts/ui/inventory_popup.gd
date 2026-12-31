extends Control

## Mobile inventory popup to inspect, sell, equip, or consume items on a selected character.

signal toast_requested(message: String)

var _inventory_manager: InventoryManager = null
var _zone_manager: ZoneManager = null
var _selected_char_id: String = ""

@onready var btn_close: Button = $Panel/Margin/VBox/HeaderRow/BtnClose
@onready var char_selector: OptionButton = $Panel/Margin/VBox/TargetRow/CharOption
@onready var item_list: VBoxContainer = $Panel/Margin/VBox/Scroll/ItemList
@onready var dim_bg: ColorRect = $DimBg


func _ready() -> void:
	visible = false
	btn_close.pressed.connect(close)
	dim_bg.gui_input.connect(_on_dim_input)
	char_selector.item_selected.connect(_on_char_selected)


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
	if item_list == null:
		return
	for child in item_list.get_children():
		child.queue_free()

	if GameManager.inventory.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.add_theme_font_size_override("font_size", 26)
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.text = "Túi đồ đang trống.\nHãy điều nhân vật ra bãi để thanh tẩy con chiên!"
		item_list.add_child(empty_lbl)
		return

	var keys := GameManager.inventory.keys()
	keys.sort()
	for k in keys:
		var item_id := str(k)
		var qty := GameManager.get_item_count(item_id)
		if qty <= 0:
			continue
		item_list.add_child(_build_item_row(item_id, qty))


func _build_item_row(item_id: String, qty: int) -> Control:
	var data := DataLoader.get_item_data(item_id)
	var item_name := str(data.get("name", item_id))
	var item_type := str(data.get("type", "material"))
	var rarity := str(data.get("rarity", "common"))
	var sell_value := int(data.get("sell_value", 5))
	var desc := str(data.get("description", ""))

	var card := PanelContainer.new()
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	card.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	var title := Label.new()
	title.add_theme_font_size_override("font_size", 26)
	var color := _inventory_manager.get_rarity_color(rarity) if _inventory_manager != null else Color.WHITE
	title.add_theme_color_override("font_color", color)
	title.text = "%s  ×%d  (%dV/cái)" % [item_name, qty, sell_value]
	vbox.add_child(title)

	if not desc.is_empty():
		var desc_lbl := Label.new()
		desc_lbl.add_theme_font_size_override("font_size", 20)
		desc_lbl.add_theme_color_override("font_color", Color(0.8, 0.82, 0.88, 1.0))
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.text = desc
		vbox.add_child(desc_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	vbox.add_child(btn_row)

	if item_type == "consumable" and not _selected_char_id.is_empty():
		var btn_use := Button.new()
		btn_use.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_use.custom_minimum_size = Vector2(0.0, 62.0)
		btn_use.add_theme_font_size_override("font_size", 22)
		btn_use.text = "Dùng"
		btn_use.pressed.connect(func() -> void:
			if _inventory_manager != null and _inventory_manager.use_consumable(item_id, _selected_char_id, _zone_manager):
				refresh()
		)
		btn_row.add_child(btn_use)
	elif item_type == "equipment" and not _selected_char_id.is_empty():
		var btn_eq := Button.new()
		btn_eq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_eq.custom_minimum_size = Vector2(0.0, 62.0)
		btn_eq.add_theme_font_size_override("font_size", 22)
		btn_eq.text = "Trang bị"
		btn_eq.pressed.connect(func() -> void:
			if _inventory_manager != null and _inventory_manager.equip_item(item_id, _selected_char_id, _zone_manager):
				refresh()
		)
		btn_row.add_child(btn_eq)

	var btn_sell_one := Button.new()
	btn_sell_one.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_sell_one.custom_minimum_size = Vector2(0.0, 62.0)
	btn_sell_one.add_theme_font_size_override("font_size", 22)
	btn_sell_one.text = "Bán 1 (+%dV)" % sell_value
	btn_sell_one.pressed.connect(func() -> void:
		if _inventory_manager != null:
			_inventory_manager.sell_item(item_id, 1)
			refresh()
	)
	btn_row.add_child(btn_sell_one)

	if qty > 1:
		var btn_sell_all := Button.new()
		btn_sell_all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_sell_all.custom_minimum_size = Vector2(0.0, 62.0)
		btn_sell_all.add_theme_font_size_override("font_size", 22)
		btn_sell_all.text = "Bán hết (+%dV)" % (sell_value * qty)
		btn_sell_all.pressed.connect(func() -> void:
			if _inventory_manager != null:
				_inventory_manager.sell_item(item_id, qty)
				refresh()
		)
		btn_row.add_child(btn_sell_all)

	return card


func _on_inventory_action(message: String) -> void:
	toast_requested.emit(message)


func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		close()
	elif event is InputEventScreenTouch and event.pressed:
		close()
