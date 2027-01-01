extends VBoxContainer

## Shared parameterized Zone view driven by zone_id (1, 2, 3) from res://data/zones.json.
## Footer has difficulty (Thường/Khó/Địa ngục) and density (Thưa/Vừa/Đông/Hỗn loạn)
## selectors like Evil Hunter Tycoon hunting grounds, plus a Field Boss status line.

signal difficulty_selected(zone_id: int, difficulty_id: String)
signal density_selected(zone_id: int, density_id: String)

const TIER_COLORS := {
	"low": Color(0.22, 0.42, 0.30, 1.0),
	"medium": Color(0.50, 0.32, 0.16, 1.0),
	"high": Color(0.40, 0.18, 0.28, 1.0)
}

@export var zone_id: int = 1

@onready var header_rect: ColorRect = $HeaderPanel
@onready var title_label: Label = $HeaderPanel/HeaderMargin/HeaderVBox/TitleLabel
@onready var stats_label: Label = $HeaderPanel/HeaderMargin/HeaderVBox/StatsLabel
@onready var arena_bg: ColorRect = $ArenaBox
@onready var loot_layer: Node2D = $ArenaBox/LootLayer
@onready var believer_layer: Node2D = $ArenaBox/BelieverLayer
@onready var actor_layer: Node2D = $ArenaBox/ActorLayer
@onready var loot_label: Label = $FooterRow/LootLabel

var _diff_buttons: Dictionary = {}
var _dens_buttons: Dictionary = {}
var _boss_label: Label = null
var _modifier_rows_built: bool = false
var _last_stats: Dictionary = { "wave": 1, "believers": 0, "purified": 0, "characters": 0 }


func _ready() -> void:
	_build_modifier_rows()
	configure(zone_id)


func configure(p_zone_id: int) -> void:
	zone_id = p_zone_id
	var data := DataLoader.get_zone_data(zone_id)
	var zone_name := str(data.get("name", "Bãi %d" % zone_id))
	var tier := str(data.get("tier", "low"))
	var base_color: Color = TIER_COLORS.get(tier, Color(0.24, 0.32, 0.38, 1.0))

	if header_rect != null:
		header_rect.color = base_color.lightened(0.08)
	if arena_bg != null:
		arena_bg.color = base_color.darkened(0.25)
	if title_label != null:
		title_label.text = "%s (%s)" % [zone_name, str(data.get("description", ""))]
	_build_modifier_rows()
	refresh_modifiers()
	update_stats(_last_stats)


func _build_modifier_rows() -> void:
	if _modifier_rows_built:
		return
	var footer_row: VBoxContainer = $FooterRow
	if footer_row == null:
		return
	_modifier_rows_built = true

	var holder := VBoxContainer.new()
	holder.name = "ModifierRows"
	holder.add_theme_constant_override("separation", 6)
	footer_row.add_child(holder)
	footer_row.move_child(holder, 0)

	_boss_label = Label.new()
	_boss_label.name = "BossLabel"
	_boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_label.add_theme_font_size_override("font_size", 20)
	_boss_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.36, 1.0))
	holder.add_child(_boss_label)

	_diff_buttons = _build_selector_row(holder, "Độ khó", DataLoader.get_all_difficulties(), "difficulty")
	_dens_buttons = _build_selector_row(holder, "Mật độ", DataLoader.get_all_densities(), "density")
	_refresh_boss_label(_last_stats)


func _build_selector_row(parent: VBoxContainer, caption: String, data_map: Dictionary, kind: String) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)

	var cap := Label.new()
	cap.custom_minimum_size = Vector2(136.0, 0.0)
	cap.text = caption
	cap.add_theme_font_size_override("font_size", 19)
	cap.add_theme_color_override("font_color", Color(0.86, 0.9, 0.96, 1.0))
	cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(cap)

	var buttons: Dictionary = {}
	for id_key in data_map.keys():
		var entry: Dictionary = data_map[id_key]
		var id_str := str(id_key)
		var btn := Button.new()
		btn.name = "%s_%s" % [kind.capitalize(), id_str]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 46.0)
		btn.add_theme_font_size_override("font_size", 18)
		btn.text = str(entry.get("name", id_str))
		if kind == "difficulty":
			btn.pressed.connect(func() -> void: difficulty_selected.emit(zone_id, id_str))
		else:
			btn.pressed.connect(func() -> void: density_selected.emit(zone_id, id_str))
		row.add_child(btn)
		buttons[id_str] = btn
	return buttons


func refresh_modifiers() -> void:
	var selected := {
		"difficulty": GameManager.get_zone_difficulty(zone_id),
		"density": GameManager.get_zone_density(zone_id)
	}
	_apply_selector_state(_diff_buttons, DataLoader.get_all_difficulties(), str(selected["difficulty"]), "difficulty")
	_apply_selector_state(_dens_buttons, DataLoader.get_all_densities(), str(selected["density"]), "density")


func _apply_selector_state(buttons: Dictionary, data_map: Dictionary, selected_id: String, kind: String) -> void:
	for id_key in buttons.keys():
		var id_str := str(id_key)
		var btn: Button = buttons[id_key]
		if btn == null:
			continue
		var entry: Dictionary = data_map.get(id_str, {})
		var base_name := str(entry.get("name", id_str))
		var unlocked := GameManager.is_difficulty_unlocked(id_str) if kind == "difficulty" else GameManager.is_density_unlocked(id_str)
		var req_lv := maxi(1, int(entry.get("unlock_church_level", 1)))
		if not unlocked:
			btn.text = "%s (Lv.%d)" % [base_name, req_lv]
			btn.disabled = true
			btn.modulate = Color(1.0, 1.0, 1.0, 0.55)
		elif id_str == selected_id:
			btn.text = "• %s" % base_name
			btn.disabled = false
			btn.modulate = Color(1.0, 0.93, 0.58, 1.0)
		else:
			btn.text = base_name
			btn.disabled = false
			btn.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _refresh_boss_label(stats: Dictionary) -> void:
	if _boss_label == null:
		return
	var boss_name := str(stats.get("boss_name", DataLoader.get_field_boss_data(zone_id).get("name", "")))
	if boss_name.is_empty():
		_boss_label.text = ""
		return
	if bool(stats.get("boss_active", false)):
		_boss_label.text = "TRÙM ĐANG XUẤT HIỆN: %s" % boss_name
		_boss_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.38, 1.0))
	else:
		var kills := int(stats.get("boss_kills", GameManager.get_field_boss_kills(zone_id)))
		var need := maxi(1, int(stats.get("boss_kills_needed", DataLoader.get_field_boss_data(zone_id).get("spawn_kills", 15))))
		_boss_label.text = "Trùm hiện trường: %s — %d/%d con quái" % [boss_name, mini(kills, need), need]
		_boss_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.36, 1.0))


func update_stats(stats: Dictionary) -> void:
	_last_stats = stats
	_refresh_boss_label(stats)
	if stats_label == null:
		return
	var buff_pct := int(round((GameManager.get_priest_buff_multiplier(zone_id) - 1.0) * 100.0))
	var diff_id := str(stats.get("difficulty", GameManager.get_zone_difficulty(zone_id)))
	var dens_id := str(stats.get("density", GameManager.get_zone_density(zone_id)))
	var diff_name := str(DataLoader.get_difficulty_data(diff_id).get("name", diff_id))
	var dens_name := str(DataLoader.get_density_data(dens_id).get("name", dens_id))
	var max_believers := int(stats.get("max_believers", 0))
	if max_believers > 0:
		stats_label.text = "%s • %s • Wave %d • Quái: %d/%d • Nhân vật: %d • Buff: +%d%%" % [
			diff_name,
			dens_name,
			int(stats.get("wave", 1)),
			int(stats.get("believers", 0)),
			max_believers,
			int(stats.get("characters", 0)),
			buff_pct
		]
	else:
		stats_label.text = "%s • %s • Wave %d • Con chiên: %d • Nhân vật: %d • Buff: +%d%%" % [
			diff_name,
			dens_name,
			int(stats.get("wave", 1)),
			int(stats.get("believers", 0)),
			int(stats.get("characters", 0)),
			buff_pct
		]


func show_loot_summary(summary: String) -> void:
	if loot_label != null:
		loot_label.text = "Vừa nhặt: %s" % summary


func get_arena_rect() -> Rect2:
	return arena_bg.get_global_rect()


func get_actor_layer() -> Node2D:
	return actor_layer


func get_believer_layer() -> Node2D:
	return believer_layer


func get_loot_layer() -> Node2D:
	return loot_layer
