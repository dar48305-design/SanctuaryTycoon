extends Control

## Mobile character dashboard: grid of cells (avatar, stats, bars, actions) with tabs.
## Cell actions: focus the NPC, open skills, or send to an area.

signal toast_requested(message: String)
signal focus_requested(char_id: String)
signal skill_requested(char_id: String)

const FILTER_TABS := [
	{ "id": "all", "label": "Tất cả" },
	{ "id": "0", "label": "Nhà thờ" },
	{ "id": "1", "label": "Bãi 1" },
	{ "id": "2", "label": "Bãi 2" },
	{ "id": "3", "label": "Bãi 3" }
]
const ZONE_NAMES := { 0: "Nhà thờ", 1: "Bãi 1", 2: "Bãi 2", 3: "Bãi 3" }

var _zone_manager: ZoneManager = null
var _suggested_zone: int = -1
var _refresh_timer: float = 0.0
var _pointer_down: bool = false
var _active_filter: String = "all"

@onready var title_label: Label = $Panel/Margin/VBox/HeaderRow/TitleLabel
@onready var btn_close: Button = $Panel/Margin/VBox/HeaderRow/BtnClose
@onready var tabs: TabStrip = $Panel/Margin/VBox/Tabs
@onready var grid: GridContainer = $Panel/Margin/VBox/Scroll/CharacterGrid
@onready var dim_bg: ColorRect = $DimBg


func _ready() -> void:
	visible = false
	btn_close.pressed.connect(close)
	dim_bg.gui_input.connect(_on_dim_input)
	tabs.set_tabs(FILTER_TABS, _active_filter)
	tabs.tab_changed.connect(_on_tab_changed)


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
	# Do not rebuild the grid while a finger is held down: a freed button would swallow the tap.
	if not visible or _pointer_down:
		return
	_refresh_timer += delta
	if _refresh_timer >= 0.5:
		_refresh_timer = 0.0
		refresh()


func _on_tab_changed(tab_id: String) -> void:
	_active_filter = tab_id
	refresh()


func refresh() -> void:
	if grid == null:
		return
	for child in grid.get_children():
		child.queue_free()

	var shown := 0
	for entry in GameManager.characters:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		if not _matches_filter(entry):
			continue
		grid.add_child(_build_character_card(entry))
		shown += 1

	if shown == 0:
		var empty_lbl := Label.new()
		empty_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		empty_lbl.add_theme_font_size_override("font_size", 24)
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.text = "Không có nhân vật trong mục này."
		grid.add_child(empty_lbl)


func _matches_filter(entry: Dictionary) -> bool:
	if _active_filter == "all":
		return true
	return int(entry.get("current_zone", 0)) == int(_active_filter)


func _build_character_card(entry: Dictionary) -> Control:
	var char_id := str(entry.get("id", ""))
	var class_id := str(entry.get("class", "nun"))
	var level := maxi(1, int(entry.get("level", 1)))
	var star := maxi(1, int(entry.get("star", 1)))
	var exp_cur := float(entry.get("exp", 0.0))
	var exp_req := GameManager.get_exp_required(level)
	var current_zone := int(entry.get("current_zone", 0))
	var cls_data := DataLoader.get_class_data(class_id)
	var cls_name := str(cls_data.get("name", class_id.capitalize()))
	var eff := GameManager.get_character_effective_stats(char_id, GameManager.get_priest_buff_multiplier(maxi(1, current_zone)))
	var max_stam := maxf(1.0, float(eff.get("max_stamina", 100.0)))
	var max_hp := maxf(1.0, float(eff.get("max_hp", 100.0)))
	var cur_stam := float(entry.get("stamina", max_stam))
	var cur_hp := float(entry.get("hp", max_hp))

	var state_text := "Chờ"
	if _zone_manager != null:
		var node := _zone_manager.get_character_node(char_id)
		if node != null:
			state_text = node.get_state_label_vn()
			cur_stam = node.stamina
			cur_hp = node.hp

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.19, 0.22, 0.30, 1.0)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(12)
	card.add_theme_stylebox_override("panel", sb)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	card.add_child(vbox)

	# --- Top row: avatar + name/level/star/state ---
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	vbox.add_child(top_row)

	var palette := CharacterBase.get_avatar_palette(class_id, char_id)
	var avatar := ColorRect.new()
	avatar.custom_minimum_size = Vector2(58.0, 58.0)
	avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar.color = palette.get("body", Color(0.32, 0.56, 0.92, 1.0))
	var accent := ColorRect.new()
	accent.color = palette.get("accent", Color(0.9, 0.92, 1.0, 1.0))
	accent.offset_left = 0.0
	accent.offset_top = 0.0
	accent.offset_right = 58.0
	accent.offset_bottom = 16.0
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar.add_child(accent)
	var badge := Label.new()
	badge.text = str(CharacterBase.CLASS_BADGES.get(class_id, "?"))
	badge.add_theme_font_size_override("font_size", 26)
	badge.set_anchors_preset(Control.PRESET_FULL_RECT)
	badge.offset_top = 16.0
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar.add_child(badge)
	top_row.add_child(avatar)

	var info := Label.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_font_size_override("font_size", 21)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.text = "%s (%s)\nLv.%d • %d sao\n%s" % [cls_name, char_id, level, star, state_text]
	top_row.add_child(info)

	# --- Bars: HP / EXP / stamina ---
	_add_bar(vbox, "HP", cur_hp, max_hp, "%d" % int(round(cur_hp)))
	_add_bar(vbox, "EXP", exp_cur, exp_req, "%d%%" % int(clampf(exp_cur / maxf(1.0, exp_req) * 100.0, 0.0, 100.0)))
	_add_bar(vbox, "Thể lực", cur_stam, max_stam, "%d%%" % int(clampf(cur_stam / maxf(1.0, max_stam) * 100.0, 0.0, 100.0)))

	# --- Key stats ---
	var aoe_val := int(round(float(eff.get("aoe_radius", 0.0))))
	var aoe_str := " • AoE %d" % aoe_val if aoe_val > 0 else ""
	var stats_lbl := Label.new()
	stats_lbl.add_theme_font_size_override("font_size", 17)
	stats_lbl.add_theme_color_override("font_color", Color(0.78, 0.84, 0.92, 1.0))
	stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats_lbl.text = "Tịnh %.0f%s • Tốc %.0f • Hồi %.1f" % [
		float(eff.get("purify_power", 15.0)),
		aoe_str,
		float(eff.get("move_speed", 180.0)),
		float(eff.get("rest_rate", 14.0))
	]
	vbox.add_child(stats_lbl)

	var eq_names := _get_equipped_names(entry)
	var eq_lbl := Label.new()
	eq_lbl.add_theme_font_size_override("font_size", 16)
	eq_lbl.add_theme_color_override("font_color", Color(0.6, 0.9, 0.7, 1.0))
	eq_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	eq_lbl.text = "Đồ: %s" % (eq_names if not eq_names.is_empty() else "(trống)")
	vbox.add_child(eq_lbl)

	# --- Action row: Focus + Skills ---
	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 8)
	vbox.add_child(action_row)

	var btn_focus := Button.new()
	btn_focus.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_focus.custom_minimum_size = Vector2(0.0, 50.0)
	btn_focus.add_theme_font_size_override("font_size", 19)
	btn_focus.text = "Focus"
	btn_focus.button_down.connect(func() -> void: _pointer_down = true)
	btn_focus.button_up.connect(func() -> void: _pointer_down = false)
	btn_focus.pressed.connect(func() -> void: _on_focus(char_id))
	action_row.add_child(btn_focus)

	var btn_skill := Button.new()
	btn_skill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_skill.custom_minimum_size = Vector2(0.0, 50.0)
	btn_skill.add_theme_font_size_override("font_size", 19)
	var pts := int(entry.get("skill_points", 0))
	btn_skill.text = "Kỹ năng (%d)" % pts if pts > 0 else "Kỹ năng"
	btn_skill.button_down.connect(func() -> void: _pointer_down = true)
	btn_skill.button_up.connect(func() -> void: _pointer_down = false)
	btn_skill.pressed.connect(func() -> void: _on_skill(char_id))
	action_row.add_child(btn_skill)

	# --- Zone row: Church + Zone 1..3 ---
	var zone_row := HBoxContainer.new()
	zone_row.add_theme_constant_override("separation", 6)
	vbox.add_child(zone_row)
	for zid in [0, 1, 2, 3]:
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 46.0)
		btn.add_theme_font_size_override("font_size", 17)
		var is_current: bool = current_zone == zid
		var is_locked: bool = zid > 0 and not GameManager.is_zone_unlocked(zid)
		var prefix: String = "• " if is_current else ""
		btn.text = prefix + str(ZONE_NAMES.get(zid, "?"))
		btn.disabled = is_current or is_locked
		btn.button_down.connect(func() -> void: _pointer_down = true)
		btn.button_up.connect(func() -> void: _pointer_down = false)
		btn.pressed.connect(func() -> void: _on_assign(char_id, zid))
		zone_row.add_child(btn)

	return card


func _add_bar(parent: VBoxContainer, label_text: String, value: float, max_value: float, suffix: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var lbl := Label.new()
	lbl.custom_minimum_size = Vector2(74.0, 0.0)
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.text = label_text
	row.add_child(lbl)
	var bar := ProgressBar.new()
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.custom_minimum_size = Vector2(0.0, 18.0)
	bar.max_value = maxf(1.0, max_value)
	bar.value = clampf(value, 0.0, max_value)
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(bar)
	var val := Label.new()
	val.custom_minimum_size = Vector2(56.0, 0.0)
	val.add_theme_font_size_override("font_size", 16)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.text = suffix
	row.add_child(val)
	parent.add_child(row)


func _get_equipped_names(entry: Dictionary) -> String:
	var raw_eq: Variant = entry.get("equipped_items", [])
	if typeof(raw_eq) != TYPE_ARRAY:
		return ""
	var names: Array[String] = []
	for raw_id in raw_eq:
		var item_id := str(raw_id)
		names.append(str(DataLoader.get_item_data(item_id).get("name", item_id)))
	return ", ".join(names)


func _on_focus(char_id: String) -> void:
	_pointer_down = false
	close()
	focus_requested.emit(char_id)


func _on_skill(char_id: String) -> void:
	_pointer_down = false
	close()
	skill_requested.emit(char_id)


func _on_assign(char_id: String, zone_id: int) -> void:
	_pointer_down = false
	if _zone_manager != null:
		_zone_manager.assign_character_zone(char_id, zone_id)
	else:
		GameManager.assign_character_zone(char_id, zone_id)
	toast_requested.emit("Đã điều %s sang %s" % [char_id, str(ZONE_NAMES.get(zone_id, "?"))])
	refresh()


func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		close()
	elif event is InputEventScreenTouch and event.pressed:
		close()
