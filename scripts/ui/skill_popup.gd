extends Control

## Skill tree popup for one character: 3 tiers per class, 3 branches per tier.
## Uses the shared TabStrip (one tab per tier) and DragScroll.

signal toast_requested(message: String)
signal character_changed(char_id: String)

const EFFECT_LABELS := {
	"purify_power_pct": "Thanh tẩy +%d%%",
	"move_speed_pct": "Tốc độ +%d%%",
	"max_hp_pct": "Máu tối đa +%d%%",
	"rest_rate_pct": "Hồi thể lực +%d%%",
	"max_stamina_flat": "Thể lực tối đa +%d",
	"max_stamina_pct": "Thể lực tối đa +%d%%",
	"aoe_radius_flat": "Vùng đánh +%d",
	"buff_multiplier_flat": "Buff +%d%%",
	"purify_power_flat": "Thanh tẩy +%d"
}

var _char_id: String = ""
var _active_tier: int = 1

@onready var title_label: Label = $Panel/Margin/VBox/HeaderRow/TitleLabel
@onready var btn_close: Button = $Panel/Margin/VBox/HeaderRow/BtnClose
@onready var info_label: Label = $Panel/Margin/VBox/InfoLabel
@onready var tabs: TabStrip = $Panel/Margin/VBox/Tabs
@onready var branch_list: VBoxContainer = $Panel/Margin/VBox/Scroll/BranchList
@onready var dim_bg: ColorRect = $DimBg


func _ready() -> void:
	visible = false
	btn_close.pressed.connect(close)
	dim_bg.gui_input.connect(_on_dim_input)
	tabs.tab_changed.connect(_on_tab_changed)


func open(char_id: String) -> void:
	_char_id = char_id
	_active_tier = 1
	visible = true
	var entry := GameManager.get_character(char_id)
	if not entry.is_empty():
		# Open the next tier that still has no branch chosen.
		for tier in [1, 2, 3]:
			if GameManager.get_character_chosen_skill(entry, tier).is_empty():
				_active_tier = tier
				break
	var tab_defs: Array = []
	for tier_data in DataLoader.get_class_skill_tiers(str(entry.get("class", "nun"))):
		if typeof(tier_data) == TYPE_DICTIONARY:
			tab_defs.append({ "id": str(int((tier_data as Dictionary).get("tier", 1))), "label": "Tầng %d" % int((tier_data as Dictionary).get("tier", 1)) })
	if tab_defs.is_empty():
		tab_defs = [
			{ "id": "1", "label": "Tầng 1" },
			{ "id": "2", "label": "Tầng 2" },
			{ "id": "3", "label": "Tầng 3" }
		]
	tabs.set_tabs(tab_defs, str(_active_tier))
	_refresh()


func close() -> void:
	visible = false


func _on_tab_changed(tab_id: String) -> void:
	_active_tier = maxi(1, int(tab_id))
	_refresh()


func _refresh() -> void:
	var entry := GameManager.get_character(_char_id)
	if entry.is_empty():
		close()
		return
	var class_id := str(entry.get("class", "nun"))
	var cls_name := str(DataLoader.get_class_data(class_id).get("name", class_id))
	var level := maxi(1, int(entry.get("level", 1)))
	var star := maxi(1, int(entry.get("star", 1)))
	var points := int(entry.get("skill_points", 0))
	if title_label != null:
		title_label.text = "Kỹ năng — %s (%s)" % [cls_name, _char_id]
	if info_label != null:
		info_label.text = "Lv.%d • %d sao • Điểm kỹ năng: %d" % [level, star, points]

	if branch_list == null:
		return
	for child in branch_list.get_children():
		child.queue_free()

	var tier_data := DataLoader.get_skill_tier(class_id, _active_tier)
	if tier_data.is_empty():
		return
	var level_req := int(tier_data.get("level_req", 1))
	var total_level := GameManager.get_character_total_level(entry)
	var prev_chosen := true
	if _active_tier > 1:
		prev_chosen = not GameManager.get_character_chosen_skill(entry, _active_tier - 1).is_empty()

	var req_lbl := Label.new()
	req_lbl.add_theme_font_size_override("font_size", 19)
	var req_ok := total_level >= level_req and prev_chosen
	req_lbl.add_theme_color_override("font_color", Color(0.72, 0.9, 0.72, 1.0) if req_ok else Color(0.95, 0.65, 0.55, 1.0))
	if not prev_chosen:
		req_lbl.text = "Mở khóa: cần chọn 1 nhánh ở Tầng %d trước." % (_active_tier - 1)
	elif total_level < level_req:
		req_lbl.text = "Mở khóa: cần tổng cấp %d (hiện %d)." % [level_req, total_level]
	else:
		req_lbl.text = "Đã mở khóa • Chọn 1 trong 3 nhánh."
	branch_list.add_child(req_lbl)

	var branches: Variant = tier_data.get("branches", [])
	if typeof(branches) != TYPE_ARRAY:
		return
	var current_branch := GameManager.get_character_chosen_skill(entry, _active_tier)
	for raw in (branches as Array):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		branch_list.add_child(_build_branch_card(entry, raw as Dictionary, current_branch, req_ok, points))


func _build_branch_card(entry: Dictionary, branch: Dictionary, current_branch: String, req_ok: bool, points: int) -> Control:
	var branch_id := str(branch.get("id", ""))
	var is_current := branch_id == current_branch
	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.20, 0.26, 0.34, 1.0) if is_current else Color(0.18, 0.21, 0.29, 1.0)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(12)
	sb.border_width_left = 4
	sb.border_color = Color(0.98, 0.86, 0.45, 1.0) if is_current else Color(0.32, 0.36, 0.46, 1.0)
	card.add_theme_stylebox_override("panel", sb)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)

	var text_box := VBoxContainer.new()
	text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_box.add_theme_constant_override("separation", 4)
	row.add_child(text_box)

	var name_lbl := Label.new()
	name_lbl.add_theme_font_size_override("font_size", 24)
	name_lbl.add_theme_color_override("font_color", Color(0.98, 0.86, 0.45, 1.0) if is_current else Color(0.92, 0.95, 1.0, 1.0))
	name_lbl.text = str(branch.get("name", branch_id))
	text_box.add_child(name_lbl)

	var desc_lbl := Label.new()
	desc_lbl.add_theme_font_size_override("font_size", 19)
	desc_lbl.add_theme_color_override("font_color", Color(0.82, 0.86, 0.92, 1.0))
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.text = str(branch.get("description", ""))
	text_box.add_child(desc_lbl)

	var eff_lbl := Label.new()
	eff_lbl.add_theme_font_size_override("font_size", 19)
	eff_lbl.add_theme_color_override("font_color", Color(0.6, 0.92, 0.7, 1.0))
	eff_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	eff_lbl.text = _format_effect(branch.get("effect", {}))
	text_box.add_child(eff_lbl)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(170.0, 58.0)
	btn.add_theme_font_size_override("font_size", 20)
	if is_current:
		btn.text = "Đang dùng"
		btn.disabled = true
	else:
		btn.text = "Đổi nhánh (1 điểm)" if not current_branch.is_empty() else "Học (1 điểm)"
		btn.disabled = not req_ok or points < 1
	btn.pressed.connect(func() -> void: _on_learn(branch_id, str(branch.get("name", branch_id))))
	row.add_child(btn)
	return card


func _on_learn(branch_id: String, branch_name: String) -> void:
	if GameManager.learn_skill(_char_id, _active_tier, branch_id):
		var entry := GameManager.get_character(_char_id)
		var cls_name := str(DataLoader.get_class_data(str(entry.get("class", "nun"))).get("name", ""))
		toast_requested.emit("Đã học %s cho %s (%s)" % [branch_name, cls_name, _char_id])
		character_changed.emit(_char_id)
		_refresh()
	else:
		toast_requested.emit("Không thể học kỹ năng này")


func _format_effect(raw_effect: Variant) -> String:
	if typeof(raw_effect) != TYPE_DICTIONARY:
		return ""
	var parts: Array[String] = []
	for key in (raw_effect as Dictionary).keys():
		var k := str(key)
		var value := float((raw_effect as Dictionary)[key])
		var template := str(EFFECT_LABELS.get(k, ""))
		if template.is_empty():
			parts.append("%s +%s" % [k, str(value)])
		elif k.ends_with("_pct"):
			parts.append(template % int(round(value * 100.0)))
		else:
			parts.append(template % int(round(value)))
	return ", ".join(parts)


func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		close()
	elif event is InputEventScreenTouch and event.pressed:
		close()
