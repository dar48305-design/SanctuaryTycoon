extends VBoxContainer

## Church view: building blocks (like Evil Hunter Tycoon: Main hall, Infirmary, Altar,
## Mess hall, Dormitory), resting floor, and the recruit submenu.

signal toast_requested(message: String)
signal menu_requested(menu_type: String)

const BUILDINGS := [
	{ "id": "main", "name": "Chính điện", "badge": "C", "color": Color(0.62, 0.48, 0.20, 1.0), "effect": "Thưởng +12%/cấp, mở bãi, +2 chỗ/cấp" },
	{ "id": "infirmary", "name": "Bệnh xá", "badge": "B", "color": Color(0.20, 0.46, 0.34, 1.0), "effect": "Hồi thể lực +25%/cấp" },
	{ "id": "altar", "name": "Bàn thờ", "badge": "T", "color": Color(0.40, 0.28, 0.56, 1.0), "effect": "Sức thanh tẩy +12%/cấp" },
	{ "id": "mess_hall", "name": "Nhà ăn", "badge": "A", "color": Color(0.62, 0.36, 0.16, 1.0), "effect": "Thể lực tối đa +15%/cấp" },
	{ "id": "dormitory", "name": "Ký túc xá", "badge": "K", "color": Color(0.22, 0.36, 0.60, 1.0), "effect": "Chỗ ở +1/cấp, máu +5%/cấp" }
]
const RECRUIT_CLASSES := ["nun", "priest", "saint"]

var _building_cards: Dictionary = {}

@onready var status_label: Label = $InfoPanel/InfoMargin/StatusLabel
@onready var buildings_grid: GridContainer = $BuildingsGrid
@onready var arena_bg: ColorRect = $ArenaBox
@onready var actor_layer: Node2D = $ArenaBox/ActorLayer
@onready var btn_menu_recruit: Button = $MenuRow/BtnMenuRecruit


func _ready() -> void:
	btn_menu_recruit.pressed.connect(func() -> void: menu_requested.emit("recruit"))
	_build_building_cards()

	GameManager.resources_changed.connect(func(_r: Dictionary) -> void: refresh())
	GameManager.church_level_changed.connect(func(_c: Dictionary) -> void: refresh())
	GameManager.characters_changed.connect(func(_ch: Array) -> void: refresh())
	refresh()


func get_actor_layer() -> Node2D:
	return actor_layer


func get_arena_rect() -> Rect2:
	return arena_bg.get_global_rect()


func _build_building_cards() -> void:
	if buildings_grid == null:
		return
	for child in buildings_grid.get_children():
		child.queue_free()
	_building_cards.clear()
	for info in BUILDINGS:
		var building_id := str(info["id"])
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(0.0, 148.0)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sb := StyleBoxFlat.new()
		sb.bg_color = (info["color"] as Color).darkened(0.35)
		sb.set_corner_radius_all(10)
		sb.set_content_margin_all(10)
		sb.border_width_left = 4
		sb.border_color = info["color"]
		card.add_theme_stylebox_override("panel", sb)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 4)
		card.add_child(vbox)

		var top_row := HBoxContainer.new()
		top_row.add_theme_constant_override("separation", 8)
		vbox.add_child(top_row)

		var badge := ColorRect.new()
		badge.custom_minimum_size = Vector2(40.0, 40.0)
		badge.color = info["color"]
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var badge_lbl := Label.new()
		badge_lbl.text = str(info["badge"])
		badge_lbl.add_theme_font_size_override("font_size", 24)
		badge_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_child(badge_lbl)
		top_row.add_child(badge)

		var name_lbl := Label.new()
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.add_theme_font_size_override("font_size", 22)
		name_lbl.text = str(info["name"])
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		top_row.add_child(name_lbl)

		var effect_lbl := Label.new()
		effect_lbl.add_theme_font_size_override("font_size", 16)
		effect_lbl.add_theme_color_override("font_color", Color(0.82, 0.86, 0.92, 1.0))
		effect_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		effect_lbl.text = str(info["effect"])
		vbox.add_child(effect_lbl)

		var cost_row := HBoxContainer.new()
		cost_row.add_theme_constant_override("separation", 8)
		vbox.add_child(cost_row)

		var cost_lbl := Label.new()
		cost_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cost_lbl.add_theme_font_size_override("font_size", 18)
		cost_lbl.add_theme_color_override("font_color", Color(0.98, 0.86, 0.45, 1.0))
		cost_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cost_row.add_child(cost_lbl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(150.0, 50.0)
		btn.add_theme_font_size_override("font_size", 19)
		btn.text = "Nâng cấp"
		btn.pressed.connect(func() -> void: try_upgrade(building_id))
		cost_row.add_child(btn)

		buildings_grid.add_child(card)
		_building_cards[building_id] = {
			"name": name_lbl,
			"cost": cost_lbl,
			"btn": btn
		}


func refresh() -> void:
	_refresh_status()
	_refresh_building_cards()


func _refresh_status() -> void:
	if status_label == null:
		return
	var max_roster := GameManager.get_max_roster_size()
	var total_chars := GameManager.characters.size()
	var resting_count := 0
	for c in GameManager.characters:
		if typeof(c) == TYPE_DICTIONARY and int(c.get("current_zone", 0)) == 0:
			resting_count += 1
	var priest_bonus_pct := int(round((GameManager.get_priest_buff_multiplier(1) - 1.0) * 100.0))
	status_label.text = "Nhân sự %d/%d • Nghỉ %d • Tịnh +%d%% • LM +%d%%" % [
		total_chars,
		max_roster,
		resting_count,
		(GameManager.get_church_level("altar") - 1) * 12,
		priest_bonus_pct
	]


func _refresh_building_cards() -> void:
	for info in BUILDINGS:
		var building_id := str(info["id"])
		var refs: Variant = _building_cards.get(building_id, null)
		if typeof(refs) != TYPE_DICTIONARY:
			continue
		var card_refs: Dictionary = refs
		var lv := GameManager.get_church_level(building_id)
		var gold_cost := GameManager.get_upgrade_cost(building_id)
		var mat_cost := GameManager.get_upgrade_material_cost(building_id)
		var mat_text := " + %dNL" % mat_cost if mat_cost > 0 else ""
		var can_upgrade := GameManager.get_resource("gold") >= gold_cost and GameManager.get_resource("materials") >= mat_cost
		(card_refs["name"] as Label).text = "%s Lv.%d" % [str(info["name"]), lv]
		(card_refs["cost"] as Label).text = "%dV%s" % [gold_cost, mat_text]
		var btn: Button = card_refs["btn"]
		btn.disabled = not can_upgrade
		btn.text = "Nâng cấp" if can_upgrade else "Thiếu tài nguyên"


func build_recruit_tabs() -> Array:
	var full := GameManager.characters.size() >= GameManager.get_max_roster_size()
	var tabs: Array = []
	for class_id in RECRUIT_CLASSES:
		var cls := DataLoader.get_class_data(class_id)
		var display_name := str(cls.get("name", class_id.capitalize()))
		var cost := int(cls.get("recruit_cost", 100))
		var desc := str(cls.get("description", ""))
		var can_recruit := not full and GameManager.get_resource("gold") >= cost
		tabs.append({
			"id": class_id,
			"label": display_name,
			"options": [
				{
					"id": class_id,
					"text": "Tuyển %s — %dV\n%s%s" % [display_name, cost, desc, "" if not full else "\n(Đã đủ chỗ ở)"],
					"disabled": not can_recruit,
					"font_size": 24
				}
			]
		})
	return tabs


func try_upgrade(building: String) -> void:
	var display_name := _building_name(building)
	var unlocked_before: Array = GameManager.unlocked_zones.duplicate()
	if GameManager.upgrade_church(building):
		var message := "Đã nâng cấp %s lên Lv.%d" % [display_name, GameManager.get_church_level(building)]
		for zid in GameManager.unlocked_zones:
			if not unlocked_before.has(zid):
				message += " • Mở khóa Bãi %d!" % int(zid)
		toast_requested.emit(message)
	else:
		toast_requested.emit("Không đủ tài nguyên nâng cấp %s" % display_name)
	refresh()


func try_recruit(class_id: String) -> void:
	var entry := GameManager.recruit_character(class_id)
	if not entry.is_empty():
		var cls := DataLoader.get_class_data(class_id)
		toast_requested.emit("Đã tuyển %s (%s)" % [str(cls.get("name", class_id)), str(entry.get("id", ""))])
	else:
		toast_requested.emit("Chưa thể tuyển (đủ nhân sự hoặc thiếu vàng)")
	refresh()


func _building_name(building: String) -> String:
	for info in BUILDINGS:
		if str(info["id"]) == building:
			return str(info["name"])
	return building
