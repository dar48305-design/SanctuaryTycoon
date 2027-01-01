extends Control

## Mobile bottom-sheet popup for fast character dispatch, live stamina/state review, and level-up.

signal toast_requested(message: String)

var _zone_manager: ZoneManager = null
var _suggested_zone: int = -1
var _refresh_timer: float = 0.0
var _pointer_down: bool = false

@onready var title_label: Label = $Panel/Margin/VBox/HeaderRow/TitleLabel
@onready var btn_close: Button = $Panel/Margin/VBox/HeaderRow/BtnClose
@onready var list_container: VBoxContainer = $Panel/Margin/VBox/Scroll/CharacterList
@onready var dim_bg: ColorRect = $DimBg


func _ready() -> void:
	visible = false
	btn_close.pressed.connect(close)
	dim_bg.gui_input.connect(_on_dim_input)


func setup(p_zone_manager: ZoneManager) -> void:
	_zone_manager = p_zone_manager


func open(suggested_zone: int = -1) -> void:
	_suggested_zone = suggested_zone
	_pointer_down = false
	visible = true
	if title_label != null:
		if suggested_zone >= 1 and suggested_zone <= 3:
			title_label.text = "Điều phối nhân vật — Bãi %d" % suggested_zone
		else:
			title_label.text = "Điều phối nhân vật"
	refresh()


func close() -> void:
	visible = false
	_pointer_down = false


func _process(delta: float) -> void:
	# Do not rebuild the list while a finger is held down: a freed button would swallow the tap.
	if not visible or _pointer_down:
		return
	_refresh_timer += delta
	if _refresh_timer >= 0.45:
		_refresh_timer = 0.0
		refresh()


func refresh() -> void:
	if list_container == null:
		return
	for child in list_container.get_children():
		child.queue_free()

	for entry in GameManager.characters:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		list_container.add_child(_build_character_card(entry))


func _build_character_card(entry: Dictionary) -> Control:
	var char_id := str(entry.get("id", ""))
	var class_id := str(entry.get("class", "nun"))
	var level := maxi(1, int(entry.get("level", 1)))
	var current_zone := int(entry.get("current_zone", 0))
	var cls_data := DataLoader.get_class_data(class_id)
	var cls_name := str(cls_data.get("name", class_id.capitalize()))
	var eff := GameManager.get_character_effective_stats(char_id, GameManager.get_priest_buff_multiplier(maxi(1, current_zone)))
	var max_stam := maxf(1.0, float(eff.get("max_stamina", 100.0)))
	var cur_stam := float(entry.get("stamina", max_stam))
	var eq_count := 0
	var raw_eq: Variant = entry.get("equipped_items", [])
	if typeof(raw_eq) == TYPE_ARRAY:
		eq_count = (raw_eq as Array).size()

	var state_text := "IDLE"
	if _zone_manager != null:
		var node := _zone_manager.get_character_node(char_id)
		if node != null:
			state_text = node.get_state_name()
			cur_stam = node.stamina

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

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	vbox.add_child(top_row)

	var info := Label.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_font_size_override("font_size", 24)
	info.text = "%s (%s) • Lv.%d • %s • Đồ: %d/%d" % [
		cls_name,
		char_id,
		level,
		state_text,
		eq_count,
		GameManager.MAX_EQUIP_SLOTS
	]
	top_row.add_child(info)

	# Small avatar swatch (same palette as the character on the map) so each nun is easy to tell apart.
	var avatar := ColorRect.new()
	avatar.custom_minimum_size = Vector2(44.0, 44.0)
	avatar.color = CharacterBase.get_avatar_palette(class_id, char_id).get("body", Color(0.32, 0.56, 0.92, 1.0))
	var accent := ColorRect.new()
	accent.color = CharacterBase.get_avatar_palette(class_id, char_id).get("accent", Color(0.9, 0.92, 1.0, 1.0))
	accent.offset_left = 0.0
	accent.offset_top = 0.0
	accent.offset_right = 44.0
	accent.offset_bottom = 13.0
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar.add_child(accent)
	top_row.add_child(avatar)

	var lv_cost := GameManager.get_character_level_up_cost(char_id)
	var btn_lv := Button.new()
	btn_lv.custom_minimum_size = Vector2(160.0, 56.0)
	btn_lv.add_theme_font_size_override("font_size", 20)
	btn_lv.text = "Lên cấp (%dV)" % lv_cost
	btn_lv.disabled = GameManager.get_resource("gold") < lv_cost
	btn_lv.button_down.connect(func() -> void: _pointer_down = true)
	btn_lv.button_up.connect(func() -> void: _pointer_down = false)
	btn_lv.pressed.connect(func() -> void: _on_level_up(char_id, cls_name))
	top_row.add_child(btn_lv)

	var stats_lbl := Label.new()
	stats_lbl.add_theme_font_size_override("font_size", 20)
	stats_lbl.add_theme_color_override("font_color", Color(0.78, 0.84, 0.92, 1.0))
	var aoe_val := int(round(float(eff.get("aoe_radius", 0.0))))
	var aoe_str := " • AoE: %d" % aoe_val if aoe_val > 0 else ""
	stats_lbl.text = "Thanh tẩy: %.1f%s • Tốc độ: %.0f • Hồi: %.1f/s" % [
		float(eff.get("purify_power", 15.0)),
		aoe_str,
		float(eff.get("move_speed", 180.0)),
		float(eff.get("rest_rate", 14.0))
	]
	vbox.add_child(stats_lbl)

	var eq_names := _get_equipped_names(entry)
	var eq_lbl := Label.new()
	eq_lbl.add_theme_font_size_override("font_size", 20)
	eq_lbl.add_theme_color_override("font_color", Color(0.6, 0.9, 0.7, 1.0))
	eq_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	eq_lbl.text = "Đang trang bị: %s" % (eq_names if not eq_names.is_empty() else "(trống)")
	vbox.add_child(eq_lbl)

	var stam_bar := ProgressBar.new()
	stam_bar.custom_minimum_size = Vector2(0.0, 22.0)
	stam_bar.max_value = max_stam
	stam_bar.value = cur_stam
	stam_bar.show_percentage = true
	vbox.add_child(stam_bar)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	vbox.add_child(btn_row)

	var zone_labels := [
		{ "id": 0, "label": "Nhà thờ" },
		{ "id": 1, "label": "Bãi 1" },
		{ "id": 2, "label": "Bãi 2" },
		{ "id": 3, "label": "Bãi 3" }
	]
	for z_info in zone_labels:
		var zid := int(z_info["id"])
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 64.0)
		btn.add_theme_font_size_override("font_size", 22)
		var is_current := current_zone == zid
		var is_locked := zid > 0 and not GameManager.is_zone_unlocked(zid)
		# Use only glyphs present in the bundled font (✓ and ★ render as empty boxes on Android).
		var prefix := "• " if is_current else ("> " if zid == _suggested_zone else "")
		if is_locked:
			btn.text = "%s (khóa)" % str(z_info["label"])
		else:
			btn.text = prefix + str(z_info["label"])
		btn.disabled = is_current or is_locked
		btn.button_down.connect(func() -> void: _pointer_down = true)
		btn.button_up.connect(func() -> void: _pointer_down = false)
		btn.pressed.connect(func() -> void: _on_assign(char_id, zid, str(z_info["label"])))
		btn_row.add_child(btn)

	return card


func _get_equipped_names(entry: Dictionary) -> String:
	var raw_eq: Variant = entry.get("equipped_items", [])
	if typeof(raw_eq) != TYPE_ARRAY:
		return ""
	var names: Array[String] = []
	for raw_id in raw_eq:
		var item_id := str(raw_id)
		names.append(str(DataLoader.get_item_data(item_id).get("name", item_id)))
	return ", ".join(names)


func _on_assign(char_id: String, zone_id: int, label: String) -> void:
	_pointer_down = false
	if _zone_manager != null:
		_zone_manager.assign_character_zone(char_id, zone_id)
	else:
		GameManager.assign_character_zone(char_id, zone_id)
	toast_requested.emit("Đã điều %s sang %s" % [char_id, label])
	refresh()


func _on_level_up(char_id: String, cls_name: String) -> void:
	_pointer_down = false
	if GameManager.level_up_character(char_id):
		if _zone_manager != null:
			_zone_manager.notify_character_stats_updated(char_id)
		toast_requested.emit("%s (%s) đã lên cấp!" % [cls_name, char_id])
		refresh()


func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		close()
	elif event is InputEventScreenTouch and event.pressed:
		close()
