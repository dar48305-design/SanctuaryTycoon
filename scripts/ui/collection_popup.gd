extends Control

## Evil Hunter Tycoon style collection popup:
## - "Nhiệm vụ" tab: daily quests with progress and claim buttons.
## - "Thánh tích" tab: relic collection book (sets + permanent bonuses),
##   unlocked by spending "Cổ vật thánh" (ancient_relic) found in zones.
## Uses the shared TabStrip and DragScroll.

signal toast_requested(message: String)
signal data_changed

const EFFECT_LABELS := {
	"purify_power_pct": "Thanh tẩy +%d%%",
	"max_hp_pct": "Máu tối đa +%d%%",
	"max_stamina_pct": "Thể lực tối đa +%d%%",
	"reward_pct": "Vàng/Tín ngưỡng từ bãi +%d%%"
}
const RARITY_NAMES := {
	"common": "Thường",
	"uncommon": "Hiếm",
	"rare": "Cực hiếm"
}
const RARITY_COLORS := {
	"common": Color(0.85, 0.87, 0.9, 1.0),
	"uncommon": Color(0.45, 0.86, 0.56, 1.0),
	"rare": Color(0.98, 0.78, 0.28, 1.0)
}

var _active_tab: String = "quests"

@onready var title_label: Label = $Panel/Margin/VBox/HeaderRow/TitleLabel
@onready var btn_close: Button = $Panel/Margin/VBox/HeaderRow/BtnClose
@onready var info_label: Label = $Panel/Margin/VBox/InfoLabel
@onready var tabs: TabStrip = $Panel/Margin/VBox/Tabs
@onready var card_list: VBoxContainer = $Panel/Margin/VBox/Scroll/CardList
@onready var dim_bg: ColorRect = $DimBg


func _ready() -> void:
	visible = false
	btn_close.pressed.connect(close)
	dim_bg.gui_input.connect(_on_dim_input)
	tabs.tab_changed.connect(_on_tab_changed)
	GameManager.inventory_changed.connect(_on_data_changed)
	GameManager.resources_changed.connect(_on_resources_changed)


func open() -> void:
	visible = true
	tabs.set_tabs([
		{ "id": "quests", "label": "Nhiệm vụ" },
		{ "id": "relics", "label": "Thánh tích" }
	], _active_tab)
	_refresh()


func close() -> void:
	visible = false


func _on_tab_changed(tab_id: String) -> void:
	_active_tab = tab_id
	_refresh()


func _on_data_changed(_inv: Dictionary) -> void:
	if visible and _active_tab == "relics":
		_refresh()


func _on_resources_changed(_res: Dictionary) -> void:
	if visible and _active_tab == "quests":
		_refresh()


func _refresh() -> void:
	if card_list == null:
		return
	for child in card_list.get_children():
		child.queue_free()
	if _active_tab == "relics":
		_refresh_relics()
	else:
		_refresh_quests()


func _refresh_quests() -> void:
	var relic_data := GameManager.get_relic_bonuses()
	if info_label != null:
		info_label.text = "Nhiệm vụ làm mới mỗi ngày • Thánh tích đang cộng: %s" % _format_effect(relic_data)
	for qid in DataLoader.get_all_quests().keys():
		var quest: Dictionary = DataLoader.get_all_quests()[qid]
		card_list.add_child(_build_quest_card(str(qid), quest))


func _refresh_relics() -> void:
	var owned_total := GameManager.get_unlocked_relics().size()
	var all_total := DataLoader.get_all_relics().size()
	if info_label != null:
		info_label.text = "Đã sở hữu %d/%d thánh tích • Cổ vật thánh: %d" % [
			owned_total, all_total, GameManager.get_item_count("ancient_relic")
		]
	for rid in DataLoader.get_all_relics().keys():
		var relic: Dictionary = DataLoader.get_relic_data(str(rid))
		card_list.add_child(_build_relic_card(str(rid), relic))


func _build_quest_card(qid: String, quest: Dictionary) -> Control:
	var target := maxi(1, int(quest.get("target", 1)))
	var progress := GameManager.get_quest_progress(qid)
	var claimed := GameManager.is_quest_claimed(qid)
	var complete := GameManager.is_quest_complete(qid)

	var card := _make_card(complete and not claimed, claimed)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)

	var text_box := VBoxContainer.new()
	text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_box.add_theme_constant_override("separation", 4)
	row.add_child(text_box)

	var name_lbl := Label.new()
	name_lbl.add_theme_font_size_override("font_size", 24)
	name_lbl.add_theme_color_override("font_color", Color(0.98, 0.86, 0.45, 1.0) if complete and not claimed else Color(0.92, 0.95, 1.0, 1.0))
	name_lbl.text = str(quest.get("name", qid))
	text_box.add_child(name_lbl)

	var desc_lbl := Label.new()
	desc_lbl.add_theme_font_size_override("font_size", 19)
	desc_lbl.add_theme_color_override("font_color", Color(0.82, 0.86, 0.92, 1.0))
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.text = str(quest.get("description", ""))
	text_box.add_child(desc_lbl)

	var prog_lbl := Label.new()
	prog_lbl.add_theme_font_size_override("font_size", 19)
	prog_lbl.add_theme_color_override("font_color", Color(0.68, 0.86, 0.98, 1.0))
	prog_lbl.text = "Tiến độ: %d/%d" % [progress, target]
	text_box.add_child(prog_lbl)

	var reward_lbl := Label.new()
	reward_lbl.add_theme_font_size_override("font_size", 19)
	reward_lbl.add_theme_color_override("font_color", Color(0.6, 0.92, 0.7, 1.0))
	reward_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reward_lbl.text = "Thưởng: %s" % _format_reward(quest.get("reward", {}))
	text_box.add_child(reward_lbl)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(170.0, 58.0)
	btn.add_theme_font_size_override("font_size", 20)
	if claimed:
		btn.text = "Đã nhận"
		btn.disabled = true
	elif complete:
		btn.text = "Nhận thưởng"
		btn.disabled = false
	else:
		btn.text = "Chưa xong"
		btn.disabled = true
	btn.pressed.connect(func() -> void: _on_claim(qid, str(quest.get("name", qid))))
	row.add_child(btn)
	return card


func _build_relic_card(relic_id: String, relic: Dictionary) -> Control:
	var unlocked := GameManager.is_relic_unlocked(relic_id)
	var rarity := str(relic.get("rarity", "common"))
	var set_id := str(relic.get("set", ""))
	var set_data := DataLoader.get_relic_set_data(set_id)
	var set_progress := GameManager.get_relic_set_progress(set_id)

	var card := _make_card(unlocked, false)
	card.add_theme_stylebox_override("panel", _card_style(unlocked, unlocked, rarity))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)

	var text_box := VBoxContainer.new()
	text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_box.add_theme_constant_override("separation", 4)
	row.add_child(text_box)

	var name_lbl := Label.new()
	name_lbl.add_theme_font_size_override("font_size", 24)
	name_lbl.add_theme_color_override("font_color", (RARITY_COLORS.get(rarity, Color.WHITE) as Color) if unlocked else Color(0.62, 0.66, 0.74, 1.0))
	name_lbl.text = "%s • %s" % [str(relic.get("name", relic_id)), str(RARITY_NAMES.get(rarity, rarity))]
	text_box.add_child(name_lbl)

	var desc_lbl := Label.new()
	desc_lbl.add_theme_font_size_override("font_size", 19)
	desc_lbl.add_theme_color_override("font_color", Color(0.82, 0.86, 0.92, 1.0))
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.text = "%s\nBộ %s (%d/%d) — %s" % [
		str(relic.get("description", "")),
		str(set_data.get("name", set_id)),
		int(set_progress.get("owned", 0)),
		int(set_progress.get("total", 0)),
		str(set_data.get("bonus_text", ""))
	]
	text_box.add_child(desc_lbl)

	var eff_lbl := Label.new()
	eff_lbl.add_theme_font_size_override("font_size", 19)
	eff_lbl.add_theme_color_override("font_color", Color(0.6, 0.92, 0.7, 1.0))
	eff_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	eff_lbl.text = "%s%s" % [
		"Hiệu lực: %s" % _format_effect(relic.get("effect", {})) if unlocked else "Hiệu lực khi sở hữu: %s" % _format_effect(relic.get("effect", {})),
		" • Đã kích hoạt bộ!" if bool(set_progress.get("complete", false)) else ""
	]
	text_box.add_child(eff_lbl)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(190.0, 58.0)
	btn.add_theme_font_size_override("font_size", 19)
	if unlocked:
		btn.text = "Đã sở hữu"
		btn.disabled = true
	else:
		var cost_item := str(relic.get("cost_item", "ancient_relic"))
		var cost := maxi(1, int(relic.get("cost", 1)))
		var has_item := GameManager.get_item_count(cost_item) >= cost
		var cost_name := str(DataLoader.get_item_data(cost_item).get("name", cost_item))
		btn.custom_minimum_size = Vector2(220.0, 58.0)
		btn.add_theme_font_size_override("font_size", 17)
		btn.text = "Khai mở (%d %s)" % [cost, cost_name]
		btn.disabled = not has_item
	btn.pressed.connect(func() -> void: _on_unlock(relic_id, str(relic.get("name", relic_id))))
	row.add_child(btn)
	return card


func _make_card(highlight: bool, dim: bool) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _card_style(highlight, false, "common"))
	if dim:
		card.modulate = Color(1, 1, 1, 0.7)
	return card


func _card_style(highlight: bool, unlocked: bool, rarity: String) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.20, 0.26, 0.34, 1.0) if highlight else Color(0.18, 0.21, 0.29, 1.0)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(12)
	sb.border_width_left = 4
	if unlocked:
		sb.border_color = RARITY_COLORS.get(rarity, Color(0.98, 0.86, 0.45, 1.0)) as Color
	else:
		sb.border_color = Color(0.98, 0.86, 0.45, 1.0) if highlight else Color(0.32, 0.36, 0.46, 1.0)
	return sb


func _on_claim(qid: String, quest_name: String) -> void:
	if GameManager.claim_quest(qid):
		var quest: Dictionary = DataLoader.get_all_quests().get(qid, {}) as Dictionary
		toast_requested.emit("Nhận thưởng '%s': %s" % [quest_name, _format_reward(quest.get("reward", {}))])
		data_changed.emit()
		_refresh()
	else:
		toast_requested.emit("Nhiệm vụ chưa xong hoặc đã nhận rồi")


func _on_unlock(relic_id: String, relic_name: String) -> void:
	if GameManager.unlock_relic(relic_id):
		var set_id := str(DataLoader.get_relic_data(relic_id).get("set", ""))
		var msg := "Đã khai mở thánh tích: %s" % relic_name
		if bool(GameManager.get_relic_set_progress(set_id).get("complete", false)):
			msg += " • Đủ bộ %s!" % str(DataLoader.get_relic_set_data(set_id).get("name", set_id))
		toast_requested.emit(msg)
		data_changed.emit()
		_refresh()
	else:
		toast_requested.emit("Cần Cổ vật thánh để khai mở thánh tích này")


func _format_reward(raw_reward: Variant) -> String:
	if typeof(raw_reward) != TYPE_DICTIONARY:
		return "Không có"
	var parts: Array[String] = []
	var reward: Dictionary = raw_reward
	if int(reward.get("gold", 0)) > 0:
		parts.append("Vàng +%d" % int(reward.get("gold", 0)))
	if int(reward.get("faith", 0)) > 0:
		parts.append("Tín ngưỡng +%d" % int(reward.get("faith", 0)))
	if int(reward.get("materials", 0)) > 0:
		parts.append("Nguyên liệu +%d" % int(reward.get("materials", 0)))
	var items: Variant = reward.get("items", [])
	if typeof(items) == TYPE_ARRAY:
		for raw in (items as Array):
			if typeof(raw) == TYPE_DICTIONARY:
				var item_id := str((raw as Dictionary).get("item_id", ""))
				var item_name := str(DataLoader.get_item_data(item_id).get("name", item_id))
				parts.append("%s x%d" % [item_name, int((raw as Dictionary).get("quantity", 1))])
	return ", ".join(parts) if not parts.is_empty() else "Không có"


func _format_effect(raw_effect: Variant) -> String:
	if typeof(raw_effect) != TYPE_DICTIONARY or (raw_effect as Dictionary).is_empty():
		return "chưa có hiệu lực"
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
